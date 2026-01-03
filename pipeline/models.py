from sqlalchemy import Column, Integer, String, DateTime, ForeignKey, Float, Enum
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
    # The Swift model has currentStreak and bestStreak, but these seem like calculated fields.
    # I'll include them for now as they are in the target schema.
    current_streak = Column(Integer, default=0)
    best_streak = Column(Integer, default=0)

    attempts = relationship("Attempt", back_populates="skill")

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
