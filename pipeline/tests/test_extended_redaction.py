import pytest
from pipeline.security import redact_text

class TestExtendedRedaction:
    def test_redact_client_secret(self):
        text = "https://id.example.com?client_id=123&client_secret=super_secret_stuff"
        redacted = redact_text(text)
        assert "client_secret=***REDACTED***" in redacted
        assert "super_secret_stuff" not in redacted

    def test_redact_auth_token(self):
        text = "https://api.example.com?auth_token=abc-123-def"
        redacted = redact_text(text)
        assert "auth_token=***REDACTED***" in redacted
        assert "abc-123-def" not in redacted

    def test_redact_api_secret(self):
        text = "Error connecting with api_secret=xyz987"
        redacted = redact_text(text)
        assert "api_secret=***REDACTED***" in redacted
        assert "xyz987" not in redacted

    def test_redact_private_key(self):
        text = '{"private_key": "-----BEGIN RSA PRIVATE KEY-----..."}'
        redacted = redact_text(text)
        assert '"private_key": "***REDACTED***"' in redacted
        assert "BEGIN RSA PRIVATE KEY" not in redacted
