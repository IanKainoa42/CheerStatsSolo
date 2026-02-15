import pytest
from pipeline.security import redact_text

class TestSentinelRedaction:
    def test_json_partial_key_match(self):
        # Case: Keys containing 'password', 'secret', etc. should be redacted
        data = {
            "user_password": "secret123",
            "db_secret": "hidden456",
            "access_token_v2": "token789",
            "my_private_key": "key000"
        }
        import json
        text = json.dumps(data)
        redacted = redact_text(text)

        assert "secret123" not in redacted, "user_password should be redacted"
        assert "hidden456" not in redacted, "db_secret should be redacted"
        assert "token789" not in redacted, "access_token_v2 should be redacted"
        assert "key000" not in redacted, "my_private_key should be redacted"

    def test_url_param_partial_match(self):
        # Case: URL parameters containing 'password', 'secret'
        text = "https://api.example.com/v1?user_password=secret123&app_secret=hidden456"
        redacted = redact_text(text)

        assert "secret123" not in redacted, "user_password param should be redacted"
        assert "hidden456" not in redacted, "app_secret param should be redacted"

    def test_standard_keys_still_work(self):
        # Case: Verify standard keys are still caught
        text = '{"password": "pw", "token": "tk"}'
        redacted = redact_text(text)
        assert "pw" not in redacted
        assert "tk" not in redacted
