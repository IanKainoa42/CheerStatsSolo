from sqlalchemy.orm import Session
from sqlalchemy import select, func, and_
from pipeline.models import Skill, Attempt, DailyAggregate, IngestionAudit
import logging
import uuid
from datetime import datetime, timedelta, timezone
from pipeline.security import redact_text, sanitize_csv_injection
import pandas as pd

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
            # Convert to list of tuples for easy processing
            unique_skills_df = df[['name', 'category']].drop_duplicates()
            # If difficulty/level are present, we might want to take the first one or latest
            # But for identification, name+category is the key.

            # Fetch existing skills
            # optimization: fetch all skills for the names present
            unique_names = unique_skills_df['name'].unique().tolist()
            unique_categories = unique_skills_df['category'].unique().tolist()

            stmt = select(Skill.id, Skill.name, Skill.category).where(and_(
                Skill.name.in_(unique_names),
                Skill.category.in_(unique_categories)
            ))
            existing_skills = session.execute(stmt).all()

            # Map (name, category) -> skill_id
            skill_map = {(s.name, s.category): s.id for s in existing_skills}

            # Identify new skills
            new_skills_data = []

            # Use iterrows or itertuples on the unique set
            # We need difficulty and level if available.
            # Let's group by name, category and take the first row's difficulty/level to be safe
            # Or just iterate the original df and check map? No, iterate unique.

            for row in unique_skills_df.itertuples(index=False):
                skill_key = (row.name, row.category)
                if skill_key not in skill_map:
                    skill = Skill(
                        name=row.name,
                        category=row.category,
                        difficulty=getattr(row, 'difficulty', None),
                        level=getattr(row, 'level', None)
                    )
                    new_skills.append(skill)
                    # Don't update map yet, waiting for IDs

            for row in unique_skills_full.itertuples(index=False):
                key = (row.name, row.category)
                if key not in skill_map:
                    new_id = str(uuid.uuid4())
                    skill_map[key] = new_id
                    new_skills_data.append({
                        'id': new_id,
                        'name': row.name,
                        'category': row.category,
                        'difficulty': getattr(row, 'difficulty', None),
                        'level': getattr(row, 'level', None)
                    })

                # Update map with new skills
                for s in new_skills:
                    skill_map[(s.name, s.category)] = s.id

            attempts_to_check = []

            for row in df.itertuples(index=False):
                skill_key = (row.name, row.category)
                skill_id = skill_map[skill_key]

                attempts_to_check.append({
                    'user_id': row.user_id,
                    'skill_id': skill_id,
                    'timestamp': row.timestamp,
                    'outcome': row.outcome,
                    'score': getattr(row, 'score', None),
                    'notes': getattr(row, 'notes', None)
                })

            if not attempts_to_check:
                return

            attempts_df = pd.DataFrame(attempts_to_check)

            # 2. Batch Check Existing Attempts
            user_ids = attempts_df['user_id'].unique().tolist()
            min_ts = attempts_df['timestamp'].min()
            max_ts = attempts_df['timestamp'].max()

            user_ids = list(set(a['user_id'] for a in attempts_to_check))
            timestamps = [a['timestamp'] for a in attempts_to_check]
            if not timestamps:
                 # Should not happen
                 return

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
            # Ensure timestamp matching is precise. If DB truncates, this might be issue.
            # Assuming DB stores same precision.
            existing_keys = set((r.user_id, r.skill_id, r.timestamp) for r in existing_results)

            # 3. Filter and Insert New Attempts
            new_attempts_data = []
            current_batch_keys = set()

            new_attempts_data = []
            # Also keep track of what we are about to insert to avoid duplicates within the batch itself
            batch_keys = set()

                if key not in existing_keys and key not in current_batch_keys:
                    new_attempts_data.append({
                        'skill_id': attempt_data['skill_id'],
                        'user_id': attempt_data['user_id'],
                        'timestamp': attempt_data['timestamp'],
                        'outcome': attempt_data['outcome'],
                        'score': attempt_data['score'],
                        'notes': attempt_data['notes']
                    })
                    current_batch_keys.add(key)

            if new_attempts_data:
                session.bulk_insert_mappings(Attempt, new_attempts_data)
                logger.info(f"Inserted {len(new_attempts_data)} new attempts.")
            else:
                logger.info("No new attempts to insert.")

            session.commit()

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
