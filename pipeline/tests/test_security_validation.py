import pytest
import pandas as pd
from pipeline.transformer import Transformer

class TestSecurityValidation:
    def setup_method(self):
        self.transformer = Transformer()

    def test_missing_input_length_validation_repro(self):
        """
        SECURITY VERIFICATION: These fields should now be rejected if too long.
        """
        # Create inputs with excessive lengths
        long_name = "A" * 1000
        # Category is sanitized by normalize() to "Other" if unknown, so we don't test it for length here
        # as it is already protected by the whitelist logic.
        long_category = "B" * 1000
        long_user = "C" * 1000
        long_outcome = "D" * 1000

        raw_data = [{
            "user": long_user,
            "skill_name": long_name,
            "category": long_category,
            "difficulty_level": 3,
            "timestamp": "2023-10-27T10:00:00Z",
            "result": long_outcome,
            "notes": "Short note"
        }]

        df = self.transformer.normalize(raw_data)
        valid_df, anomalies = self.transformer.validate(df)

        # FIXED STATE: Expect anomalies
        assert len(anomalies) == 1
        assert len(valid_df) == 0

        issues = anomalies[0]['issues']
        assert any("User ID too long" in i for i in issues)
        assert any("Skill name too long" in i for i in issues)
        assert any("Outcome too long" in i for i in issues)

        # Verify category was sanitized effectively (defense in depth)
        # It should NOT trigger the length check because it became "Other"
        assert not any("Category too long" in i for i in issues)
