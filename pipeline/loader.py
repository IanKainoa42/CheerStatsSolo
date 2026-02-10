from sqlalchemy.orm import Session
from sqlalchemy import select, func, and_
from pipeline.models import Skill, Attempt, DailyAggregate, IngestionAudit
import logging
import uuid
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
            # 1. Bulk Resolve Skills
            unique_names = df['name'].unique().tolist()
            unique_categories = df['category'].unique().tolist()

            stmt = select(Skill).where(and_(
                Skill.name.in_(unique_names),
                Skill.category.in_(unique_categories)
            ))
            existing_skills = session.execute(stmt).scalars().all()
            # Map (name, category) -> skill_id
            skill_map = {(s.name, s.category): s.id for s in existing_skills}

            # Identify and Insert New Skills
            # Use unique pairs from DF to avoid iterating all rows
            unique_skills_df = df[['name', 'category', 'difficulty', 'level']].drop_duplicates(subset=['name', 'category'])
            new_skills_data = []

            # Using itertuples is significantly faster than iterrows
            for row in unique_skills_df.itertuples(index=False):
                key = (row.name, row.category)
                if key not in skill_map:
                    new_id = str(uuid.uuid4())
                    new_skills_data.append({
                        'id': new_id,
                        'name': row.name,
                        'category': row.category,
                        'difficulty': row.difficulty,
                        'level': row.level
                    })
                    skill_map[key] = new_id

            if new_skills_data:
                session.bulk_insert_mappings(Skill, new_skills_data)
                logger.info(f"Inserted {len(new_skills_data)} new skills.")

            # 2. Prepare Attempts Check
            user_ids = df['user_id'].unique().tolist()
            min_ts = df['timestamp'].min()
            max_ts = df['timestamp'].max()

            # Fetch existing attempts to avoid duplicates
            stmt = select(Attempt.user_id, Attempt.skill_id, Attempt.timestamp).where(and_(
                Attempt.user_id.in_(user_ids),
                Attempt.timestamp >= min_ts,
                Attempt.timestamp <= max_ts
            ))
            existing_results = session.execute(stmt).all()
            existing_keys = set((r.user_id, r.skill_id, r.timestamp) for r in existing_results)

            # 3. Prepare and Insert New Attempts
            new_attempts_data = []

            # Use itertuples for speed
            for row in df.itertuples(index=False):
                # row has user_id, timestamp, outcome, score, notes, name, category
                skill_id = skill_map.get((row.name, row.category))
                if not skill_id:
                    # Should not happen if logic above is correct
                    continue

                key = (row.user_id, skill_id, row.timestamp)

                if key not in existing_keys:
                    new_attempts_data.append({
                        'id': str(uuid.uuid4()),
                        'skill_id': skill_id,
                        'user_id': row.user_id,
                        'timestamp': row.timestamp,
                        'outcome': row.outcome,
                        'score': row.score,
                        'notes': row.notes
                    })
                    existing_keys.add(key)

            if new_attempts_data:
                session.bulk_insert_mappings(Attempt, new_attempts_data)
                logger.info(f"Inserted {len(new_attempts_data)} new attempts.")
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
