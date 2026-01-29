import logging
import pytest
from unittest.mock import patch, MagicMock
from datetime import datetime
from pipeline.ingestor import Ingestor

@patch('pipeline.ingestor.time.sleep')
def test_ingestor_retry_logging_redaction(mock_sleep, caplog):
    """
    Verify that source URLs are redacted in retry logs and exceptions.
    """
    ingestor = Ingestor()

    # Mock _mock_api_call to always raise an exception
    with patch.object(ingestor, '_mock_api_call', side_effect=Exception("Network fail")):
        sensitive_source = "https://api.example.com?api_key=SECRET_KEY_123"

        # We expect this to raise an exception after retries
        with pytest.raises(Exception) as excinfo:
            ingestor._fetch_from_source_with_retry(sensitive_source, datetime.now(), max_retries=2)

        # Check exception message for redaction
        assert "SECRET_KEY_123" not in str(excinfo.value), "Secret found in exception message!"
        assert "***REDACTED***" in str(excinfo.value), "Redacted marker not found in exception message!"

    # Check logs for the sensitive key
    found_secret = False
    for record in caplog.records:
        if "SECRET_KEY_123" in record.message:
            found_secret = True
            break

    assert not found_secret, "Secret 'SECRET_KEY_123' was found in retry logs but should be redacted!"

    # Check logs for the redacted version
    found_redacted = False
    for record in caplog.records:
        if "***REDACTED***" in record.message and "https://api.example.com" in record.message:
            found_redacted = True
            break

    assert found_redacted, "The log should contain the redacted marker for the source URL"
