import logging
import pytest
from unittest.mock import MagicMock, patch
from pipeline.main import run_pipeline
from pipeline.reporter import Reporter
from pipeline.security import redact_text

@patch('pipeline.main.Loader')
@patch('pipeline.main.Ingestor')
@patch('pipeline.main.Transformer')
@patch('pipeline.main.SessionLocal')
def test_main_pipeline_anomaly_logging_redaction(mock_session_cls, mock_transformer_cls, mock_ingestor_cls, mock_loader_cls, caplog):
    """
    Verify that exceptions during anomaly insertion are redacted.
    """
    # Setup
    mock_session = mock_session_cls.return_value
    # Use 'password' which is definitely covered by redact_text
    mock_session.add.side_effect = Exception("Database error: Insert failed for password=12345")

    mock_transformer = mock_transformer_cls.return_value
    mock_transformer.validate.return_value = (MagicMock(), [{'row': {'user_id': '123'}, 'issues': ['bad']}])

    mock_ingestor = mock_ingestor_cls.return_value
    mock_ingestor.fetch_data.return_value = ([{'some': 'data'}], [])

    # Run
    with caplog.at_level(logging.ERROR):
        run_pipeline()

    # Assert
    # We expect the error to be logged.
    # Currently it is NOT redacted, so this test serves to demonstrate the issue if we assert on the redacted string.
    # But since we want to reproduce the FAILURE (or lack of security), we should see the secret in the logs.

    found_secret = False
    for record in caplog.records:
        if "password=12345" in record.message:
            found_secret = True
            break

    # After fix, secret should NOT be present
    assert not found_secret, "Secret 'password' was found in logs but should be redacted!"
    # Ensure the error is still logged but redacted
    found_error_log = any("Failed to insert anomalies into review queue" in record.message for record in caplog.records)
    assert found_error_log, "The error message itself should still be logged (redacted)"

@patch('pipeline.reporter.select')
def test_reporter_logging_redaction(mock_select, caplog):
    """
    Verify that exceptions during reporting are redacted.
    """
    reporter = Reporter(MagicMock())

    # Mock session to raise exception
    mock_session = reporter.Session.return_value
    mock_session.execute.side_effect = Exception("Connection failed to postgres://user:password@host:5432/db")

    with caplog.at_level(logging.ERROR):
        reporter.generate_report("run_123")

    found_secret = False
    for record in caplog.records:
        # The password part 'password' should be redacted
        # Note: The mock exception string is "postgres://user:password@host..."
        # redact_text should replace it with "***REDACTED***"
        if "password" in record.message and "postgres" in record.message:
             # We check for the raw password in the connection string
             found_secret = True
             break

    assert not found_secret, "Connection string secret was found in logs but should be redacted!"

    # Ensure we see the redacted version
    found_redacted = any("***REDACTED***" in record.message for record in caplog.records)
    assert found_redacted, "The log should contain the redacted marker"
