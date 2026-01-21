import pandas as pd
import logging
from datetime import datetime, timezone
from pipeline.security import sanitize_csv_injection

logger = logging.getLogger(__name__)

class Transformer:
    def __init__(self):
        # Canonical mappings
        self.category_mapping = {
            "Tumbling": "Tumbling",
            "Stunts": "Stunts",
            "Jumps": "Jumps",
            "Unknown": "Other"
        }
        self.outcome_score_mapping = {
            "HIT": 10.0,
            "TOUCH": 8.0,
            "FALL": 5.0,
            "MISS": 0.0
        }

    def normalize(self, raw_data):
        if not raw_data:
            return pd.DataFrame()

        df = pd.DataFrame(raw_data)

        # 1. Normalize field names
        df = df.rename(columns={
            "user": "user_id",
            "skill_name": "name",
            "difficulty_level": "level",
            "result": "outcome"
        })

        # 2. Convert timestamps to UTC
        # Assuming input is ISO format string. If it's already datetime, this handles it.
        # Use format='ISO8601' or 'mixed' to handle various formats better
        df['timestamp'] = pd.to_datetime(df['timestamp'], utc=True, format='ISO8601')

        # 3. Map categories
        df['category'] = df['category'].map(self.category_mapping).fillna("Other")

        # SECURITY: Sanitize for CSV Injection
        # Apply to potential text fields that might be exported or displayed
        # We process 'outcome' before mapping score, but valid outcomes (HIT, MISS, etc.)
        # don't start with dangerous chars so they are unaffected.
        text_cols = ['user_id', 'name', 'outcome', 'notes']
        for col in text_cols:
            if col in df.columns:
                 df[col] = df[col].apply(sanitize_csv_injection)

        # 4. Calculate score based on outcome
        # If 'outcome' was malicious (e.g. "+1"), it is now "'+1", which won't match mapping keys.
        # This correctly results in 0.0 score.
        df['score'] = df['outcome'].map(self.outcome_score_mapping).fillna(0.0)

        # 5. Add 'difficulty' string description based on level (mock logic)
        df['difficulty'] = df['level'].apply(lambda x: "Elite" if x >= 5 else ("Advanced" if x >= 3 else "Intermediate"))

        # 6. Sort by timestamp to ensure chronological processing (important for streaks)
        df = df.sort_values(by='timestamp')

        return df

    def deduplicate(self, df):
        if df.empty:
            return df

        initial_count = len(df)

        # Deduplicate based on user_id, name (skill), and timestamp
        # In a real scenario, we might have a strict source ID, but the prompt suggested {user_id, skill_id, timestamp}
        # Since we generate skill_id later (or look it up), we use 'name' as proxy for skill identity here.
        df = df.drop_duplicates(subset=['user_id', 'name', 'timestamp'])

        final_count = len(df)
        if initial_count != final_count:
            logger.info(f"Removed {initial_count - final_count} duplicates.")

        return df

    def validate(self, df):
        if df.empty:
            return df, []

        anomalies = []
        valid_indices = []

        now = datetime.now(timezone.utc)

        for index, row in df.iterrows():
            issues = []

            # Check required fields
            if pd.isna(row['user_id']):
                issues.append("Missing user_id")
            if pd.isna(row['name']):
                issues.append("Missing skill name")

            # Value ranges
            if not (1 <= row['level'] <= 10): # Assuming level 1-10
                issues.append(f"Level {row['level']} out of bounds")

            # Timestamp check (not in future)
            if row['timestamp'] > now:
                issues.append(f"Future timestamp: {row['timestamp']}")

            # SECURITY: Input Length Validation (DoS Prevention)
            # Enforce limits on string fields to prevent DB bloat, memory exhaustion, or UI issues.
            if 'notes' in row and isinstance(row['notes'], str) and len(row['notes']) > 500:
                issues.append(f"Notes too long ({len(row['notes'])} chars). Max 500.")
            if 'user_id' in row and isinstance(row['user_id'], str) and len(row['user_id']) > 100:
                issues.append(f"User ID too long ({len(row['user_id'])} chars). Max 100.")
            if 'name' in row and isinstance(row['name'], str) and len(row['name']) > 100:
                issues.append(f"Skill name too long ({len(row['name'])} chars). Max 100.")
            if 'category' in row and isinstance(row['category'], str) and len(row['category']) > 50:
                issues.append(f"Category too long ({len(row['category'])} chars). Max 50.")
            if 'outcome' in row and isinstance(row['outcome'], str) and len(row['outcome']) > 20:
                issues.append(f"Outcome too long ({len(row['outcome'])} chars). Max 20.")

            # Limit 'user_id' to 100 characters
            if 'user_id' in row and isinstance(row['user_id'], str) and len(row['user_id']) > 100:
                 issues.append(f"User ID too long ({len(row['user_id'])} chars). Max 100.")

            # Limit 'name' (skill name) to 100 characters
            if 'name' in row and isinstance(row['name'], str) and len(row['name']) > 100:
                 issues.append(f"Skill name too long ({len(row['name'])} chars). Max 100.")

            # Limit 'category' to 50 characters
            if 'category' in row and isinstance(row['category'], str) and len(row['category']) > 50:
                 issues.append(f"Category too long ({len(row['category'])} chars). Max 50.")

            # Limit 'outcome' to 20 characters
            if 'outcome' in row and isinstance(row['outcome'], str) and len(row['outcome']) > 20:
                 issues.append(f"Outcome too long ({len(row['outcome'])} chars). Max 20.")

            # Validate other string fields for excessive length (DoS / Storage Bloat prevention)
            if 'user_id' in row and isinstance(row['user_id'], str) and len(row['user_id']) > 100:
                issues.append(f"User ID too long ({len(row['user_id'])} chars). Max 100.")

            if 'name' in row and isinstance(row['name'], str) and len(row['name']) > 100:
                issues.append(f"Skill name too long ({len(row['name'])} chars). Max 100.")

            if 'category' in row and isinstance(row['category'], str) and len(row['category']) > 50:
                issues.append(f"Category too long ({len(row['category'])} chars). Max 50.")

            if 'outcome' in row and isinstance(row['outcome'], str) and len(row['outcome']) > 20:
                issues.append(f"Outcome too long ({len(row['outcome'])} chars). Max 20.")

            if 'user_id' in row and isinstance(row['user_id'], str) and len(row['user_id']) > 100:
                issues.append(f"User ID too long ({len(row['user_id'])} chars). Max 100.")

            if 'name' in row and isinstance(row['name'], str) and len(row['name']) > 100:
                issues.append(f"Skill name too long ({len(row['name'])} chars). Max 100.")

            if 'category' in row and isinstance(row['category'], str) and len(row['category']) > 50:
                issues.append(f"Category too long ({len(row['category'])} chars). Max 50.")

            if 'outcome' in row and isinstance(row['outcome'], str) and len(row['outcome']) > 20:
                issues.append(f"Outcome too long ({len(row['outcome'])} chars). Max 20.")

            if issues:
                anomalies.append({"index": index, "row": row.to_dict(), "issues": issues})
            else:
                valid_indices.append(index)

        valid_df = df.loc[valid_indices]
        return valid_df, anomalies
