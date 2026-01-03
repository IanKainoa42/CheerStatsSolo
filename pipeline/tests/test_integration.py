import pytest
import os
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from pipeline.models import Base, Skill, Attempt, DailyAggregate
from pipeline.loader import Loader
from pipeline.ingestor import Ingestor
from pipeline.transformer import Transformer
from datetime import datetime, timezone

# Use in-memory SQLite for testing
TEST_DB_URL = "sqlite:///:memory:"

@pytest.fixture
def session_factory():
    engine = create_engine(TEST_DB_URL)
    Base.metadata.create_all(engine)
    SessionLocal = sessionmaker(bind=engine)
    yield SessionLocal
    Base.metadata.drop_all(engine)

def test_pipeline_integration(session_factory):
    # 1. Ingest
    ingestor = Ingestor()
    # Mock data is generated randomly, but we can verify structure
    data, errors = ingestor.fetch_data(datetime.now(timezone.utc))
    assert len(data) > 0

    # 2. Transform
    transformer = Transformer()
    df = transformer.normalize(data)
    df = transformer.deduplicate(df)
    df, anomalies = transformer.validate(df)

    # 3. Load
    loader = Loader(session_factory)
    loader.load_data(df)

    # Verify data in DB
    session = session_factory()
    skills = session.query(Skill).all()
    attempts = session.query(Attempt).all()

    assert len(skills) > 0
    assert len(attempts) == len(df)

    # 4. Aggregates
    # Create a fake attempt for a specific date to test aggregation logic deterministically
    test_date = "2023-01-01"

    # Manually insert attempts for aggregation test if random data doesn't cover it well
    # Or just use the loader with crafted data

    crafted_data = [
        {"user": "u1", "skill_name": "TestSkill", "category": "Tumbling", "difficulty_level": 1, "timestamp": f"{test_date}T10:00:00Z", "result": "HIT", "notes": ""},
        {"user": "u1", "skill_name": "TestSkill", "category": "Tumbling", "difficulty_level": 1, "timestamp": f"{test_date}T11:00:00Z", "result": "MISS", "notes": ""}
    ]
    df_crafted = transformer.normalize(crafted_data)
    loader.load_data(df_crafted)

    loader.update_aggregates(test_date)

    # Verify aggregations by querying DB
    session = session_factory()
    agg = session.query(DailyAggregate).filter_by(date=test_date).first()

    assert agg is not None
    assert agg.total_attempts == 2
    assert agg.pass_count == 1
    assert agg.fail_count == 1
    assert agg.average_score == 5.0 # (10 + 0) / 2

    session.close()
