from sqlalchemy.orm import Session
from sqlalchemy import select, func, and_
from sqlalchemy.exc import SQLAlchemyError
from pipeline.models import Skill, Attempt, DailyAggregate, IngestionAudit
import logging
import uuid
from datetime import datetime, timedelta, timezone
from pipeline.security import redact_text, sanitize_csv_injection
import pandas as pd
from dateutil import parser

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
            # --- 1. Resolve Skills (Bulk) ---

            # Get unique skills from DataFrame
            # Group by name and category to get unique combinations
            # We take the first difficulty/level encountered if any
            skill_cols = ['name', 'category']
            if 'difficulty' in df.columns:
                skill_cols.append('difficulty')
            if 'level' in df.columns:
                skill_cols.append('level')

            unique_skills_df = df[skill_cols].drop_duplicates(subset=['name', 'category'])

            unique_names = unique_skills_df['name'].unique().tolist()
            unique_categories = unique_skills_df['category'].unique().tolist()

            # Fetch existing skills
            stmt = select(Skill.id, Skill.name, Skill.category).where(and_(
                Skill.name.in_(unique_names),
                Skill.category.in_(unique_categories)
            ))
            existing_skills = session.execute(stmt).all()
            # Map (name, category) -> Skill ID
            skill_map = {(s.name, s.category): s.id for s in existing_skills}

            # Identify new skills
            new_skills_to_insert = []

            for row in unique_skills_df.itertuples(index=False):
                skill_key = (row.name, row.category)
                if skill_key not in skill_map:
                    new_id = str(uuid.uuid4())
                    # Add to map immediately so we can use it for attempts
                    skill_map[skill_key] = new_id

                    new_skills_to_insert.append({
                        'id': new_id,
                        'name': row.name,
                        'category': row.category,
                        'difficulty': getattr(row, 'difficulty', None),
                        'level': getattr(row, 'level', None)
                    })

            if new_skills_to_insert:
                session.bulk_insert_mappings(Skill, new_skills_to_insert)
                logger.info(f"Inserted {len(new_skills_to_insert)} new skills.")

            # --- 2. Resolve Attempts (Bulk) ---

            attempts_to_check = []

            for row in df.itertuples(index=False):
                skill_key = (row.name, row.category)
                # skill_map should have all keys now
                if skill_key in skill_map:
                    skill_id = skill_map[skill_key]

                    # Handle timestamp parsing
                    ts = row.timestamp
                    if isinstance(ts, str):
                        try:
                            ts = parser.parse(ts)
                        except (ValueError, OverflowError) as e:
                            # Skip rows with unparseable timestamps
                            logger.warning(f"Skipping row with invalid timestamp: {redact_text(str(e))}")
                            continue

                    attempts_to_check.append({
                        'id': str(uuid.uuid4()), # Generate ID here for insertion
                        'user_id': row.user_id,
                        'skill_id': skill_id,
                        'timestamp': ts,
                        'outcome': row.outcome,
                        'score': getattr(row, 'score', None),
                        'notes': getattr(row, 'notes', None)
                    })

            if not attempts_to_check:
                return

            # Batch Check Existing Attempts
            # We need to check if (user_id, skill_id, timestamp) exists
            user_ids = list(set(a['user_id'] for a in attempts_to_check))
            timestamps = [a['timestamp'] for a in attempts_to_check]
            min_ts = min(timestamps)
            max_ts = max(timestamps)

            # Fetch existing attempts keys
            stmt = select(Attempt.user_id, Attempt.skill_id, Attempt.timestamp).where(and_(
                Attempt.user_id.in_(user_ids),
                Attempt.timestamp >= min_ts,
                Attempt.timestamp <= max_ts
            ))

            existing_results = session.execute(stmt).all()
            # Create a set of keys for fast lookup
            # Convert DB timestamp to bare object if needed, but SQLAlchemy usually returns aware datetime if column is aware
            existing_keys = set((r.user_id, r.skill_id, r.timestamp) for r in existing_results)

            new_attempts_data = []
            current_batch_keys = set() # To prevent duplicates within the batch itself

            for attempt_data in attempts_to_check:
                key = (attempt_data['user_id'], attempt_data['skill_id'], attempt_data['timestamp'])

                if key not in existing_keys and key not in current_batch_keys:
                    new_attempts_data.append(attempt_data)
                    current_batch_keys.add(key)

            if new_attempts_data:
                session.bulk_insert_mappings(Attempt, new_attempts_data)
                logger.info(f"Inserted {len(new_attempts_data)} new attempts.")
            else:
                logger.info("No new attempts to insert.")

            session.commit()

        except SQLAlchemyError as e:
            session.rollback()
            logger.error(f"Database error loading data: {redact_text(str(e))}")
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

        except (SQLAlchemyError, ValueError) as e:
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
        except SQLAlchemyError as e:
            logger.error(f"Failed to write audit log: {redact_text(str(e))}")
            session.rollback()
        finally:
            session.close()
