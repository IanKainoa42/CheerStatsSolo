import pytest
from pipeline.loader import Loader
from pipeline.models import IngestionAudit, Base
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

def test_audit_log_csv_injection():
    """
    Verifies that potential CSV injection payloads in error messages
    are sanitized when logged to the audit table.
    """
    # Setup in-memory DB
    engine = create_engine('sqlite:///:memory:')
    Base.metadata.create_all(engine)
    Session = sessionmaker(bind=engine)

    loader = Loader(Session)

    # Simulate a malicious error message that could trigger CSV injection
    malicious_error = "=cmd|'/C calc'!A0"

    loader.log_audit("test_run_1", "failed", 0, malicious_error)

    session = Session()
    audit = session.query(IngestionAudit).first()

    # If vulnerable, the error message starts with '='
    # We expect it to be sanitized with a leading single quote
    assert audit.errors.startswith("'"), f"Error message should be sanitized (start with single quote). Got: {audit.errors}"
    assert audit.errors == f"'{malicious_error}", "Error message should be prefixed with single quote"

    session.close()

def test_audit_log_csv_injection_list():
    """
    Verifies that even if errors is a stringified list, if it starts with a dangerous char
    (unlikely for list str but possible if custom formatted), it gets sanitized.
    Also checks if the list content itself contains malicious strings, they are part of the string.
    Note: sanitize_csv_injection only looks at the START of the string.
    If str(['=cmd']) -> "['=cmd']", it does NOT start with =. Safe.
    But if str(errors) -> "=cmd", it is unsafe.
    """
    # Setup in-memory DB
    engine = create_engine('sqlite:///:memory:')
    Base.metadata.create_all(engine)
    Session = sessionmaker(bind=engine)

    loader = Loader(Session)

    # Case where the error string itself starts with a dangerous char
    # e.g. from an exception message
    dangerous_msg = "+SUM(1+1)"
    loader.log_audit("test_run_2", "failed", 0, dangerous_msg)

    session = Session()
    audit = session.query(IngestionAudit).filter_by(run_id="test_run_2").first()

    assert audit.errors.startswith("'"), "Error message should be sanitized"
    session.close()
