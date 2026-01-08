from sqlalchemy.orm import Session
from sqlalchemy import select, func, and_
from pipeline.models import Skill, Attempt, DailyAggregate, IngestionAudit
import logging
from datetime import datetime

logger = logging.getLogger(__name__)

class Loader:
    def __init__(self, session_factory):
        self.Session = session_factory

    def load_data(self, df):
        if df.empty:
            logger.info("No data to load.")
            return

        session = self.Session()
        try:
            # OPTIMIZATION: Cache existing skills to avoid N+1 queries inside the loop.
            # Fetch all unique (name, category) pairs from the input dataframe first?
            # Or simpler: fetch all skills if table is small, or build cache on demand but keep in memory.
            # For this context, let's pre-fetch all skills since we don't know which ones are needed and
            # the table is likely smaller than the input rows in a long run, or we can just fetch what we need.
            # A good middle ground for bulk loading:
            # 1. Identify unique skills in input DF.
            # 2. Fetch those from DB.
            # 3. Create missing ones.
            # 4. Use in-memory map for the loop.

            # Simple in-memory cache for this session
            # Key: (name, category), Value: Skill object
            existing_skills = session.execute(select(Skill)).scalars().all()
            skill_cache = {(s.name, s.category): s for s in existing_skills}

            for _, row in df.iterrows():
                # 1. Upsert Skill
                skill_key = (row['name'], row['category'])
                skill = skill_cache.get(skill_key)

                if not skill:
                    skill = Skill(
                        name=row['name'],
                        category=row['category'],
                        difficulty=row['difficulty'],
                        level=row['level']
                    )
                    session.add(skill)
                    session.flush() # flush to get ID
                    skill_cache[skill_key] = skill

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
