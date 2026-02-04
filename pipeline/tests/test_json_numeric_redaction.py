import unittest
from pipeline.security import redact_text

class TestJsonNumericRedaction(unittest.TestCase):
    def test_json_numeric_redaction(self):
        # Case: Numeric secret
        text = '{"api_secret": 12345}'
        redacted = redact_text(text)
        self.assertIn('"api_secret": ***REDACTED***', redacted)

    def test_json_boolean_redaction(self):
        # Case: Boolean secret (unlikely but possible)
        text = '{"private_key": false}'
        redacted = redact_text(text)
        self.assertIn('"private_key": ***REDACTED***', redacted)

    def test_json_null_redaction(self):
        # Case: Null secret
        text = '{"token": null}'
        redacted = redact_text(text)
        self.assertIn('"token": ***REDACTED***', redacted)

    def test_json_float_redaction(self):
        # Case: Float secret
        text = '{"session_id": 123.45}'
        redacted = redact_text(text)
        self.assertIn('"session_id": ***REDACTED***', redacted)

    def test_mixed_json_redaction(self):
        # Case: Mixed string and numeric
        text = '{"api_key": "abc", "secret": 123, "public": "visible"}'
        redacted = redact_text(text)
        self.assertIn('"api_key": "***REDACTED***"', redacted)
        self.assertIn('"secret": ***REDACTED***', redacted)
        self.assertIn('"public": "visible"', redacted)

if __name__ == '__main__':
    unittest.main()
