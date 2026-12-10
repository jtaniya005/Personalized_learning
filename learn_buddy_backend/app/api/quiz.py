import uuid
from datetime import datetime
from typing import List, Optional, Dict, Any
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.dependencies.auth_deps import get_current_user, get_current_user_optional
from app.models.user import User
from app.models.learning import QuizAttempt, ChapterProgress
from app.services.ai.gemini_service import gemini_mentor_service
from app.services.ai.chroma_service import chroma_journey_service

router = APIRouter(prefix="/quiz", tags=["AI Chapter Quizzes"])


class QuizGenerateRequest(BaseModel):
    subject: str
    chapter: str
    num_questions: int = 5
    difficulty: str = "medium"
    student_class: Optional[int] = None


class QuizAnswerItem(BaseModel):
    question: str
    selected_index: int
    correct_index: int


class QuizSubmitRequest(BaseModel):
    subject: str
    chapter: str
    answers: List[QuizAnswerItem]
    total_questions: Optional[int] = Field(default=None, ge=1)


@router.post("/generate")
async def generate_chapter_quiz(
    payload: QuizGenerateRequest,
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    """Generates Class 10/12 board-pattern MCQs for the selected subject & chapter."""
    count = max(3, min(15, payload.num_questions))
    cls = (current_user.student_class if current_user and current_user.student_class else None) or payload.student_class or 10
    questions = await gemini_mentor_service.generate_quiz(
        subject=payload.subject,
        chapter=payload.chapter,
        student_class=cls,
        num_questions=count,
        difficulty=payload.difficulty,
    )
    return {
        "subject": payload.subject,
        "chapter": payload.chapter,
        "student_class": cls,
        "questions": questions,
    }


@router.post("/submit")
def submit_chapter_quiz(
    payload: QuizSubmitRequest,
    current_user: Optional[User] = Depends(get_current_user_optional),
    db: Session = Depends(get_db),
):
    """Grades submitted quiz answers, awards XP, and flags weak chapters if score < 60%."""
    total = max(len(payload.answers), payload.total_questions or 0)
    correct = sum(1 for a in payload.answers if a.selected_index == a.correct_index)
    score_pct = round((correct / total) * 100, 1) if total > 0 else 0.0
    xp_earned = correct * 15 + (20 if score_pct >= 80 else 5)
    attempt_id = f"qz_{uuid.uuid4().hex[:12]}"
    total_xp = xp_earned

    if current_user:
        attempt = QuizAttempt(
            id=attempt_id,
            user_id=current_user.id,
            subject=payload.subject,
            chapter=payload.chapter,
            student_class=current_user.student_class or 10,
            total_questions=total,
            correct_answers=correct,
            score_percent=score_pct,
            xp_earned=xp_earned,
            details=[a.dict() for a in payload.answers],
            completed_at=datetime.utcnow(),
        )
        db.add(attempt)

        # Update or create ChapterProgress record
        chap_id = f"c{current_user.student_class or 10}_{payload.subject.lower().replace(' ', '_')}_{payload.chapter.lower().replace(' ', '_')[:20]}"
        cp = (
            db.query(ChapterProgress)
            .filter(
                ChapterProgress.user_id == current_user.id,
                ChapterProgress.chapter_title == payload.chapter,
            )
            .first()
        )
        if not cp:
            cp = ChapterProgress(
                id=f"cp_{uuid.uuid4().hex[:12]}",
                user_id=current_user.id,
                subject=payload.subject,
                chapter_id=chap_id,
                chapter_title=payload.chapter,
                progress_percent=score_pct,
                status="done" if score_pct >= 80 else "in_progress",
                is_weak=score_pct < 60,
            )
            db.add(cp)
        else:
            cp.progress_percent = max(cp.progress_percent, score_pct)
            cp.is_weak = score_pct < 60
            if score_pct >= 80:
                cp.status = "done"

        current_user.xp_points = (current_user.xp_points or 0) + xp_earned
        db.commit()
        db.refresh(current_user)
        total_xp = current_user.xp_points

        try:
            chroma_journey_service.log_interaction(
                user_id=current_user.id,
                query=f"Completed Chapter Quiz on {payload.subject} — {payload.chapter}",
                response=f"Quiz score: {correct}/{total} ({score_pct}%). {'Needs revision.' if score_pct < 60 else 'Solid grasp!'}",
                subject=payload.subject,
                category=current_user.performance_category or "average",
                intent="doubt",
                channel="quiz",
            )
        except Exception:
            pass

    return {
        "attempt_id": attempt_id,
        "correct_answers": correct,
        "total_questions": total,
        "score_percent": score_pct,
        "xp_earned": xp_earned,
        "total_xp": total_xp,
        "needs_revision": score_pct < 60,
    }


@router.get("/history")
def get_quiz_history(
    limit: int = 20,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rows = (
        db.query(QuizAttempt)
        .filter(QuizAttempt.user_id == current_user.id)
        .order_by(QuizAttempt.completed_at.desc())
        .limit(limit)
        .all()
    )
    return {
        "attempts": [
            {
                "id": r.id,
                "subject": r.subject,
                "chapter": r.chapter,
                "score_percent": r.score_percent,
                "correct_answers": r.correct_answers,
                "total_questions": r.total_questions,
                "xp_earned": r.xp_earned,
                "completed_at": r.completed_at.isoformat() if r.completed_at else "",
            }
            for r in rows
        ]
    }
