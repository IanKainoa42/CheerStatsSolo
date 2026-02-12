from sqlalchemy.orm import Session
from sqlalchemy import select, func, and_
from pipeline.models import Skill, Attempt, DailyAggregate, IngestionAudit
import logging
from datetime import datetime, timedelta, timezone
from pipeline.security import redact_text, sanitize_csv_injection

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
            # Pre-fetch skills to avoid N+1 queries
            unique_names = df['name'].unique().tolist()
            unique_categories = df['category'].unique().tolist()

            stmt = select(Skill).where(and_(
                Skill.name.in_(unique_names),
                Skill.category.in_(unique_categories)
            ))
            existing_skills = session.execute(stmt).scalars().all()
            skill_map = {(s.name, s.category): s for s in existing_skills}

            # 1. Resolve Skills and Prepare Attempt Data

            # Bulk resolve new skills to minimize DB flushes
            needed_skills = df[['name', 'category', 'difficulty', 'level']].drop_duplicates(subset=['name', 'category'])
            new_skills = []

            for row in needed_skills.itertuples(index=False):
                skill_key = (row.name, row.category)
                if skill_key not in skill_map:
                    skill = Skill(
                        name=row.name,
                        category=row.category,
                        difficulty=row.difficulty,
                        level=row.level
                    )
                    new_skills.append(skill)
                    skill_map[skill_key] = skill

            if new_skills:
                session.add_all(new_skills)
                session.flush() # Flush once for all new skills to generate IDs

            attempts_to_check = []

            # Use itertuples for faster iteration (approx 10x faster than iterrows)
            for row in df.itertuples(index=False):
                skill = skill_map.get((row.name, row.category))

                attempts_to_check.append({
                    'user_id': row.user_id,
                    'skill_id': skill.id,
                    'timestamp': row.timestamp,
                    'outcome': row.outcome,
                    'score': row.score,
                    'notes': row.notes
                })

            if not attempts_to_check:
                return

            # 2. Batch Check Existing Attempts (Optimize N+1)
            user_ids = list(set(a['user_id'] for a in attempts_to_check))
            min_ts = min(a['timestamp'] for a in attempts_to_check)
            max_ts = max(a['timestamp'] for a in attempts_to_check)

            # Fetch potential matches based on user and time range
            # We filter precisely in Python later
            stmt = select(Attempt.user_id, Attempt.skill_id, Attempt.timestamp).where(and_(
                Attempt.user_id.in_(user_ids),
                Attempt.timestamp >= min_ts,
                Attempt.timestamp <= max_ts
            ))

            existing_results = session.execute(stmt).all()
            # Create a set of existing keys for fast lookup
            existing_keys = set((r.user_id, r.skill_id, r.timestamp) for r in existing_results)

            # 3. Filter and Insert New Attempts
            new_attempts = []
            for attempt_data in attempts_to_check:
                key = (attempt_data['user_id'], attempt_data['skill_id'], attempt_data['timestamp'])

                # Check for duplication within the current batch itself to avoid UniqueConstraint errors if any
                # (though strict DB constraints aren't shown, logical duplication matters)
                # But here we rely on the DB check + Python check against DB.
                # If the input DF has duplicates, they should have been removed by dedup step in transformer.

                if key not in existing_keys:
                    new_attempts.append(Attempt(
                        skill_id=attempt_data['skill_id'],
                        user_id=attempt_data['user_id'],
                        timestamp=attempt_data['timestamp'],
                        outcome=attempt_data['outcome'],
                        score=attempt_data['score'],
                        notes=attempt_data['notes']
                    ))
                    # Add to existing_keys to handle duplicates within the batch if the DF wasn't perfectly deduped
                    existing_keys.add(key)

            if new_attempts:
                session.bulk_save_objects(new_attempts)
                logger.info(f"Inserted {len(new_attempts)} new attempts.")
            else:
                logger.info("No new attempts to insert.")

            session.commit()
            logger.info(f"Processed {len(df)} records.")
        except Exception as e:
            session.rollback()
            logger.error(f"Error loading data: {redact_text(str(e))}")
            raise
        finally:
            session.close()

    def update_aggregates(self, date_str):
        session = self.Session()
        try:
            # Parse date string to range
            # Assume date_str is UTC date as per pipeline logic
            start_date = datetime.strptime(date_str, "%Y-%m-%d").replace(tzinfo=timezone.utc)
            end_date = start_date + timedelta(days=1)

            # Optimize: Use range query instead of func.date() to allow index usage
            from sqlalchemy import case

            result = session.query(
                func.count(Attempt.id),
                func.sum(case((Attempt.outcome == 'HIT', 1), else_=0)),
                func.avg(Attempt.score)
            ).filter(and_(
                Attempt.timestamp >= start_date,
                Attempt.timestamp < end_date
            )).one()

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
            logger.error(f"Error updating aggregates: {redact_text(str(e))}")
            raise
        finally:
            session.close()

    def log_audit(self, run_id, status, records_processed, errors):
        session = self.Session()
        try:
            # Redact secrets, then sanitize for CSV injection as the audit log might be exported
            safe_errors = None
            if errors:
                redacted = redact_text(str(errors))
                safe_errors = sanitize_csv_injection(redacted)

            audit = IngestionAudit(
                run_id=run_id,
                status=status,
                records_processed=records_processed,
                errors=safe_errors
            )
            session.add(audit)
            session.commit()
        except Exception as e:
            logger.error(f"Failed to write audit log: {redact_text(str(e))}")
            session.rollback()
        finally:
            session.close()
