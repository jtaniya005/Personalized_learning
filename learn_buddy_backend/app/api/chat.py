from datetime import datetime
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status
from pydantic import BaseModel

from app.db.database import SessionLocal
from app.dependencies.auth_deps import get_current_user, get_current_user_optional
from app.models.user import User
from app.services.ai.categorization_service import CATEGORIES
from app.services.ai.chroma_service import chroma_journey_service
from app.services.ai.gemini_service import gemini_mentor_service
from app.services.ai.mentor_graph import mentor_graph_service

router = APIRouter(prefix="/chat", tags=["AI Mentor Chat"])


class ChatMessageRequest(BaseModel):
    message: str
    subject: Optional[str] = "General"
    language: Optional[str] = None


class ChatMessageResponse(BaseModel):
    response: str
    subject: str
    category_applied: str
    category_title: str
    timestamp: str
    context_used: List[str] = []
    audio_base64: Optional[str] = None
    tts_provider: Optional[str] = None
    career_grounded: bool = False


@router.post("/message", response_model=ChatMessageResponse)
async def send_chat_message(
    payload: ChatMessageRequest,
    current_user: User = Depends(get_current_user),
):
    """
    Processes a student's chat message through the server-side LangGraph workflow:
    - Loads student learning journey from ChromaDB
    - Silently classifies intent in `intent_node` (doubt / career / study_plan / motivation / viva / conversation)
    - Activates the corresponding specialist node using `app/skill/*.txt` + Gemini 2.5 Flash (+ Pinecone Career RAG)
    - Saves the turn back to ChromaDB & generates Edge-TTS audio
    - Internal node routing stays 100% hidden on the server side.
    """
    query = payload.message.strip()
    if not query:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Message cannot be empty.",
        )

    cat_id = current_user.performance_category or "average"
    cat_info = CATEGORIES.get(cat_id, CATEGORIES["average"])

    result = await mentor_graph_service.invoke(
        query=query,
        user_id=current_user.id,
        user_name=current_user.name or "Student",
        student_class=current_user.student_class or 10,
        board=current_user.board,
        school=current_user.school,
        stream=current_user.stream,
        subjects=current_user.subjects or [],
        previous_class_percentage=current_user.previous_class_percentage,
        marksheet_data=current_user.marksheet_data or {},
        performance_category=cat_id,
        weak_subjects=current_user.weak_subjects or [],
        strong_subjects=current_user.strong_subjects or [],
        buddy_tone=current_user.buddy_tone or "friendly",
        language=payload.language or current_user.language or "hi",
        subject=payload.subject or "General",
        channel="chat",
        generate_tts=False,
        save_memory=True,
    )

    return ChatMessageResponse(
        response=result["reply"],
        subject=result.get("subject") or payload.subject or "General",
        category_applied=cat_id,
        category_title=cat_info["title"],
        timestamp=datetime.utcnow().isoformat(),
        context_used=result.get("context_used", []),
        audio_base64=result.get("audio_base64"),
        tts_provider=result.get("tts_provider"),
        career_grounded=result.get("career_grounded", False),
    )


@router.post("/image-doubt")
async def solve_image_doubt_endpoint(
    file: UploadFile = File(...),
    question: Optional[str] = Form("Please solve this question step-by-step and explain clearly."),
    subject: Optional[str] = Form("General"),
    language: Optional[str] = Form(None),
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    """Snap-a-Doubt: Multimodal photo-based doubt solving via Gemini 2.5 Flash Vision."""
    image_bytes = await file.read()
    if not image_bytes or len(image_bytes) < 50:
        raise HTTPException(status_code=400, detail="Uploaded image is empty or invalid.")

    mime = file.content_type or "image/jpeg"
    user_id = current_user.id if current_user else "guest_student"
    user_name = current_user.name if current_user else "Student"
    student_class = current_user.student_class if current_user else 10
    stream = current_user.stream if current_user else None
    tone = current_user.buddy_tone if current_user else "friendly"
    lang = language or (current_user.language if current_user else "en")

    result = await gemini_mentor_service.solve_image_doubt(
        image_bytes=image_bytes,
        mime_type=mime,
        question=question or "Solve this step by step.",
        user_name=user_name,
        student_class=student_class,
        stream=stream,
        buddy_tone=tone,
        language=lang,
    )

    chroma_journey_service.log_interaction(
        user_id=user_id,
        query=f"[Photo Doubt] {question}",
        response=result["reply"],
        subject=subject or "General",
        category=(current_user.performance_category if current_user else "average") or "average",
        intent="doubt",
        channel="image_doubt",
    )

    return {
        "response": result["reply"],
        "subject": subject or "General",
        "timestamp": datetime.utcnow().isoformat(),
        "audio_base64": result.get("audio_base64"),
        "tts_provider": result.get("tts_provider"),
    }


@router.get("/history")
def get_chat_history(
    limit: int = 40,
    user_id: Optional[str] = None,
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    """Retrieves previous chat & voice interactions stored in ChromaDB for this student."""
    uid = str(current_user.id) if (current_user and current_user.id) else (user_id or "Student")
    history = chroma_journey_service.get_recent_history(user_id=uid, limit=limit)
    if not history and current_user and current_user.name:
        history = chroma_journey_service.get_recent_history(user_id=current_user.name, limit=limit)
    return {"history": history, "count": len(history)}


def _lookup_user_by_id(user_id: Optional[str]) -> Optional[User]:
    if not user_id or str(user_id).strip() in ("", "guest_student", "Student"):
        return None
    db = SessionLocal()
    try:
        u = db.query(User).filter(User.id == str(user_id).strip()).first()
        if u:
            db.expunge(u)
            return u
    except Exception:
        pass
    finally:
        db.close()
    return None


async def handle_voice_chat(
    payload: Dict[str, Any],
    user: Optional[User] = None,
    channel: str = "chat",
) -> Dict[str, Any]:
    """
    Unified server-side LangGraph entry point used by `/api/chat`, `/api/ask`,
    and `/api/v1/chat/voice-chat`.
    Always enriches the AI prompt with the student's authoritative DB profile
    (class, board, stream, subjects, previous class %, marksheet marks, weak/strong subjects).
    """
    query = (payload.get("message") or "").strip()
    if not query:
        raise HTTPException(status_code=400, detail="Message is empty")

    db_user = user if isinstance(user, User) else _lookup_user_by_id(payload.get("user_id"))

    user_id = (
        (db_user.id if db_user else None)
        or payload.get("user_id")
        or "guest_student"
    )
    user_name = (
        (db_user.name if db_user and db_user.name and db_user.name != "Student" else None)
        or payload.get("name")
        or (db_user.name if db_user and db_user.name else None)
        or "Student"
    )
    student_class = (
        (db_user.student_class if db_user and db_user.student_class else None)
        or payload.get("student_class")
        or 10
    )
    board = (db_user.board if db_user and db_user.board else None) or payload.get("board")
    school = (db_user.school if db_user and db_user.school else None) or payload.get("school")
    stream = (db_user.stream if db_user and db_user.stream else None) or payload.get("stream")
    subjects = (
        list(db_user.subjects or [])
        if (db_user and db_user.subjects)
        else (payload.get("subjects") or [])
    )
    marksheet_data = (
        dict(db_user.marksheet_data or {})
        if (db_user and isinstance(db_user.marksheet_data, dict) and db_user.marksheet_data)
        else (payload.get("marksheet_data") if isinstance(payload.get("marksheet_data"), dict) else {})
    )
    prev_pct = (
        db_user.previous_class_percentage
        if (db_user and db_user.previous_class_percentage is not None)
        else payload.get("previous_class_percentage")
    )
    if prev_pct is None and isinstance(marksheet_data, dict) and marksheet_data.get("percentage") is not None:
        try:
            prev_pct = float(marksheet_data["percentage"])
        except (TypeError, ValueError):
            prev_pct = None

    performance_cat = (
        (db_user.performance_category if db_user and db_user.performance_category else None)
        or payload.get("performance_category")
        or "average"
    )
    weak_subs = (
        list(db_user.weak_subjects or [])
        if (db_user and db_user.weak_subjects)
        else (payload.get("weak_subjects") or [])
    )
    strong_subs = (
        list(db_user.strong_subjects or [])
        if (db_user and db_user.strong_subjects)
        else (payload.get("strong_subjects") or [])
    )
    tone = payload.get("buddy_tone") or (db_user.buddy_tone if db_user and db_user.buddy_tone else "friendly")
    language = payload.get("language") or (db_user.language if db_user and db_user.language else "hi")
    effective_channel = payload.get("channel") or channel

    result = await mentor_graph_service.invoke(
        query=query,
        user_id=str(user_id),
        user_name=user_name,
        student_class=int(student_class or 10),
        board=board,
        school=school,
        stream=stream,
        subjects=subjects or [],
        previous_class_percentage=prev_pct,
        marksheet_data=marksheet_data,
        performance_category=performance_cat or "average",
        weak_subjects=weak_subs or [],
        strong_subjects=strong_subs or [],
        buddy_tone=tone or "friendly",
        language=language or "hi",
        subject=payload.get("subject") or "General",
        channel=effective_channel,
        generate_tts=(effective_channel == "voice"),
        save_memory=True,
    )

    return {
        "reply": result["reply"],
        "question": query,
        "audio_base64": result.get("audio_base64"),
        "tts_provider": result.get("tts_provider", "edge_tts"),
        "category": performance_cat or "average",
        "career_grounded": result.get("career_grounded", False),
    }


@router.post("/voice-chat")
async def voice_chat_compat(
    payload: Dict[str, Any],
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    return await handle_voice_chat(payload, user=current_user, channel="voice")
