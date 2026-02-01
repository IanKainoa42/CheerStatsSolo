import pytest
import pandas as pd
from pipeline.security import sanitize_csv_injection
from pipeline.transformer import Transformer

class TestCSVInjectionExtended:
    def test_sanitize_csv_injection_bypass(self):
        # Current implementation fails these checks (bypassable)
        assert sanitize_csv_injection(" =1+1").startswith("'"), "Failed to sanitize leading space"
        assert sanitize_csv_injection("\t=1+1").startswith("'"), "Failed to sanitize leading tab"
        assert sanitize_csv_injection("\n=1+1").startswith("'"), "Failed to sanitize leading newline"

        # Standard check should still pass
        assert sanitize_csv_injection("=1+1").startswith("'")

        # Safe string should not be modified
        assert sanitize_csv_injection("SafeString") == "SafeString"

    def test_transformer_sanitizes_unanticipated_fields(self):
        transformer = Transformer()

        # Input with an unanticipated field 'source_id' containing malicious content
        raw_data = [{
            "user": "user_1",
            "skill_name": "Safe Skill",
            "category": "Tumbling",
            "difficulty_level": 1,
            "timestamp": "2023-01-01T12:00:00Z",
            "result": "HIT",
            "notes": "Safe notes",
            # Unanticipated field
            "source_id": "=cmd|'/C calc'!A0",
            "extra_field": " +1+1"
        }]

        df = transformer.normalize(raw_data)

        row = df.iloc[0]

        # This test expects the transformer to sanitize ALL object columns
        assert row['source_id'].startswith("'="), f"source_id not sanitized: {row['source_id']}"
        assert row['extra_field'].startswith("'"), f"extra_field not sanitized: {row['extra_field']}"
