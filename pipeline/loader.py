from sqlalchemy.orm import Session
from sqlalchemy import select, func, and_
from pipeline.models import Skill, Attempt, DailyAggregate, IngestionAudit
import logging
from datetime import datetime
import re

logger = logging.getLogger(__name__)

class Loader:
    def __init__(self, session_factory):
        self.Session = session_factory

    def _normalize_key(self, name, category):
        """
        Normalize name and category for consistent matching.
        Strips whitespace, collapses internal whitespace, and converts to lowercase.
        """
        def normalize(s):
            if not s:
                return ""
            return re.sub(r'\s+', ' ', str(s).strip()).lower()

        return (normalize(name), normalize(category))

    def load_data(self, df):
        if df.empty:
            logger.info("No data to load.")
            return

        session = self.Session()
        try:
            skill_cache = {} # (norm_name, norm_cat) -> Skill object

            # Pre-load all skills to enable efficient, robust local deduplication.
            # This assumes the skills table fits in memory, which is standard for reference data.
            all_skills = session.query(Skill).all()
            for s in all_skills:
                k = self._normalize_key(s.name, s.category)
                if k not in skill_cache:
                    skill_cache[k] = s

            for _, row in df.iterrows():
                # 1. Upsert Skill
                key = self._normalize_key(row['name'], row['category'])

                if key in skill_cache:
                    skill = skill_cache[key]
                else:
                    # Create new skill
                    # Handle potential None values safely
                    name_val = row['name']
                    cat_val = row['category']

                    skill = Skill(
                        name=str(name_val).strip() if name_val else "",
                        category=str(cat_val).strip() if cat_val else "",
                        difficulty=row['difficulty'],
                        level=row['level']
                    )
                    session.add(skill)
                    session.flush() # flush to get ID
                    skill_cache[key] = skill

                # 2. Upsert Attempt
                # Check if attempt exists (idempotency)
                # We use timestamp + user + skill as unique constraint check logic here
                stmt = select(Attempt).where(and_(
                    Attempt.user_id == row['user_id'],
                    Attempt.skill_id == skill.id,
                    Attempt.timestamp == row['timestamp']
                ))
                existing_attempt = session.execute(stmt).scalars().first()

                if not existing_attempt:
                    attempt = Attempt(
                        skill_id=skill.id,
                        user_id=row['user_id'],
                        timestamp=row['timestamp'],
                        outcome=row['outcome'],
                        score=row['score'],
                        notes=row['notes']
                    )
                    session.add(attempt)

                    # Update skill stats
                    # Determine if pass (HIT)
                    is_pass = row['outcome'] == 'HIT'
                    if is_pass:
                        skill.current_streak += 1
                        if skill.current_streak > skill.best_streak:
                            skill.best_streak = skill.current_streak
                    else:
                        skill.current_streak = 0

            session.commit()
            logger.info(f"Loaded {len(df)} records.")
        except Exception as e:
            session.rollback()
            logger.error(f"Error loading data: {e}")
            raise
        finally:
            session.close()

    def update_aggregates(self, date_str):
        session = self.Session()
        try:
            # Parse date string to range
            start_date = datetime.strptime(date_str, "%Y-%m-%d")
            # For simplicity, assume aggregations are per day based on string match or range
            # Here we just re-calc for the specific date entry in daily_aggregates

            # Since timestamp is datetime, we need to filter by day
            # SQLite specific date function usage or python filtering might be needed depending on DB
            # We'll use python side filtering if volume is low, or SQL functions.
            # Let's use SQL logic compatible with SQLite for now: strftime

            # Fetch all attempts for the day and aggregate in python or simple query

            # Assuming sqlite for this exercise
            # Using sqlalchemy.case instead of func.case for better compatibility or correct args
            from sqlalchemy import case

            result = session.query(
                func.count(Attempt.id),
                func.sum(case((Attempt.outcome == 'HIT', 1), else_=0)),
                func.avg(Attempt.score)
            ).filter(func.date(Attempt.timestamp) == date_str).one()

            total, passes, avg_score = result
            if total is None: total = 0
            if passes is None: passes = 0
            if avg_score is None: avg_score = 0.0

            fail_count = total - passes

            # Upsert DailyAggregate
            agg = session.get(DailyAggregate, date_str)
            if not agg:
                agg = DailyAggregate(date=date_str)
                session.add(agg)

            agg.total_attempts = total
            agg.pass_count = passes
            agg.fail_count = fail_count
            agg.average_score = avg_score

            session.commit()
            logger.info(f"Updated aggregates for {date_str}")
            return agg

        except Exception as e:
            session.rollback()
            logger.error(f"Error updating aggregates: {e}")
            raise
        finally:
            session.close()

    def log_audit(self, run_id, status, records_processed, errors):
        session = self.Session()
        try:
            audit = IngestionAudit(
                run_id=run_id,
                status=status,
                records_processed=records_processed,
                errors=str(errors) if errors else None
            )
            session.add(audit)
            session.commit()
        except Exception as e:
            logger.error(f"Failed to write audit log: {e}")
            session.rollback()
        finally:
            session.close()
