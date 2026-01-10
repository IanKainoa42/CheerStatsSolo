import os
import sys
import logging
import uuid
import json
from datetime import datetime, timedelta, timezone
from apscheduler.schedulers.blocking import BlockingScheduler
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

# Ensure the pipeline package is in path
sys.path.append(os.path.join(os.path.dirname(__file__), '..'))

from pipeline.models import Base, ReviewQueue
from pipeline.ingestor import Ingestor
from pipeline.transformer import Transformer
from pipeline.loader import Loader
from pipeline.reporter import Reporter

# Configure logging
logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(name)s - %(levelname)s - %(message)s')
logger = logging.getLogger(__name__)

# Config
DB_URL = os.getenv("DB_URL", "sqlite:///cheer_stats.db")
SCHEDULE_TIME = os.getenv("SCHEDULE_TIME", "02:00") # Run at 2 AM
TIMEZONE = "America/Los_Angeles"

# Database Setup
engine = create_engine(DB_URL)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

def init_db():
    Base.metadata.create_all(bind=engine)

def sanitize_pii(row_data):
    """
    Redacts sensitive PII fields from a row dictionary.
    Returns a new dictionary with redacted values.
    """
    safe_row = row_data.copy()
    # Redact sensitive fields
    if 'user_id' in safe_row:
        safe_row['user_id'] = "***REDACTED***"
    if 'notes' in safe_row:
        safe_row['notes'] = "***REDACTED***"
    if 'user' in safe_row:
        safe_row['user'] = "***REDACTED***"
    return safe_row

def sanitize_for_logging(anomalies):
    """
    Sanitize anomaly data for logging to prevent PII leakage.
    Returns a list of sanitized anomaly dictionaries.
    """
    sanitized = []
    # Only process the first few for examples
    for anomaly in anomalies[:3]:
        safe_anomaly = anomaly.copy()
        if 'row' in safe_anomaly:
            safe_anomaly['row'] = sanitize_pii(safe_anomaly['row'])
        sanitized.append(safe_anomaly)
    return sanitized

def run_pipeline():
    run_id = str(uuid.uuid4())
    logger.info(f"Starting pipeline run {run_id}")

    loader = Loader(SessionLocal)

    try:
        # 1. Determine date to process (yesterday)
        # Using UTC for consistency, but business logic might require LA time day boundaries.
        # Let's assume the source data assumes UTC days or we request by UTC date.
        process_date = datetime.now(timezone.utc) - timedelta(days=1)

        # 2. Ingest
        ingestor = Ingestor()
        raw_data, errors = ingestor.fetch_data(process_date)

        if not raw_data:
            logger.warning("No data fetched.")
            loader.log_audit(run_id, "success", 0, errors)
            return

        # 3. Transform
        transformer = Transformer()
        df = transformer.normalize(raw_data)
        df = transformer.deduplicate(df)
        df, anomalies = transformer.validate(df)

        if anomalies:
            sanitized_examples = sanitize_for_logging(anomalies)
            logger.warning(f"Found {len(anomalies)} anomalies. Examples: {sanitized_examples}")
            # Route these to a review queue table
            session = SessionLocal()
            try:
                for anomaly in anomalies:
                    # 'row' contains timestamps which are not JSON serializable by default
                    # We need to handle that. Pandas timestamps can be converted to isoformat string.
                    row_data = anomaly.get('row', {})

                    # Sanitize PII before processing
                    row_data = sanitize_pii(row_data)

                    # Convert any timestamp objects to string
                    clean_row = {}
                    for k, v in row_data.items():
                         if hasattr(v, 'isoformat'):
                             clean_row[k] = v.isoformat()
                         else:
                             clean_row[k] = v

                    queue_item = ReviewQueue(
                        run_id=run_id,
                        row_data=json.dumps(clean_row),
                        reason=json.dumps(anomaly.get('issues', [])),
                        status='pending'
                    )
                    session.add(queue_item)
                session.commit()
                logger.info(f"Inserted {len(anomalies)} anomalies into review queue.")
            except Exception as e:
                logger.error(f"Failed to insert anomalies into review queue: {e}")
                session.rollback()
            finally:
                session.close()

        # 4. Load
        loader.load_data(df)

        # 5. Aggregate
        # We use the date string from the process_date
        date_str = process_date.strftime("%Y-%m-%d")
        loader.update_aggregates(date_str)

        # 6. Audit Success
        loader.log_audit(run_id, "success", len(df), errors)

        # 7. Report
        reporter = Reporter(SessionLocal)
        reporter.generate_report(run_id)
        reporter.check_health()

    except Exception as e:
        logger.error(f"Pipeline failed: {e}", exc_info=True)
        loader.log_audit(run_id, "failed", 0, str(e))
        # Trigger critical alert here

if __name__ == "__main__":
    init_db()

    # Check if running as one-off script or scheduler
    if len(sys.argv) > 1 and sys.argv[1] == "--now":
        run_pipeline()
    else:
        scheduler = BlockingScheduler(timezone=TIMEZONE)
        hour, minute = map(int, SCHEDULE_TIME.split(":"))
        scheduler.add_job(run_pipeline, 'cron', hour=hour, minute=minute)
        logger.info(f"Scheduler started. Job scheduled for {SCHEDULE_TIME} {TIMEZONE}")
        try:
            scheduler.start()
        except (KeyboardInterrupt, SystemExit):
            pass
