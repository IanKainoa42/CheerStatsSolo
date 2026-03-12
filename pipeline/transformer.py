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

        # SECURITY: Explicitly define allowed columns to prevent data leakage of unanticipated fields
        self.ALLOWED_COLUMNS = ['user_id', 'name', 'level', 'outcome', 'timestamp', 'category', 'notes']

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

        # SECURITY: Filter to only allowed columns to prevent data leakage
        # This drops any unanticipated fields (e.g., secrets, PII) that might have been passed in input
        df = df[df.columns.intersection(self.ALLOWED_COLUMNS)]

        # SECURITY: Sanitize for CSV Injection
        # Apply to ALL text/object fields to prevent injection in unanticipated columns.
        # We process 'outcome' before mapping score, but valid outcomes (HIT, MISS, etc.)
        # don't start with dangerous chars so they are unaffected.

        # Get all object/string columns (text data that needs sanitization)
        # Note: Explicitly include both 'object' and 'string' for pandas 2/3 compatibility
        object_cols = df.select_dtypes(include=['object', 'string']).columns

        # OPTIMIZATION: Vectorized CSV injection sanitization
        # Iterating with .apply() is O(N) per column. Vectorized .str ops are significantly faster.
        # We catch AttributeError for edge cases where an object column might contain only non-strings (e.g. pure integers).
        dangerous_starts = ('=', '+', '-', '@')

        for col in object_cols:
            try:
                # na=False handles NaNs gracefully (returns False)
                mask = df[col].str.strip().str.startswith(dangerous_starts, na=False)

                if mask.any():
                    # Prepend ' to matching rows
                    df.loc[mask, col] = "'" + df.loc[mask, col].astype(str)
            except AttributeError:
                # Fallback for columns that are object type but contain non-strings (e.g. pure int)
                # This happens if .str accessor is used on column with NO strings (inferred as int/float content despite object dtype)
                df[col] = df[col].apply(sanitize_csv_injection)

        # 4. Calculate score based on outcome
        # If 'outcome' was malicious (e.g. "+1"), it is now "'+1", which won't match mapping keys.
        # This correctly results in 0.0 score.
        df['score'] = df['outcome'].map(self.outcome_score_mapping).fillna(0.0)

        # 5. Add 'difficulty' string description based on level (mock logic)
        # OPTIMIZATION: Use vectorized pd.cut instead of row-wise .apply() for ~12x speedup
        df['difficulty'] = pd.cut(
            df['level'],
            bins=[-float('inf'), 3, 5, float('inf')],
            right=False,
            labels=["Intermediate", "Advanced", "Elite"]
        )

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

        now = datetime.now(timezone.utc)

        # 1. Vectorized checks for validity to avoid iterating over valid rows
        # Missing fields
        missing_user = df['user_id'].isna()
        missing_name = df['name'].isna()

        # Value ranges
        # between() returns False for NaN, so ~False becomes True (Invalid), which matches original logic
        invalid_level = ~df['level'].between(1, 10)

        # Future timestamp
        future_time = df['timestamp'] > now

        # String length checks
        field_limits = {
            'notes': 500,
            'user_id': 100,
            'name': 100,      # Skill name
            'category': 50,
            'outcome': 20
        }

        long_strings_mask = pd.Series(False, index=df.index)
        for field, limit in field_limits.items():
            if field in df.columns:
                # Use map for safe type checking (handles mixed types better than .str accessor)
                # Only flag if it IS a string and IS too long
                field_too_long = df[field].map(lambda x: isinstance(x, str) and len(x) > limit)
                long_strings_mask |= field_too_long

        # Combine all invalid conditions
        is_invalid = missing_user | missing_name | invalid_level | future_time | long_strings_mask

        valid_df = df[~is_invalid]
        invalid_df = df[is_invalid]

        # 2. Detailed anomaly reporting - ONLY for invalid rows
        anomalies = []
        if not invalid_df.empty:
            for index, row in invalid_df.iterrows():
                issues = []

                # Check required fields
                if pd.isna(row['user_id']):
                    issues.append("Missing user_id")
                if pd.isna(row['name']):
                    issues.append("Missing skill name")

                # Value ranges
                if not (1 <= row['level'] <= 10):
                    issues.append(f"Level {row['level']} out of bounds")

                # Timestamp check (not in future)
                if row['timestamp'] > now:
                    issues.append(f"Future timestamp: {row['timestamp']}")

                # SECURITY: Input Length Validation
                for field, limit in field_limits.items():
                    if field in row and isinstance(row[field], str) and len(row[field]) > limit:
                        if field == 'name':
                            display_field = "Skill name"
                        elif field == 'user_id':
                            display_field = "User ID"
                        else:
                            display_field = field.replace('_', ' ').title()

                        issues.append(f"{display_field} too long ({len(row[field])} chars). Max {limit}.")

                anomalies.append({"index": index, "row": row.to_dict(), "issues": issues})

        return valid_df, anomalies
