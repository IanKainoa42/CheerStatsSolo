import pytest
import pandas as pd
from pipeline.transformer import Transformer

class TestCSVInjectionExtended:
    def test_csv_injection_unanticipated_fields(self):
        """
        Verifies that fields not explicitly listed in the hardcoded text_cols list
        are also sanitized to prevent CSV injection.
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

        row0 = df.iloc[0]

        # Currently, the code only sanitizes ['user_id', 'name', 'outcome', 'notes']
        # So we expect these to FAIL until we fix the code.
        # But to demonstrate the vulnerability, I will assert they are NOT sanitized first?
        # No, usually I write the test asserting the DESIRED behavior (that they ARE sanitized),
        # and confirm it FAILS.

        # Assertions for DESIRED behavior (Secure)
        assert row0['source_id'].startswith("'="), f"source_id not sanitized: {row0['source_id']}"
        assert row0['extra_field'].startswith("'+"), f"extra_field not sanitized: {row0['extra_field']}"
