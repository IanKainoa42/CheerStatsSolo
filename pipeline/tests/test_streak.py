import pytest
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from pipeline.models import Base, Skill, Attempt
from pipeline.loader import Loader
import pandas as pd
from datetime import datetime

TEST_DB_URL = "sqlite:///:memory:"

@pytest.fixture
def session_factory():
    engine = create_engine(TEST_DB_URL)
    Base.metadata.create_all(engine)
    SessionLocal = sessionmaker(bind=engine)
    yield SessionLocal
    Base.metadata.drop_all(engine)

def test_skill_get_streak_multi_user(session_factory):
    """
    Verifies that Skill.get_streak correctly calculates streaks per user.
    """
    loader = Loader(session_factory)

    # 1. User 1 HIT
    data_1 = [{
        "user_id": "user_1",
        "name": "Tuck",
        "category": "Tumbling",
        "difficulty": "Intermediate",
        "level": 3,
        "timestamp": datetime(2023, 1, 1, 10, 0, 0),
        "outcome": "HIT",
        "score": 10.0,
        "notes": ""
    }]
    loader.load_data(pd.DataFrame(data_1))

    # 2. User 2 MISS
    data_2 = [{
        "user_id": "user_2",
        "name": "Tuck",
        "category": "Tumbling",
        "difficulty": "Intermediate",
        "level": 3,
        "timestamp": datetime(2023, 1, 1, 11, 0, 0),
        "outcome": "MISS",
        "score": 0.0,
        "notes": ""
    }]
    loader.load_data(pd.DataFrame(data_2))

    # 3. User 1 HIT again
    data_3 = [{
        "user_id": "user_1",
        "name": "Tuck",
        "category": "Tumbling",
        "difficulty": "Intermediate",
        "level": 3,
        "timestamp": datetime(2023, 1, 1, 12, 0, 0),
        "outcome": "HIT",
        "score": 10.0,
        "notes": ""
    }]
    loader.load_data(pd.DataFrame(data_3))

    session = session_factory()
    skill = session.query(Skill).filter_by(name="Tuck").first()
    assert skill is not None

    # Check User 1: HIT, HIT -> Streak 2
    current_1, best_1 = skill.get_streak(session, "user_1")
    assert current_1 == 2
    assert best_1 == 2

    # Check User 2: MISS -> Streak 0
    current_2, best_2 = skill.get_streak(session, "user_2")
    assert current_2 == 0
    assert best_2 == 0

    session.close()

def test_streak_reset_logic(session_factory):
    """
    Verifies that a miss resets the current streak but keeps best streak.
    """
    loader = Loader(session_factory)

    # Sequence: HIT, HIT, MISS, HIT
    data = [
        {"timestamp": datetime(2023, 1, 1, 10, 0), "outcome": "HIT"},
        {"timestamp": datetime(2023, 1, 1, 11, 0), "outcome": "HIT"},
        {"timestamp": datetime(2023, 1, 1, 12, 0), "outcome": "MISS"},
        {"timestamp": datetime(2023, 1, 1, 13, 0), "outcome": "HIT"},
    ]

    records = []
    for d in data:
        records.append({
            "user_id": "u1",
            "name": "Jump",
            "category": "Jumps",
            "difficulty": "Easy",
            "level": 1,
            "timestamp": d["timestamp"],
            "outcome": d["outcome"],
            "score": 5.0,
            "notes": ""
        })

    loader.load_data(pd.DataFrame(records))

    session = session_factory()
    skill = session.query(Skill).filter_by(name="Jump").first()

    current, best = skill.get_streak(session, "u1")

    # Expect:
    # HIT (1)
    # HIT (2) -> Best 2
    # MISS (0) -> Best 2
    # HIT (1) -> Current 1, Best 2

    assert current == 1
    assert best == 2

    session.close()
