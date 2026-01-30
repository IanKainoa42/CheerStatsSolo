import pytest
from pipeline.security import redact_text

class TestHeaderRedaction:
    def test_x_api_key(self):
        # Case: X-Api-Key
        text = "X-Api-Key: super-secret-key-123"
        redacted = redact_text(text)
        assert "super-secret-key-123" not in redacted
        assert "X-Api-Key: ***REDACTED***" in redacted

    def test_x_auth_token(self):
        # Case: X-Auth-Token
        text = "X-Auth-Token: abc-def-123"
        redacted = redact_text(text)
        assert "abc-def-123" not in redacted
        assert "X-Auth-Token: ***REDACTED***" in redacted

    def test_cookie_session_id(self):
        # Case: Cookie with session_id
        text = "Cookie: session_id=abcdef123456"
        redacted = redact_text(text)
        assert "abcdef123456" not in redacted
        assert "session_id=***REDACTED***" in redacted

    def test_cookie_multiple(self):
        # Case: Multiple cookies
        text = "Cookie: theme=dark; session_id=secret123; sid=auth456"
        redacted = redact_text(text)
        assert "theme=dark" in redacted # Should remain
        assert "secret123" not in redacted
        assert "auth456" not in redacted
        assert "session_id=***REDACTED***" in redacted
        assert "sid=***REDACTED***" in redacted

    def test_set_cookie(self):
        # Case: Set-Cookie
        text = "Set-Cookie: token=secret123; Path=/; HttpOnly"
        redacted = redact_text(text)
        assert "secret123" not in redacted
        assert "token=***REDACTED***" in redacted

    def test_authorization_bearer(self):
        # Case: Authorization with scheme
        text = "Authorization: Bearer my-secret-token"
        redacted = redact_text(text)
        assert "my-secret-token" not in redacted
        assert "Authorization: Bearer ***REDACTED***" in redacted

    def test_authorization_basic(self):
        # Case: Authorization with Basic scheme
        text = "Authorization: Basic dXNlcjpwYXNzd29yZA=="
        redacted = redact_text(text)
        assert "dXNlcjpwYXNzd29yZA==" not in redacted
        assert "Authorization: Basic ***REDACTED***" in redacted

    def test_authorization_no_scheme(self):
        # Case: Authorization without scheme (non-standard but possible)
        text = "Authorization: my-token-123"
        redacted = redact_text(text)
        assert "my-token-123" not in redacted
        assert "Authorization: ***REDACTED***" in redacted

    def test_multiline_logs(self):
        text = """
        GET /api/v1/resource HTTP/1.1
        Host: example.com
        X-Api-Key: secret-key
        Authorization: Bearer token123
        Cookie: session_id=sess123
        """
        redacted = redact_text(text)
        assert "secret-key" not in redacted
        assert "token123" not in redacted
        assert "sess123" not in redacted
        assert "X-Api-Key: ***REDACTED***" in redacted
        assert "Authorization: Bearer ***REDACTED***" in redacted
        assert "session_id=***REDACTED***" in redacted
