import pytest
import pandas as pd
from datetime import datetime, timezone
from pipeline.transformer import Transformer

class TestTransformer:
    def setup_method(self):
        self.transformer = Transformer()

    def test_normalize_empty(self):
        df = self.transformer.normalize([])
        assert df.empty

    def test_normalize_basic(self):
        raw_data = [{
            "user": "u1",
            "skill_name": "Tuck",
            "category": "Tumbling",
            "difficulty_level": 3,
            "timestamp": "2023-10-27T10:00:00Z",
            "result": "HIT",
            "notes": "Good"
        }]
        df = self.transformer.normalize(raw_data)

        assert df.iloc[0]['user_id'] == "u1"
        assert df.iloc[0]['name'] == "Tuck"
        assert df.iloc[0]['level'] == 3
        assert df.iloc[0]['outcome'] == "HIT"
        assert df.iloc[0]['score'] == 10.0
        assert df.iloc[0]['difficulty'] == "Advanced"

    def test_deduplicate(self):
        raw_data = [
            {
                "user": "u1", "skill_name": "Tuck", "category": "Tumbling", "difficulty_level": 3,
                "timestamp": "2023-10-27T10:00:00Z", "result": "HIT"
            },
            {
                "user": "u1", "skill_name": "Tuck", "category": "Tumbling", "difficulty_level": 3,
                "timestamp": "2023-10-27T10:00:00Z", "result": "HIT"
            }
        ]
        df = self.transformer.normalize(raw_data)
        assert len(df) == 2

        df = self.transformer.deduplicate(df)
        assert len(df) == 1

    def test_validate(self):
        # Create a future date
        future_date = (datetime.now(timezone.utc) + pd.Timedelta(days=365)).isoformat()

        raw_data = [
            {
                "user": "u1", "skill_name": "Tuck", "difficulty_level": 3, "timestamp": "2023-10-27T10:00:00Z", "result": "HIT", "category": "Tumbling"
            },
            {
                "user": "u2", "skill_name": "Tuck", "difficulty_level": 11, "timestamp": "2023-10-27T10:00:00Z", "result": "HIT", "category": "Tumbling" # Invalid Level
            },
            {
                "user": "u3", "skill_name": "Tuck", "difficulty_level": 3, "timestamp": future_date, "result": "HIT", "category": "Tumbling" # Future date
            }
        ]

        df = self.transformer.normalize(raw_data)
        valid_df, anomalies = self.transformer.validate(df)

        assert len(valid_df) == 1
        assert len(anomalies) == 2
        assert valid_df.iloc[0]['user_id'] == 'u1'

    def test_validate_notes_length_security(self):
        """
        SECURITY TEST: Verify that excessively long notes are rejected.
        """
        long_note = "A" * 501
        raw_data = [{
            "user": "u1", "skill_name": "Tuck", "category": "Tumbling", "difficulty_level": 3,
            "timestamp": "2023-10-27T10:00:00Z", "result": "HIT",
            "notes": long_note
        }]

        df = self.transformer.normalize(raw_data)
        valid_df, anomalies = self.transformer.validate(df)

        assert len(anomalies) == 1
        assert len(valid_df) == 0
        assert "Notes too long" in anomalies[0]['issues'][0]

    def test_validate_notes_length_ok(self):
        """
        Verify that notes within the limit are accepted.
        """
        ok_note = "A" * 500
        raw_data = [{
            "user": "u1", "skill_name": "Tuck", "category": "Tumbling", "difficulty_level": 3,
            "timestamp": "2023-10-27T10:00:00Z", "result": "HIT",
            "notes": ok_note
        }]

        df = self.transformer.normalize(raw_data)
        valid_df, anomalies = self.transformer.validate(df)

        assert len(anomalies) == 0
        assert len(valid_df) == 1

    def test_validate_user_id_length(self):
        """
        SECURITY TEST: Verify that excessively long user_id is rejected.
        """
        long_user_id = "u" * 101
        raw_data = [{
            "user": long_user_id,
            "skill_name": "Tuck",
            "category": "Tumbling",
            "difficulty_level": 3,
            "timestamp": "2023-10-27T10:00:00Z",
            "result": "HIT"
        }]

        df = self.transformer.normalize(raw_data)
        valid_df, anomalies = self.transformer.validate(df)

        assert len(valid_df) == 0
        assert len(anomalies) == 1
        assert "User ID too long" in anomalies[0]['issues'][0]

    def test_validate_skill_name_length(self):
        """
        SECURITY TEST: Verify that excessively long skill name is rejected.
        """
        long_skill_name = "s" * 101
        raw_data = [{
            "user": "u1",
            "skill_name": long_skill_name,
            "category": "Tumbling",
            "difficulty_level": 3,
            "timestamp": "2023-10-27T10:00:00Z",
            "result": "HIT"
        }]

        df = self.transformer.normalize(raw_data)
        valid_df, anomalies = self.transformer.validate(df)

        assert len(valid_df) == 0
        assert len(anomalies) == 1
        assert "Skill name too long" in anomalies[0]['issues'][0]

    def test_validate_outcome_length(self):
        """
        SECURITY TEST: Verify that excessively long outcome is rejected.
        """
        long_outcome = "O" * 21
        raw_data = [{
            "user": "u1",
            "skill_name": "Tuck",
            "category": "Tumbling",
            "difficulty_level": 3,
            "timestamp": "2023-10-27T10:00:00Z",
            "result": long_outcome
        }]

        df = self.transformer.normalize(raw_data)

        valid_df, anomalies = self.transformer.validate(df)

        assert len(valid_df) == 0
        assert len(anomalies) == 1
        assert "Outcome too long" in anomalies[0]['issues'][0]
