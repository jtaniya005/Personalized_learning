import uuid
from datetime import datetime, timedelta
from typing import Optional
from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.dependencies.auth_deps import get_current_user
from app.models.user import User
from app.models.learning import StudySession, QuizAttempt, ChapterProgress, VivaAttempt

router = APIRouter(prefix="/progress", tags=["Progress & Analytics"])


class LogSessionRequest(BaseModel):
    subject: str = "General"
    topic: Optional[str] = None
    duration_minutes: int = 25
    session_type: str = "pomodoro"  # pomodoro | study | game | viva


def _build_class_quiz_leaderboard(db: Session, current_user: User) -> dict:
    """Ranks active students in the same class who have attempted AI quizzes by quiz marks."""
    student_class = current_user.student_class if current_user.student_class in (10, 12) else 10
    class_users = (
        db.query(User)
        .filter(User.student_class == student_class, User.is_active == True)
        .all()
    )
    user_map = {u.id: u for u in class_users}

    attempts_by_user: dict[str, list[QuizAttempt]] = {}
    if user_map:
        all_attempts = (
            db.query(QuizAttempt)
            .filter(QuizAttempt.user_id.in_(list(user_map.keys())))
            .all()
        )
        for att in all_attempts:
            attempts_by_user.setdefault(att.user_id, []).append(att)

    entries = []
    for uid, attempts in attempts_by_user.items():
        if not attempts:
            continue
        user_obj = user_map.get(uid)
        if not user_obj:
            continue
        quizzes_taken = len(attempts)
        total_correct = sum((a.correct_answers or 0) for a in attempts)
        total_questions = sum((a.total_questions or 0) for a in attempts)
        avg_score = round(sum((a.score_percent or 0.0) for a in attempts) / quizzes_taken, 1)
        best_score = round(max((a.score_percent or 0.0) for a in attempts), 1)
        entries.append({
            "user_id": uid,
            "name": (user_obj.name or "Student").strip() or "Student",
            "avatar_index": user_obj.avatar_index or 0,
            "is_current_user": uid == current_user.id,
            "average_score_percent": avg_score,
            "best_score_percent": best_score,
            "total_correct": total_correct,
            "total_questions": total_questions,
            "quizzes_taken": quizzes_taken,
        })

    entries.sort(
        key=lambda e: (
            -e["average_score_percent"],
            -e["total_correct"],
            -e["quizzes_taken"],
            e["name"].lower(),
        )
    )

    leaderboard = []
    my_entry = None
    prev_score_key = None
    prev_rank = 0
    for idx, entry in enumerate(entries):
        score_key = (entry["average_score_percent"], entry["total_correct"])
        rank = prev_rank if score_key == prev_score_key else idx + 1
        prev_score_key = score_key
        prev_rank = rank
        ranked_item = {"rank": rank, **entry}
        leaderboard.append(ranked_item)
        if entry["is_current_user"]:
            my_entry = ranked_item

    return {
        "student_class": student_class,
        "total_class_students": len(class_users),
        "quiz_attempters_count": len(leaderboard),
        "my_rank": my_entry["rank"] if my_entry else None,
        "my_average_score": my_entry["average_score_percent"] if my_entry else 0.0,
        "my_total_correct": my_entry["total_correct"] if my_entry else 0,
        "my_total_questions": my_entry["total_questions"] if my_entry else 0,
        "my_quizzes_taken": my_entry["quizzes_taken"] if my_entry else 0,
        "leaderboard": leaderboard,
    }


def _compute_streak_days(sessions: list[StudySession]) -> int:
    if not sessions:
        return 0
    active_dates = sorted({s.completed_at.date() for s in sessions if s.completed_at}, reverse=True)
    if not active_dates:
        return 0
    today = datetime.utcnow().date()
    yesterday = today - timedelta(days=1)
    if active_dates[0] < yesterday:
        return 0
    streak = 1
    for i in range(len(active_dates) - 1):
        if (active_dates[i] - active_dates[i + 1]).days == 1:
            streak += 1
        else:
            break
    return streak


@router.post("/log-session")
def log_study_session(
    payload: LogSessionRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Logs a completed Pomodoro/study/game session, awards XP, and recalculates streak."""
    duration = max(1, min(240, payload.duration_minutes))
    xp_earned = duration * 2 if payload.session_type == "pomodoro" else max(10, duration)

    session = StudySession(
        id=f"ses_{uuid.uuid4().hex[:12]}",
        user_id=current_user.id,
        subject=payload.subject or "General",
        topic=payload.topic,
        duration_minutes=duration,
        session_type=payload.session_type,
        xp_earned=xp_earned,
        completed_at=datetime.utcnow(),
    )
    db.add(session)
    db.flush()

    all_sessions = (
        db.query(StudySession)
        .filter(StudySession.user_id == current_user.id)
        .order_by(StudySession.completed_at.desc())
        .all()
    )
    new_streak = max(1, _compute_streak_days(all_sessions))
    current_user.streak_days = new_streak
    current_user.xp_points = (current_user.xp_points or 0) + xp_earned

    db.commit()
    db.refresh(current_user)

    return {
        "status": "logged",
        "session_id": session.id,
        "duration_minutes": duration,
        "xp_earned": xp_earned,
        "total_xp": current_user.xp_points,
        "streak_days": current_user.streak_days,
        "brain_break_unlocked": payload.session_type == "pomodoro" and duration >= 15,
    }


@router.get("/summary")
def progress_summary(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    now = datetime.utcnow()
    today_start = now.replace(hour=0, minute=0, second=0, microsecond=0)
    week_start = today_start - timedelta(days=6)
    prev_week_start = week_start - timedelta(days=7)

    sessions = db.query(StudySession).filter(StudySession.user_id == current_user.id).all()
    quizzes = db.query(QuizAttempt).filter(QuizAttempt.user_id == current_user.id).order_by(QuizAttempt.completed_at.desc()).all()
    vivas = db.query(VivaAttempt).filter(VivaAttempt.user_id == current_user.id).all()

    total_minutes = sum(s.duration_minutes for s in sessions)
    today_minutes = sum(s.duration_minutes for s in sessions if s.completed_at and s.completed_at >= today_start)
    this_week_minutes = sum(s.duration_minutes for s in sessions if s.completed_at and s.completed_at >= week_start)
    prev_week_minutes = sum(
        s.duration_minutes
        for s in sessions
        if s.completed_at and prev_week_start <= s.completed_at < week_start
    )

    if prev_week_minutes > 0:
        growth_pct = round(((this_week_minutes - prev_week_minutes) / prev_week_minutes) * 100)
    else:
        growth_pct = 100 if this_week_minutes > 0 else 0

    daily_goal = max(10, current_user.daily_goal_minutes or 30)
    daily_goal_pct = min(100, round((today_minutes / daily_goal) * 100))

    avg_quiz = round(sum(q.score_percent for q in quizzes) / len(quizzes), 1) if quizzes else 0.0
    avg_viva = round(sum(v.score for v in vivas) / len(vivas), 1) if vivas else 0.0

    # Days remaining until board exam target date
    days_to_exam = None
    if current_user.exam_target_date:
        try:
            target = datetime.strptime(current_user.exam_target_date[:10], "%Y-%m-%d").date()
            days_to_exam = max(0, (target - now.date()).days)
        except Exception:
            days_to_exam = None

    rank_info = _build_class_quiz_leaderboard(db, current_user)

    return {
        "total_minutes": total_minutes,
        "this_week_minutes": this_week_minutes,
        "this_week_hours": round(this_week_minutes / 60.0, 1),
        "today_minutes": today_minutes,
        "daily_goal_minutes": daily_goal,
        "daily_goal_percent": daily_goal_pct,
        "growth_percent": growth_pct,
        "streak_days": current_user.streak_days or 0,
        "xp_points": current_user.xp_points or 0,
        "total_sessions": len(sessions),
        "quizzes_taken": len(quizzes),
        "average_quiz_score": avg_quiz,
        "vivas_taken": len(vivas),
        "average_viva_score": avg_viva,
        "class_rank": rank_info["my_rank"],
        "quiz_attempters_count": rank_info["quiz_attempters_count"],
        "total_class_students": rank_info["total_class_students"],
        "exam_target_date": current_user.exam_target_date,
        "days_to_exam": days_to_exam,
        "performance_category": current_user.performance_category or "average",
        "recent_tests": [
            {
                "id": q.id,
                "subject": q.subject,
                "chapter": q.chapter,
                "score_percent": q.score_percent,
                "correct": q.correct_answers,
                "total": q.total_questions,
                "completed_at": q.completed_at.isoformat() if q.completed_at else "",
            }
            for q in quizzes[:10]
        ],
    }


@router.get("/weekly-activity")
def progress_weekly_activity(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    today = datetime.utcnow().date()
    start_date = today - timedelta(days=6)
    sessions = (
        db.query(StudySession)
        .filter(
            StudySession.user_id == current_user.id,
            StudySession.completed_at >= datetime.combine(start_date, datetime.min.time()),
        )
        .all()
    )

    minutes_by_date = {}
    for s in sessions:
        if s.completed_at:
            d = s.completed_at.date()
            minutes_by_date[d] = minutes_by_date.get(d, 0) + s.duration_minutes

    day_letters = ["M", "T", "W", "T", "F", "S", "S"]
    days = []
    for i in range(7):
        d = start_date + timedelta(days=i)
        days.append({
            "date": d.isoformat(),
            "label": day_letters[d.weekday()],
            "minutes": minutes_by_date.get(d, 0),
            "is_today": d == today,
        })

    return {
        "days": days,
        "total_week_minutes": sum(x["minutes"] for x in days),
    }


@router.get("/subjects")
def progress_by_subject(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    sessions = db.query(StudySession).filter(StudySession.user_id == current_user.id).all()
    quizzes = db.query(QuizAttempt).filter(QuizAttempt.user_id == current_user.id).all()
    chaps = db.query(ChapterProgress).filter(ChapterProgress.user_id == current_user.id).all()

    marksheet_marks = {}
    if isinstance(current_user.marksheet_data, dict):
        for m in current_user.marksheet_data.get("marks", []):
            if isinstance(m, dict) and m.get("subject"):
                marksheet_marks[m["subject"].lower()] = m

    subject_set = list(current_user.subjects or [])
    for m in marksheet_marks.values():
        if m["subject"] not in subject_set:
            subject_set.append(m["subject"])
    for s in sessions:
        if s.subject and s.subject != "General" and s.subject not in subject_set:
            subject_set.append(s.subject)
    if not subject_set:
        subject_set = (
            ["Mathematics", "Science", "Social Science", "English"]
            if (current_user.student_class or 10) == 10
            else ["Mathematics", "Physics", "Chemistry", "English"]
        )

    weak_lower = {w.lower() for w in (current_user.weak_subjects or [])}
    strong_lower = {s.lower() for s in (current_user.strong_subjects or [])}

    items = []
    for subj in subject_set:
        sl = subj.lower()
        mins = sum(s.duration_minutes for s in sessions if s.subject.lower() == sl)
        sub_quizzes = [q.score_percent for q in quizzes if q.subject.lower() == sl]
        sub_chaps = [c.progress_percent for c in chaps if c.subject.lower() == sl]
        mark_info = marksheet_marks.get(sl)

        if sub_quizzes:
            mastery = round(sum(sub_quizzes) / len(sub_quizzes), 1)
        elif mark_info and mark_info.get("percentage") is not None:
            mastery = float(mark_info["percentage"])
        elif sub_chaps:
            mastery = round(sum(sub_chaps) / len(sub_chaps), 1)
        else:
            mastery = 0.0

        tier = "Strong" if (sl in strong_lower or mastery >= 85) else (
            "Weak" if (sl in weak_lower or (0 < mastery < 60)) else "On Track"
        )
        items.append({
            "subject": subj,
            "study_minutes": mins,
            "mastery_percent": mastery,
            "quiz_count": len(sub_quizzes),
            "tier": tier,
            "is_weak": sl in weak_lower,
        })

    return {
        "subjects": items,
        "marksheet_history": current_user.marksheet_history or [],
    }


@router.get("/weak-chapters")
def progress_weak_chapters(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    weak_chaps = (
        db.query(ChapterProgress)
        .filter(ChapterProgress.user_id == current_user.id, ChapterProgress.is_weak == True)
        .all()
    )
    low_quizzes = (
        db.query(QuizAttempt)
        .filter(QuizAttempt.user_id == current_user.id, QuizAttempt.score_percent < 65.0)
        .order_by(QuizAttempt.completed_at.desc())
        .limit(8)
        .all()
    )
    low_vivas = (
        db.query(VivaAttempt)
        .filter(VivaAttempt.user_id == current_user.id, VivaAttempt.score < 6.5)
        .order_by(VivaAttempt.created_at.desc())
        .limit(5)
        .all()
    )

    items = []
    seen = set()
    for c in weak_chaps:
        key = (c.subject.lower(), c.chapter_title.lower())
        if key not in seen:
            seen.add(key)
            items.append({"subject": c.subject, "chapter": c.chapter_title, "reason": "Flagged weak chapter", "score": c.progress_percent})
    for q in low_quizzes:
        key = (q.subject.lower(), q.chapter.lower())
        if key not in seen:
            seen.add(key)
            items.append({"subject": q.subject, "chapter": q.chapter, "reason": f"Quiz score {q.score_percent}%", "score": q.score_percent})
    for v in low_vivas:
        key = (v.subject.lower(), v.topic.lower())
        if key not in seen:
            seen.add(key)
            items.append({"subject": v.subject, "chapter": v.topic, "reason": f"Oral Viva {v.score}/10", "score": v.score * 10})

    for ws in (current_user.weak_subjects or []):
        if not any(i["subject"].lower() == ws.lower() for i in items):
            items.append({"subject": ws, "chapter": f"{ws} Core Fundamentals", "reason": "Marksheet weak subject (<60%)", "score": 50.0})

    return {"weak_chapters": items}


@router.get("/quiz-leaderboard")
def progress_quiz_leaderboard(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Returns class-scoped AI Quiz ranking across all classmates who attempted quizzes."""
    return _build_class_quiz_leaderboard(db, current_user)
