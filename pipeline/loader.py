from sqlalchemy.orm import Session
from sqlalchemy import select, func, and_
from pipeline.models import Skill, Attempt, DailyAggregate, IngestionAudit
import logging
import pandas as pd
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
            # 1. Vectorized Skill Resolution
            # Identify Unique Skills in DataFrame
            unique_skills_df = df[['name', 'category', 'difficulty', 'level']].drop_duplicates(subset=['name', 'category'])

            unique_names = unique_skills_df['name'].unique().tolist()
            unique_categories = unique_skills_df['category'].unique().tolist()

            # Fetch potentially matching existing skills
            stmt = select(Skill).where(and_(
                Skill.name.in_(unique_names),
                Skill.category.in_(unique_categories)
            ))
            existing_skills = session.execute(stmt).scalars().all()

            # Create DataFrame for existing skills
            existing_skills_data = [{'name': s.name, 'category': s.category, 'skill_id': s.id} for s in existing_skills]
            existing_skills_df = pd.DataFrame(existing_skills_data)

            if existing_skills_df.empty:
                existing_skills_df = pd.DataFrame(columns=['name', 'category', 'skill_id'])

            # Identify Missing Skills
            merged_skills = pd.merge(unique_skills_df, existing_skills_df, on=['name', 'category'], how='left')
            missing_skills_df = merged_skills[merged_skills['skill_id'].isna()].copy()

            # Insert Missing Skills
            if not missing_skills_df.empty:
                # Generate IDs
                missing_skills_df['id'] = [str(uuid.uuid4()) for _ in range(len(missing_skills_df))]

                # Prepare for insert
                skills_to_insert = missing_skills_df[['id', 'name', 'category', 'difficulty', 'level']].to_dict('records')
                session.bulk_insert_mappings(Skill, skills_to_insert)

                # Update map with new skills
                new_skills_map = missing_skills_df[['name', 'category', 'id']].rename(columns={'id': 'skill_id'})
                existing_skills_df = pd.concat([existing_skills_df, new_skills_map], ignore_index=True)

            # Map skill_id to main DataFrame
            df_with_ids = pd.merge(df, existing_skills_df, on=['name', 'category'], how='left')

            # Prepare attempts_to_check equivalent (DataFrame with skill_id)
            if df_with_ids.empty:
                return

            # Proceed to Attempt filtering using df_with_ids

            # 2. Batch Check Existing Attempts
            user_ids = df_with_ids['user_id'].unique().tolist()
            min_ts = df_with_ids['timestamp'].min()
            max_ts = df_with_ids['timestamp'].max()

            stmt = select(Attempt.user_id, Attempt.skill_id, Attempt.timestamp).where(and_(
                Attempt.user_id.in_(user_ids),
                Attempt.timestamp >= min_ts,
                Attempt.timestamp <= max_ts
            ))

            existing_results = session.execute(stmt).all()

            # Create DataFrame for existing attempts
            existing_attempts_data = [{'user_id': r.user_id, 'skill_id': r.skill_id, 'timestamp': r.timestamp} for r in existing_results]
            existing_attempts_df = pd.DataFrame(existing_attempts_data)

            if existing_attempts_df.empty:
                existing_attempts_df = pd.DataFrame(columns=['user_id', 'skill_id', 'timestamp'])
            else:
                # Ensure timestamp is compatible for merge
                existing_attempts_df['timestamp'] = pd.to_datetime(existing_attempts_df['timestamp'], utc=True)

            # Deduplicate intra-batch attempts
            df_deduped = df_with_ids.drop_duplicates(subset=['user_id', 'skill_id', 'timestamp'])

            # 3. Filter New Attempts using Anti-Join
            merged_attempts = pd.merge(df_deduped, existing_attempts_df, on=['user_id', 'skill_id', 'timestamp'], how='left', indicator=True)
            new_attempts_df = merged_attempts[merged_attempts['_merge'] == 'left_only'].copy()

            if not new_attempts_df.empty:
                # Generate IDs
                new_attempts_df['id'] = [str(uuid.uuid4()) for _ in range(len(new_attempts_df))]

                # Prepare for insert
                cols_to_insert = ['id', 'skill_id', 'user_id', 'timestamp', 'outcome', 'score', 'notes']
                attempts_data = new_attempts_df[cols_to_insert].to_dict('records')

                session.bulk_insert_mappings(Attempt, attempts_data)
                logger.info(f"Inserted {len(attempts_data)} new attempts.")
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
