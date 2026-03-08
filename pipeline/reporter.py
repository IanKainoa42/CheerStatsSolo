import logging
from sqlalchemy import select, func, desc
from sqlalchemy.exc import SQLAlchemyError
from pipeline.models import IngestionAudit, DailyAggregate
from datetime import datetime, timezone
from pipeline.security import redact_text

logger = logging.getLogger(__name__)

class Reporter:
    def __init__(self, session_factory):
        self.Session = session_factory

    def generate_report(self, run_id):
        session = self.Session()
        try:
            # Get current run info
            audit = session.execute(select(IngestionAudit).where(IngestionAudit.run_id == run_id)).scalars().first()
            if not audit:
                logger.error("Audit record not found for reporting")
                return

            # Get latest aggregate
            # Assuming today's date
            date_str = datetime.now(timezone.utc).strftime("%Y-%m-%d") # Use processing date
            # Actually, we processed "yesterday's" data usually, so we should look at that.
            # But let's just grab the most recent one or the one matching the processed date.

            # For this simplified reporter, let's just query the DailyAggregate for today (or the date we just processed)
            # Since we don't pass the date explicitly here, let's find the aggregate with the highest date
            agg = session.execute(select(DailyAggregate).order_by(desc(DailyAggregate.date))).scalars().first()

            report = {
                "status": audit.status,
                "records_processed": audit.records_processed,
                "errors": audit.errors,
                "aggregate_date": agg.date if agg else "N/A",
                "total_attempts": agg.total_attempts if agg else 0,
                "pass_rate": f"{(agg.pass_count / agg.total_attempts * 100):.1f}%" if agg and agg.total_attempts > 0 else "0%"
            }

            self._send_alert(report)
            return report

        except Exception as e:
            logger.error(f"Error generating report: {redact_text(str(e))}")
        finally:
            session.close()

    def _send_alert(self, report):
        """
        Mock sending to Slack/Email
        """
        msg = f"""
        [Cheer Skill Tracker] Daily Ingestion Report
        ------------------------------------------
        Status: {report['status']}
        Records Processed: {report['records_processed']}
        Errors: {report['errors'] or 'None'}

        Daily Stats ({report['aggregate_date']}):
        Total Attempts: {report['total_attempts']}
        Pass Rate: {report['pass_rate']}
        """
        logger.info(msg)
        # In real world: requests.post(SLACK_WEBHOOK, json={"text": msg})

    def check_health(self):
        session = self.Session()
        try:
            # Check last successful ingest
            last_success = session.execute(
                select(IngestionAudit)
                .where(IngestionAudit.status == 'success')
                .order_by(desc(IngestionAudit.timestamp))
            ).scalars().first()

            if not last_success:
                logger.warning("HEALTH CHECK: No successful ingestion found.")
                return False

            # Check if it was recent (e.g., within last 25 hours)
            now = datetime.now(timezone.utc)
            # Ensure last_success.timestamp is timezone aware
            last_ts = last_success.timestamp
            if last_ts.tzinfo is None:
                last_ts = last_ts.replace(tzinfo=timezone.utc)

            if (now - last_ts).total_seconds() > 25 * 3600:
                logger.error(f"HEALTH CHECK: Last successful ingest was too long ago: {last_ts}")
                return False

            logger.info("HEALTH CHECK: Passed.")
            return True

        except Exception as e:
            logger.error(f"HEALTH CHECK FAILED: {redact_text(str(e))}")
            return False
        finally:
            session.close()
