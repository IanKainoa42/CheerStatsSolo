import pytest
import pandas as pd
from pipeline.transformer import Transformer

class TestCSVInjection:
    def test_csv_injection_sanitization(self):
        transformer = Transformer()

        # Malicious data samples
        raw_data = [
            {
                "user": "user_1",
                "skill_name": "=cmd|' /C calc'!A0", # Malicious skill name
                "category": "Tumbling",
                "difficulty_level": 5,
                "timestamp": "2023-01-01T12:00:00Z",
                "result": "+1+2", # Malicious outcome
                "notes": "@SUM(1+1)" # Malicious notes
            },
            {
                "user": "-malicious_user", # Malicious user_id
                "skill_name": "Safe Skill",
                "category": "Tumbling",
                "difficulty_level": 1,
                "timestamp": "2023-01-01T12:01:00Z",
                "result": "HIT",
                "notes": "Safe notes"
            }
        ]

        df = transformer.normalize(raw_data)

        # Check first row
        row0 = df.iloc[0]
        # We expect the values to be prefixed with ' to prevent execution in Excel
        assert row0['name'].startswith("'="), f"Skill name not sanitized: {row0['name']}"
        assert row0['outcome'].startswith("'+"), f"Outcome not sanitized: {row0['outcome']}"
        assert row0['notes'].startswith("'@"), f"Notes not sanitized: {row0['notes']}"

        # Check second row
        row1 = df.iloc[1]
        assert row1['user_id'].startswith("'-"), f"User ID not sanitized: {row1['user_id']}"
