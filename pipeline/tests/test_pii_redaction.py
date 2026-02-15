import json
from pipeline.security import redact_text

def test_redact_user_in_json():
    data = {
        "user": "jules_secret_identity",
        "user_id": "12345-secret",
        "password": "supersecretpassword",
        "safe_field": "public_data"
    }
    text = json.dumps(data)
    redacted = redact_text(text)

    # Check redactions
    assert "***REDACTED***" in redacted
    assert "jules_secret_identity" not in redacted
    assert "12345-secret" not in redacted
    assert "supersecretpassword" not in redacted
    assert "public_data" in redacted

def test_redact_user_in_url_params():
    text = "https://api.example.com/data?user=jules&user_id=12345&other=safe"
    redacted = redact_text(text)

    assert "user=***REDACTED***" in redacted
    assert "user_id=***REDACTED***" in redacted
    assert "other=safe" in redacted
    assert "jules" not in redacted
    assert "12345" not in redacted

def test_redact_user_key_value_pairs():
    # Logs often contain key=value format
    text = "Processing request: user=admin user_id=999 action=login"
    redacted = redact_text(text)

    assert "user=***REDACTED***" in redacted
    assert "user_id=***REDACTED***" in redacted
    assert "action=login" in redacted
    assert "admin" not in redacted
    assert "999" not in redacted

def test_no_false_positive_for_words_ending_in_user():
    # Should NOT redact 'superuser' or 'browser_user' unless it's a key
    text = "superuser=admin browser_user=chrome"
    # Current regex: (?:[?&;\s]|^)...
    # 'superuser' starts at beginning -> matched? No, 'superuser' is not in the list.
    # 'browser_user' preceded by space.

    # Wait, if the key is NOT in the list, it shouldn't be redacted.
    # But 'user' IS in the list now.
    # Does 'superuser' match 'user'?
    # Regex: (?:...|^)(?:user|...)\s*=
    # If text is "superuser=admin"
    # It does NOT match because 'superuser' does not start with delimiter+user.

    redacted = redact_text(text)
    assert "superuser=admin" in redacted
    assert "browser_user=chrome" in redacted

def test_user_at_start_of_string():
    text = "user=start"
    redacted = redact_text(text)
    assert "user=***REDACTED***" in redacted

def test_user_with_different_delimiters():
    text = "user=1;user_id=2&user=3"
    redacted = redact_text(text)
    assert "user=***REDACTED***" in redacted
    assert "user_id=***REDACTED***" in redacted
