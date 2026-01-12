from sqlalchemy import Column, Integer, String, DateTime, ForeignKey, Float, Enum, Index
from sqlalchemy.orm import declarative_base, relationship
from sqlalchemy.sql import func
import uuid

Base = declarative_base()

class Skill(Base):
    __tablename__ = 'cheer_skills'

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    name = Column(String, nullable=False)
    difficulty = Column(String)
    category = Column(String)
    level = Column(Integer)
    attempts = relationship("Attempt", back_populates="skill")

    def get_streak(self, session, user_id):
        """
        Calculates current and best streak for a user on this skill.
        Returns a tuple (current_streak, best_streak).
        """
        return calculate_user_streak(session, user_id, self.id)

class Attempt(Base):
    __tablename__ = 'cheer_attempts'

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    skill_id = Column(String, ForeignKey('cheer_skills.id'), nullable=False)
    user_id = Column(String, nullable=False) # Assumed field
    timestamp = Column(DateTime(timezone=True), nullable=False)
    outcome = Column(String, nullable=False) # e.g., "hit", "miss", or specific grade
    score = Column(Float) # Added for aggregation
    notes = Column(String)

    skill = relationship("Skill", back_populates="attempts")

    # OPTIMIZATION: Index timestamp for faster range queries (used in load_data and update_aggregates)
    __table_args__ = (
        Index('idx_attempt_timestamp', 'timestamp'),
    )

class DailyAggregate(Base):
    __tablename__ = 'daily_aggregates'

    date = Column(String, primary_key=True) # YYYY-MM-DD
    total_attempts = Column(Integer, default=0)
    pass_count = Column(Integer, default=0)
    fail_count = Column(Integer, default=0)
    average_score = Column(Float, default=0.0)

class IngestionAudit(Base):
    __tablename__ = 'ingestion_audit'

    id = Column(Integer, primary_key=True, autoincrement=True)
    run_id = Column(String, nullable=False)
    timestamp = Column(DateTime(timezone=True), server_default=func.now())
    status = Column(String, nullable=False) # "success", "failed", "partial"
    records_processed = Column(Integer, default=0)
    errors = Column(String) # JSON or text blob of errors

class ReviewQueue(Base):
    __tablename__ = 'review_queue'

    id = Column(Integer, primary_key=True, autoincrement=True)
    run_id = Column(String, nullable=True) # Optional link to run
    timestamp = Column(DateTime(timezone=True), server_default=func.now())
    row_data = Column(String, nullable=False) # JSON representation of the row
    reason = Column(String, nullable=False) # Description of why it failed
    status = Column(String, default='pending') # pending, resolved, ignored

def calculate_user_streak(session, user_id, skill_id):
    """
    Calculates current and best streak for a user on a skill.
    Returns a tuple (current_streak, best_streak).
    """
    attempts = session.query(Attempt).filter_by(
        user_id=user_id,
        skill_id=skill_id
    ).order_by(Attempt.timestamp.asc()).all()

    current_streak = 0
    best_streak = 0

    for attempt in attempts:
        if attempt.outcome == 'HIT':
            current_streak += 1
            if current_streak > best_streak:
                best_streak = current_streak
        else:
            current_streak = 0

    return current_streak, best_streak
