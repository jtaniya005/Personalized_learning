from datetime import datetime
from sqlalchemy import Column, Integer, String, Float, Boolean, DateTime, JSON, Text, ForeignKey
from app.db.database import Base


class StudySession(Base):
    __tablename__ = "study_sessions"

    id = Column(String, primary_key=True, index=True)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    subject = Column(String, nullable=False, default="General")
    topic = Column(String, nullable=True)
    duration_minutes = Column(Integer, nullable=False, default=25)
    session_type = Column(String, nullable=False, default="pomodoro")  # pomodoro | study | game | viva
    xp_earned = Column(Integer, nullable=False, default=25)
    completed_at = Column(DateTime, default=datetime.utcnow, index=True)


class QuizAttempt(Base):
    __tablename__ = "quiz_attempts"

    id = Column(String, primary_key=True, index=True)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    subject = Column(String, nullable=False)
    chapter = Column(String, nullable=False)
    student_class = Column(Integer, nullable=False, default=10)
    total_questions = Column(Integer, nullable=False, default=5)
    correct_answers = Column(Integer, nullable=False, default=0)
    score_percent = Column(Float, nullable=False, default=0.0)
    xp_earned = Column(Integer, nullable=False, default=0)
    details = Column(JSON, nullable=False, default=list)
    completed_at = Column(DateTime, default=datetime.utcnow, index=True)


class ChapterProgress(Base):
    __tablename__ = "chapter_progress"

    id = Column(String, primary_key=True, index=True)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    subject = Column(String, nullable=False, index=True)
    chapter_id = Column(String, nullable=False, index=True)
    chapter_title = Column(String, nullable=False)
    progress_percent = Column(Float, nullable=False, default=0.0)  # 0..100
    status = Column(String, nullable=False, default="in_progress")  # not_started | in_progress | done
    is_weak = Column(Boolean, nullable=False, default=False)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)


class FlashcardDeck(Base):
    __tablename__ = "flashcard_decks"

    id = Column(String, primary_key=True, index=True)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    student_class = Column(Integer, nullable=False, default=10)
    subject = Column(String, nullable=False)
    chapter = Column(String, nullable=False)
    card_type = Column(String, nullable=False, default="Mixed")  # Formulas | Definitions | Reactions | Mixed
    cards = Column(JSON, nullable=False, default=list)           # [{front, back, memory_tip, difficulty}]
    mastered_count = Column(Integer, nullable=False, default=0)
    revise_count = Column(Integer, nullable=False, default=0)
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)


class SavedCheatSheet(Base):
    __tablename__ = "saved_cheat_sheets"

    id = Column(String, primary_key=True, index=True)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    student_class = Column(Integer, nullable=False, default=10)
    subject = Column(String, nullable=False)
    chapter = Column(String, nullable=False)
    title = Column(String, nullable=False)
    content = Column(JSON, nullable=False, default=dict)  # {title, key_formulas, definitions, high_yield_points, common_mistakes, quick_mnemonics}
    created_at = Column(DateTime, default=datetime.utcnow)


class VivaAttempt(Base):
    __tablename__ = "viva_attempts"

    id = Column(String, primary_key=True, index=True)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    subject = Column(String, nullable=False)
    topic = Column(String, nullable=False)
    score = Column(Float, nullable=False, default=0.0)  # 0..10
    strengths = Column(JSON, nullable=False, default=list)
    gaps = Column(JSON, nullable=False, default=list)
    revision_tip = Column(Text, nullable=True)
    transcript = Column(Text, nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)
