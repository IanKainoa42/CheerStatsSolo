import pytest
import pandas as pd
from pipeline.transformer import Transformer

class TestCSVInjectionExtended:
    def test_csv_injection_unanticipated_fields(self):
        """
        Verifies that fields not explicitly listed in the ALLOWED_COLUMNS list
        are dropped to prevent leakage and CSV injection.
        """
        transformer = Transformer()

        # Malicious data samples with an unanticipated field 'source_id' and 'extra_field'
        raw_data = [
            {
                "user": "user_1",
                "skill_name": "Back Handspring",
                "category": "Tumbling",
                "difficulty_level": 5,
                "timestamp": "2023-01-01T12:00:00Z",
                "result": "HIT",
                "notes": "Safe notes",
                "source_id": "=cmd|' /C calc'!A0", # Malicious source_id
                "extra_field": "+1+2" # Malicious extra field
            }
        ]

        df = transformer.normalize(raw_data)

        # Assertions for DESIRED behavior (Secure)
        # Unanticipated fields must be dropped
        assert 'source_id' not in df.columns, "source_id should have been dropped"
        assert 'extra_field' not in df.columns, "extra_field should have been dropped"

        # Verify valid fields are still present
        assert 'user_id' in df.columns
        assert 'name' in df.columns
