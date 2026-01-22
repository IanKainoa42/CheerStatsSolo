import pytest
from pipeline.security import redact_text, sanitize_pii, sanitize_for_logging

class TestSecurityUtils:
    def test_redact_text_secrets(self):
        text = "https://api.example.com?api_key=secret123&foo=bar"
        redacted = redact_text(text)
        assert "api_key=***REDACTED***" in redacted
        assert "secret123" not in redacted
        assert "foo=bar" in redacted # Should preserve other params

        text2 = "Error: Invalid token=abc-def-123 in request"
        redacted2 = redact_text(text2)
        assert "token=***REDACTED***" in redacted2
        assert "abc-def-123" not in redacted2

        text3 = "Connection failed with password=supersecret"
        redacted3 = redact_text(text3)
        assert "password=***REDACTED***" in redacted3
        assert "supersecret" not in redacted3

    def test_redact_auth_header(self):
        text = "Authorization: Bearer my-secret-token"
        redacted = redact_text(text)
        assert "Authorization: Bearer ***REDACTED***" in redacted
        assert "my-secret-token" not in redacted

        text2 = "Authorization: Basic dXNlcjpwYXNz"
        redacted2 = redact_text(text2)
        assert "Authorization: Basic ***REDACTED***" in redacted2

    def test_redact_auth_header_generic(self):
        text = "Authorization: Digest username=Mufasa, realm=testrealm@host.com"
        redacted = redact_text(text)
        assert "Authorization: Digest ***REDACTED***" in redacted
        assert "username=Mufasa" not in redacted

    def test_redact_key_start_of_string(self):
        text = "key=super_secret_value"
        redacted = redact_text(text)
        assert "key=***REDACTED***" in redacted
        assert "super_secret_value" not in redacted

    def test_redact_json_secrets(self):
        # JSON style (double quotes)
        text = '{"password": "MySecretPassword", "user": "admin"}'
        redacted = redact_text(text)
        assert '"password": "***REDACTED***"' in redacted
        assert "MySecretPassword" not in redacted
        assert '"user": "admin"' in redacted

        # Python dict style (single quotes)
        text2 = "{'token': 'abc-123', 'id': 5}"
        redacted2 = redact_text(text2)
        assert "'token': '***REDACTED***'" in redacted2
        assert "abc-123" not in redacted2

        # Mixed/Nested
        text3 = '{"auth": {"api_key": "xyz-999"}}'
        redacted3 = redact_text(text3)
        assert '"api_key": "***REDACTED***"' in redacted3
        assert "xyz-999" not in redacted3

    def test_sanitize_pii(self):
        row = {"user_id": "u123", "notes": "my secret note", "score": 10}
        clean = sanitize_pii(row)
        assert clean["user_id"] == "***REDACTED***"
        assert clean["notes"] == "***REDACTED***"
        assert clean["score"] == 10

    def test_sanitize_for_logging(self):
        anomalies = [
            {"row": {"user_id": "u1", "notes": "n1"}, "issues": ["fail"]},
            {"row": {"user_id": "u2", "notes": "n2"}, "issues": ["fail"]}
        ]
        clean_anomalies = sanitize_for_logging(anomalies)

        assert clean_anomalies[0]["row"]["user_id"] == "***REDACTED***"
        assert clean_anomalies[1]["row"]["notes"] == "***REDACTED***"
