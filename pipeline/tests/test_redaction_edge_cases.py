import pytest
from pipeline.security import redact_text

class TestRedactionEdgeCases:
    def test_password_with_at_sign(self):
        # Case: Password contains '@' which normally breaks simple regex
        text = "postgres://user:p@ssword@host:5432/db"
        redacted = redact_text(text)

        # We expect the password to be fully redacted
        assert "p@ssword" not in redacted
        assert "ssword" not in redacted # Ensure the part after @ isn't leaked
        assert "***REDACTED***" in redacted
        assert "@host" in redacted # Host should remain (with its leading @)

    def test_multiple_uris(self):
        # Case: Multiple URIs separated by comma or text without space
        text = "postgres://u:p1@h1,postgres://u:p2@h2"
        redacted = redact_text(text)

        assert "p1" not in redacted
        assert "p2" not in redacted
        assert "***REDACTED***@h1" in redacted
        assert "***REDACTED***@h2" in redacted

    def test_standard_uris_still_work(self):
        # Regression check for standard URIs
        uris = [
            ("postgres://user:pass@host", "postgres://user:***REDACTED***@host"),
            ("mysql://root:secret@127.0.0.1", "mysql://root:***REDACTED***@127.0.0.1"),
            ("redis://:pass@host", "redis://:***REDACTED***@host")
        ]

        for original, expected in uris:
            assert expected in redact_text(original)

    def test_no_false_positives_on_text(self):
        # Ensure we don't accidentally redact normal text that looks vaguely like a URI
        text = "Contact us at support@example.com"
        assert redact_text(text) == text
