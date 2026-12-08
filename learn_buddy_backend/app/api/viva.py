import uuid
from datetime import datetime
from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.dependencies.auth_deps import get_current_user, get_current_user_optional
from app.models.user import User
from app.models.learning import VivaAttempt, ChapterProgress
from app.services.ai.gemini_service import gemini_mentor_service
from app.services.ai.prompt_manager import prompt_manager
from app.services.ai.chroma_service import chroma_journey_service
from google.genai import types

router = APIRouter(prefix="/viva", tags=["Teach Buddy Oral Viva"])


class VivaTurnRequest(BaseModel):
    subject: str
    topic: str
    student_answer: str
    history: List[dict] = []
    language: str = "hinglish"


class VivaEvaluateRequest(BaseModel):
    subject: str
    topic: str
    transcript: str


@router.post("/turn")
async def viva_examiner_turn(
    payload: VivaTurnRequest,
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    """
    Turn-by-turn Viva Examiner reply (supports speech-to-text / text fallback alongside /ws/live?mode=viva).
    Returns examiner cross-question + Edge-TTS audio.
    """
    from app.services.ai.gemini_service import get_gemini_client
    import asyncio
    import base64
    import re

    sys_prompt = prompt_manager.get_viva_system_prompt(
        subject=payload.subject,
        topic=payload.topic,
        language=payload.language,
    )
    contents = []
    for h in payload.history[-8:]:
        role = "user" if h.get("role") == "student" else "model"
        contents.append(types.Content(role=role, parts=[types.Part.from_text(text=h.get("text", ""))]))
    contents.append(types.Content(role="user", parts=[types.Part.from_text(text=payload.student_answer)]))

    reply_text = ""
    try:
        client = get_gemini_client()
        res = await asyncio.wait_for(
            asyncio.to_thread(
                client.models.generate_content,
                model=gemini_mentor_service.model_name,
                contents=contents,
                config=types.GenerateContentConfig(
                    system_instruction=sys_prompt,
                    temperature=0.6,
                    max_output_tokens=250,
                ),
            ),
            timeout=20.0,
        )
        reply_text = (res.text or "").strip()
        # Strip any accidental internal meta-notes like "(Switched to 'doubt' intent...)"
        reply_text = re.sub(r"\s*\([^)]*(?:intent|background|mode|switched)[^)]*\)\s*", " ", reply_text, flags=re.IGNORECASE).strip()
    except Exception as e:
        print(f"[VivaTurn] fallback triggered: {e}")

    if not reply_text:
        reply_text = f"Nice explanation of {payload.topic}! Now tell me — can you give one real-world example or write the key formula related to {payload.topic}?"

    audio_b64 = None
    try:
        audio = await asyncio.wait_for(
            gemini_mentor_service.generate_speech_bytes(reply_text[:300], language=payload.language),
            timeout=8.0,
        )
        if audio:
            audio_b64 = base64.b64encode(audio).decode("utf-8")
    except Exception:
        pass

    return {
        "examiner_reply": reply_text,
        "audio_base64": audio_b64,
    }


@router.post("/evaluate")
async def evaluate_oral_viva(
    payload: VivaEvaluateRequest,
    current_user: Optional[User] = Depends(get_current_user_optional),
    db: Session = Depends(get_db),
):
    """
    Evaluates a completed 'Teach Buddy' oral viva transcript using the Feynman Technique,
    returns { score (0-10), strengths, gaps, revision_tip }, awards XP, and logs weak topic if score < 6.5.
    """
    if not payload.transcript or len(payload.transcript.strip()) < 5:
        raise HTTPException(status_code=400, detail="Viva transcript is too short to evaluate.")

    student_class = (current_user.student_class if current_user and current_user.student_class else 10)
    result = await gemini_mentor_service.evaluate_viva(
        subject=payload.subject,
        topic=payload.topic,
        transcript=payload.transcript,
        student_class=student_class,
    )

    score = float(result.get("score", 7.0))
    strengths = result.get("strengths", [])
    gaps = result.get("gaps", [])
    revision_tip = result.get("revision_tip", "")
    attempt_id = f"viv_{uuid.uuid4().hex[:12]}"
    xp_earned = max(20, int(score * 6))
    total_xp = xp_earned

    if current_user:
        attempt = VivaAttempt(
            id=attempt_id,
            user_id=current_user.id,
            subject=payload.subject,
            topic=payload.topic,
            score=score,
            strengths=strengths,
            gaps=gaps,
            revision_tip=revision_tip,
            transcript=payload.transcript,
            created_at=datetime.utcnow(),
        )
        db.add(attempt)

        # Log weak topic into ChapterProgress & user weak_subjects if score < 6.5
        if score < 6.5:
            chap_id = f"viva_{payload.subject.lower().replace(' ', '_')}_{payload.topic.lower().replace(' ', '_')[:20]}"
            existing_cp = (
                db.query(ChapterProgress)
                .filter(ChapterProgress.user_id == current_user.id, ChapterProgress.chapter_title == payload.topic)
                .first()
            )
            if not existing_cp:
                db.add(
                    ChapterProgress(
                        id=f"cp_{uuid.uuid4().hex[:12]}",
                        user_id=current_user.id,
                        subject=payload.subject,
                        chapter_id=chap_id,
                        chapter_title=payload.topic,
                        progress_percent=round(score * 10, 1),
                        status="in_progress",
                        is_weak=True,
                    )
                )
            else:
                existing_cp.is_weak = True

        current_user.xp_points = (current_user.xp_points or 0) + xp_earned
        db.commit()
        db.refresh(current_user)
        total_xp = current_user.xp_points

        try:
            chroma_journey_service.log_interaction(
                user_id=current_user.id,
                query=f"Completed Oral Viva on {payload.subject} — {payload.topic}",
                response=f"Scored {score}/10. Gaps: {', '.join(gaps[:2]) or 'None'}. Tip: {revision_tip}",
                subject=payload.subject,
                category=current_user.performance_category or "average",
                intent="viva",
                channel="viva",
            )
        except Exception:
            pass

    return {
        "attempt_id": attempt_id,
        "subject": payload.subject,
        "topic": payload.topic,
        "score": score,
        "strengths": strengths,
        "gaps": gaps,
        "revision_tip": revision_tip,
        "xp_earned": xp_earned,
        "total_xp": total_xp,
    }


@router.get("/history")
def list_viva_history(
    limit: int = 15,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rows = (
        db.query(VivaAttempt)
        .filter(VivaAttempt.user_id == current_user.id)
        .order_by(VivaAttempt.created_at.desc())
        .limit(limit)
        .all()
    )
    return {
        "attempts": [
            {
                "id": r.id,
                "subject": r.subject,
                "topic": r.topic,
                "score": r.score,
                "strengths": r.strengths,
                "gaps": r.gaps,
                "revision_tip": r.revision_tip,
                "created_at": r.created_at.isoformat() if r.created_at else "",
            }
            for r in rows
        ]
    }
