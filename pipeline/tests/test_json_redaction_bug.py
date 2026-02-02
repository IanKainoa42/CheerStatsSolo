import pytest
import json
from pipeline.security import redact_text

class TestJSONRedactionBug:
    def test_json_escaped_quote_redaction(self):
        """
        Verifies that JSON strings containing escaped quotes are correctly redacted.
        """
        # Case 1: Double quotes with escaped double quote inside
        # JSON: {"api_key": "secret\"hack"}
        text_dq = '{"api_key": "secret\\"hack"}'

        redacted_dq = redact_text(text_dq)

        assert "hack" not in redacted_dq, f"Leaked suffix in double-quoted JSON: {redacted_dq}"
        assert '***REDACTED***' in redacted_dq

        try:
            parsed = json.loads(redacted_dq)
            assert parsed['api_key'] == '***REDACTED***'
        except json.JSONDecodeError:
            pytest.fail(f"Redaction broke JSON structure: {redacted_dq}")

    def test_json_single_quote_redaction(self):
        """
        Verifies that single-quoted strings containing escaped single quotes are correctly redacted.
        """
        # Case 2: Single quotes with escaped single quote inside
        # String: {'api_key': 'secret\'hack'}
        # Python string literal: "{'api_key': 'secret\\'hack'}"
        text_sq = "{'api_key': 'secret\\'hack'}"

        redacted_sq = redact_text(text_sq)

        assert "hack" not in redacted_sq, f"Leaked suffix in single-quoted JSON: {redacted_sq}"
        assert "***REDACTED***" in redacted_sq

        expected_content = "'api_key': '***REDACTED***'"
        assert expected_content in redacted_sq

    def test_json_mixed_content(self):
        """
        Ensures multiple keys with different quoting are handled.
        """
        # {"token": "val\"ue1", "secret": 'val\'ue2'}
        # We need to escape backslashes and quotes properly for the Python string literal
        text = '''{"token": "val\\"ue1", "secret": 'val\\'ue2'}'''

        redacted = redact_text(text)

        assert "ue1" not in redacted
        assert "ue2" not in redacted
        assert '"token": "***REDACTED***"' in redacted
        assert '"secret": \'***REDACTED***\'' in redacted
