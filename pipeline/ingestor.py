import time
import random
import uuid
from datetime import datetime, timedelta, timezone
import json
import logging
from pipeline.security import redact_text

logger = logging.getLogger(__name__)

class Ingestor:
    def __init__(self):
        # Configuration for "sources" would go here
        pass

    def fetch_data(self, date):
        """
        Fetches data for the given date (datetime object).
        Simulates fetching from an API with retry logic.
        """
        logger.info(f"Fetching data for {date.date()}")

        # Simulate multiple sources
        sources = ["api_source_1", "file_source_1"]
        all_data = []
        errors = []

        for source in sources:
            try:
                data = self._fetch_from_source_with_retry(source, date)
                all_data.extend(data)
            except Exception as e:
                safe_source = redact_text(str(source))
                safe_error = redact_text(str(e))
                logger.error(f"Failed to fetch from {safe_source}: {safe_error}")
                errors.append(f"{safe_source}: {safe_error}")

        return all_data, errors

    def _fetch_from_source_with_retry(self, source, date, max_retries=5):
        attempt = 0
        while attempt < max_retries:
            try:
                return self._mock_api_call(source, date)
            except Exception as e:
                attempt += 1
                wait_time = 2 ** attempt # Exponential backoff
                safe_source = redact_text(str(source))
                logger.warning(f"Error fetching from {safe_source}, retrying in {wait_time}s... ({attempt}/{max_retries})")
                time.sleep(wait_time)

        safe_source = redact_text(str(source))
        raise Exception(f"Max retries exceeded for {safe_source}")

    def _mock_api_call(self, source, date):
        # Simulate network delay
        time.sleep(0.1)

        # Simulate random failure
        if random.random() < 0.1:
            raise Exception("Network error")

        # Generate mock data
        records = []
        num_records = random.randint(10, 50)

        base_timestamp = datetime.combine(date, datetime.min.time(), tzinfo=timezone.utc)

        for _ in range(num_records):
            # 5% chance of creating a duplicate
            is_duplicate = random.random() < 0.05

            record = {
                "source_id": str(uuid.uuid4()) if not is_duplicate else "dup-id",
                "user": "user_123",
                "skill_name": random.choice(["Back Handspring", "Full Twist", "Tuck", "Layout"]),
                "category": random.choice(["Tumbling", "Stunts", "Jumps", "Unknown"]),
                "difficulty_level": random.randint(1, 5),
                "timestamp": (base_timestamp + timedelta(hours=random.randint(0, 23), minutes=random.randint(0, 59))).isoformat(),
                "result": random.choice(["HIT", "MISS", "TOUCH", "FALL"]),
                "notes": "Good effort" if random.random() > 0.5 else "",
                # Source specific fields that need normalization
                "duration_seconds": random.uniform(1.0, 5.0)
            }
            records.append(record)

            if is_duplicate:
                # Add the duplicate again
                records.append(record)

        return records
