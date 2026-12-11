import os
from typing import Optional
from fastapi import Depends, FastAPI, File, Form, UploadFile, WebSocket
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import Response
from sqlalchemy import inspect, text

from app.core.config import settings
from app.core.security import decode_access_token
from app.db.database import ACTIVE_DB_BACKEND, Base, SessionLocal, engine
from app.dependencies.auth_deps import _verify_firebase_token, get_current_user_optional
from app.models.user import User, EmailOTP
from app.models.learning import (
    StudySession,
    QuizAttempt,
    ChapterProgress,
    FlashcardDeck,
    SavedCheatSheet,
    VivaAttempt,
)

from app.api.auth import router as auth_router
from app.api.users import router as users_router
from app.api.students import router as students_router
from app.api.chat import router as chat_router
from app.api.study_material import router as study_material_router
from app.api.progress import router as progress_router
from app.api.quiz import router as quiz_router
from app.api.careers import router as careers_router
from app.api.flashcards import router as flashcards_router
from app.api.revision import router as revision_router
from app.api.viva import router as viva_router
from app.api._not_yet_built import router as notifications_router

from app.middleware.logging import RequestLoggingMiddleware
from app.middleware.error_handler import register_error_handlers
from app.services.ai.live_voice_service import UnifiedLiveAudioSession
from app.services.ai.gemini_service import gemini_mentor_service
from app.services.ai.prompt_manager import prompt_manager


def _ensure_user_columns():
    """Safely adds any missing columns from the User model to existing SQLite/Postgres 'users' tables."""
    try:
        inspector = inspect(engine)
        if "users" not in inspector.get_table_names():
            return
        existing = {col["name"] for col in inspector.get_columns("users")}
        is_pg = engine.url.drivername.startswith("postgres")
        json_empty_arr = "'[]'::json" if is_pg else "'[]'"
        json_empty_obj = "'{}'::json" if is_pg else "'{}'"
        bool_false = "FALSE" if is_pg else "0"
        bool_true = "TRUE" if is_pg else "1"

        migrations = [
            ("name", "VARCHAR NOT NULL DEFAULT 'Student'"),
            ("email", "VARCHAR"),
            ("phone", "VARCHAR"),
            ("password_hash", "VARCHAR"),
            ("student_class", "INTEGER NOT NULL DEFAULT 10"),
            ("school", "VARCHAR"),
            ("board", "VARCHAR"),
            ("stream", "VARCHAR"),
            ("subjects", f"JSON NOT NULL DEFAULT {json_empty_arr}"),
            ("previous_class_percentage", "DOUBLE PRECISION" if is_pg else "REAL"),
            ("avatar_index", "INTEGER NOT NULL DEFAULT 0"),
            ("profile_photo", "TEXT"),
            ("daily_goal_minutes", "INTEGER NOT NULL DEFAULT 30"),
            ("marksheet_data", f"JSON NOT NULL DEFAULT {json_empty_obj}"),
            ("marksheet_history", f"JSON NOT NULL DEFAULT {json_empty_arr}"),
            ("performance_category", "VARCHAR"),
            ("weak_subjects", f"JSON NOT NULL DEFAULT {json_empty_arr}"),
            ("strong_subjects", f"JSON NOT NULL DEFAULT {json_empty_arr}"),
            ("study_plan", f"JSON NOT NULL DEFAULT {json_empty_obj}"),
            ("career_recommendations", f"JSON NOT NULL DEFAULT {json_empty_arr}"),
            ("dark_mode", f"BOOLEAN NOT NULL DEFAULT {bool_false}"),
            ("language", "VARCHAR NOT NULL DEFAULT 'en'"),
            ("buddy_tone", "VARCHAR NOT NULL DEFAULT 'friendly'"),
            ("daily_reminder_on", f"BOOLEAN NOT NULL DEFAULT {bool_true}"),
            ("reminder_time", "VARCHAR NOT NULL DEFAULT '19:00'"),
            ("streak_alert_on", f"BOOLEAN NOT NULL DEFAULT {bool_true}"),
            ("streak_days", "INTEGER NOT NULL DEFAULT 0"),
            ("xp_points", "INTEGER NOT NULL DEFAULT 0"),
            ("exam_target_date", "VARCHAR"),
            ("google_id", "VARCHAR"),
            ("auth_provider", "VARCHAR NOT NULL DEFAULT 'email'"),
            ("is_active", f"BOOLEAN NOT NULL DEFAULT {bool_true}"),
            ("created_at", "TIMESTAMP DEFAULT CURRENT_TIMESTAMP"),
            ("updated_at", "TIMESTAMP DEFAULT CURRENT_TIMESTAMP"),
        ]
        with engine.begin() as conn:
            for col_name, col_def in migrations:
                if col_name not in existing:
                    conn.execute(text(f"ALTER TABLE users ADD COLUMN {col_name} {col_def}"))
                    print(f"[DB Migration] Added column users.{col_name}")
            existing_indexes = {idx["name"] for idx in inspector.get_indexes("users")}
            if "ix_users_google_id" not in existing_indexes:
                conn.execute(text("CREATE UNIQUE INDEX IF NOT EXISTS ix_users_google_id ON users (google_id)"))
    except Exception as e:
        print(f"[WARN] Auto-migration check skipped: {e}")


# Create tables & ensure columns exist on pre-existing DBs
Base.metadata.create_all(bind=engine)
_ensure_user_columns()

# Firebase Admin (safe fallback)
try:
    import firebase_admin
    from firebase_admin import credentials

    if os.path.exists(settings.FIREBASE_CREDENTIALS_PATH):
        cred = credentials.Certificate(settings.FIREBASE_CREDENTIALS_PATH)
        firebase_admin.initialize_app(cred)
except Exception:
    pass

app = FastAPI(
    title=settings.PROJECT_NAME,
    description=(
        "Backend for Learn Buddy — personalized Class 10 & 12 AI learning ecosystem powered by "
        "LangGraph multi-node intent orchestration, Gemini 2.5 Flash, Gemini Live Native Audio Voice AI, "
        "ChromaDB journey memory, Pinecone Career RAG, Oral Viva, Flashcards, Cheat Sheets & Quizzes."
    ),
    version="2.1.0",
)

# Tightened CORS configuration driven by environment settings
cors_kwargs = {
    "allow_credentials": True,
    "allow_methods": ["*"],
    "allow_headers": ["*"],
}
if settings.CORS_ALLOW_ORIGINS:
    cors_kwargs["allow_origins"] = settings.CORS_ALLOW_ORIGINS
else:
    cors_kwargs["allow_origin_regex"] = settings.CORS_ALLOW_ORIGIN_REGEX

app.add_middleware(CORSMiddleware, **cors_kwargs)
app.add_middleware(RequestLoggingMiddleware)
register_error_handlers(app)

app.include_router(auth_router, prefix=settings.API_V1_STR)
app.include_router(users_router, prefix=settings.API_V1_STR)
app.include_router(students_router, prefix=settings.API_V1_STR)
app.include_router(chat_router, prefix=settings.API_V1_STR)
app.include_router(study_material_router, prefix=settings.API_V1_STR)
app.include_router(progress_router, prefix=settings.API_V1_STR)
app.include_router(quiz_router, prefix=settings.API_V1_STR)
app.include_router(careers_router, prefix=settings.API_V1_STR)
app.include_router(flashcards_router, prefix=settings.API_V1_STR)
app.include_router(revision_router, prefix=settings.API_V1_STR)
app.include_router(viva_router, prefix=settings.API_V1_STR)
app.include_router(notifications_router, prefix=settings.API_V1_STR)


@app.on_event("startup")
async def warmup_client():
    import asyncio
    try:
        from app.services.ai.gemini_service import get_gemini_client
        from app.services.ai.mentor_graph import mentor_graph_service
        from app.services.ai.rag_service import rag_service
        from app.services.ai.live_voice_service import preload_voice_fillers

        get_gemini_client()
        _ = mentor_graph_service.graph
        # Warm up Pinecone embeddings & voice filler clips in background (non-blocking)
        asyncio.create_task(asyncio.to_thread(rag_service.warmup))
        asyncio.create_task(preload_voice_fillers())
        skills = prompt_manager.list_available_skills()
        print(
            f"[INIT] Learn Buddy ready | DB={ACTIVE_DB_BACKEND} | "
            f"Pinecone={'connected' if rag_service.index else 'fallback'} | "
            f"Chat={settings.GEMINI_MODEL} | Voice={settings.GEMINI_LIVE_MODEL} | "
            f"Skills={len(skills)} files loaded from app/skill/"
        )
    except Exception as e:
        print(f"[WARN] Startup warmup note: {e}")


@app.get("/health", tags=["Health"])
@app.get("/api/health", tags=["Health"])
@app.get("/api/warmup", tags=["Health"])
@app.get("/api/v1/warmup", tags=["Health"])
def health_check():
    from app.services.ai.rag_service import rag_service

    return {
        "status": "healthy",
        "service": settings.PROJECT_NAME,
        "database": ACTIVE_DB_BACKEND,
        "pinecone_ready": bool(rag_service.index),
        "gemini_model": settings.GEMINI_MODEL,
        "gemini_live_model": settings.GEMINI_LIVE_MODEL,
        "langgraph_ready": True,
        "voice_ready": True,
        "skills_loaded": len(prompt_manager.list_available_skills()),
        "version": "2.1.0",
    }


# ── Voice AI & LangGraph Chat Endpoints ──
@app.post("/api/chat", tags=["Voice Assistant"])
async def legacy_chat_endpoint(
    payload: dict,
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    """Answers study/career/motivation questions via server-side LangGraph + Gemini 2.5 Flash + ChromaDB + Edge-TTS."""
    from app.api.chat import handle_voice_chat

    return await handle_voice_chat(payload, user=current_user, channel=payload.get("channel", "chat"))


@app.post("/api/ask", tags=["Voice Assistant"])
async def ask_voice_endpoint(
    file: Optional[UploadFile] = File(None),
    message: Optional[str] = Form(None),
    language: Optional[str] = Form("hi"),
    user_id: Optional[str] = Form(None),
    name: Optional[str] = Form(None),
    student_class: Optional[int] = Form(None),
    stream: Optional[str] = Form(None),
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    """
    Voice audio-upload fallback endpoint (Mobile/Desktop/Non-WS):
    Transcribes uploaded audio via Gemini 2.5 Flash, routes silently through LangGraph
    (`channel="voice"`), persists to ChromaDB journey memory, and returns AI reply + Edge-TTS audio.
    """
    from app.api.chat import handle_voice_chat

    query = (message or "").strip()
    transcribed_text = ""

    if file is not None:
        audio_bytes = await file.read()
        if audio_bytes and len(audio_bytes) > 100:
            mime = file.content_type or "audio/wav"
            transcribed_text = await gemini_mentor_service.transcribe_audio_query(
                audio_bytes=audio_bytes, mime_type=mime
            )
            if transcribed_text and not query:
                query = transcribed_text

    if not query:
        query = "Can you guide me on my board exam study plan and career pathways?"

    payload = {
        "message": query,
        "language": language or (current_user.language if current_user else "hi"),
        "user_id": user_id or (current_user.id if current_user else None),
        "name": name or (current_user.name if current_user else None),
        "student_class": student_class or (current_user.student_class if current_user else 10),
        "stream": stream or (current_user.stream if current_user else None),
        "channel": "voice",
    }
    res = await handle_voice_chat(payload, user=current_user, channel="voice")
    if transcribed_text:
        res["transcript"] = transcribed_text
    return res


@app.post("/api/tts", tags=["Voice Assistant"])
async def tts_endpoint(payload: dict):
    """Synthesizes text to MP3 audio stream using Edge Neural TTS."""
    text_in = payload.get("text", "")
    lang = payload.get("language", "hi")
    audio = await gemini_mentor_service.generate_speech_bytes(text_in, language=lang)
    return Response(content=audio, media_type="audio/mpeg")


@app.post("/api/reset", tags=["Voice Assistant"])
def legacy_reset_endpoint(
    payload: Optional[dict] = None,
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    from app.services.ai.chroma_service import chroma_journey_service

    uid = (current_user.id if current_user else None) or ((payload or {}).get("user_id"))
    cleared = chroma_journey_service.clear_user_history(uid) if uid else 0
    return {"ok": True, "message": "Session reset successfully", "cleared_records": cleared}


@app.get("/api/chat/history", tags=["Voice Assistant"])
@app.get("/api/history", tags=["Voice Assistant"])
def api_chat_history(
    limit: int = 40,
    user_id: Optional[str] = None,
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    """Retrieves stored ChromaDB chat & voice journey interactions."""
    from app.services.ai.chroma_service import chroma_journey_service

    uid = (current_user.id if current_user else None) or user_id or "Student"
    history = chroma_journey_service.get_recent_history(user_id=uid, limit=limit)
    return {"history": history, "count": len(history)}


def _load_user_for_ws(user_id: Optional[str], token: Optional[str]) -> Optional[User]:
    """Resolves the authenticated User record from DB for a WebSocket Voice Live session."""
    db = SessionLocal()
    try:
        resolved_uid = None
        if token:
            jwt_payload = decode_access_token(token)
            if jwt_payload and jwt_payload.get("sub"):
                resolved_uid = jwt_payload["sub"]
            else:
                try:
                    decoded = _verify_firebase_token(token)
                    resolved_uid = decoded.get("uid") or decoded.get("sub")
                except Exception:
                    pass

        lookup_id = resolved_uid or user_id
        if lookup_id:
            user = db.query(User).filter(User.id == lookup_id).first()
            if user and user.is_active:
                db.expunge(user)
                return user
        return None
    except Exception:
        return None
    finally:
        db.close()


# ── Real-Time WebSocket Voice-to-Voice (Gemini Live Native Audio: Mentor & Oral Viva) ──
@app.websocket("/ws/live")
async def websocket_live_endpoint(
    websocket: WebSocket,
    mode: str = "mentor",
    language: str = "hi",
    voice: str = "Puck",
    user_id: Optional[str] = None,
    token: Optional[str] = None,
    name: str = "Student",
    student_class: int = 10,
    board: Optional[str] = None,
    school: Optional[str] = None,
    stream: Optional[str] = None,
    subjects: Optional[str] = None,
    previous_class_percentage: Optional[float] = None,
    weak_subjects: Optional[str] = None,
    strong_subjects: Optional[str] = None,
    subject: Optional[str] = None,
    topic: Optional[str] = None,
    skip_greeting: bool = False,
):
    """
    Real-Time Gemini Live WebSocket endpoint (`gemini-live-2.5-flash-native-audio`):
    - mode='mentor': Personal AI Study & Career Voice Mentor + Silent Pinecone RAG + ChromaDB Journey Memory + LangGraph Specialist Brain
    - mode='viva': 'Teach Buddy' Oral Viva Examiner (Feynman Technique) for selected subject & topic
    """
    await websocket.accept()
    db_user = _load_user_for_ws(user_id=user_id, token=token)

    effective_uid = (db_user.id if db_user else None) or user_id or name or "guest_student"
    effective_name = (db_user.name if db_user and db_user.name else None) or name or "Student"
    effective_class = (db_user.student_class if db_user and db_user.student_class else None) or student_class or 10
    effective_board = (db_user.board if db_user and db_user.board else None) or board or "CBSE"
    effective_school = (db_user.school if db_user and db_user.school else None) or school
    effective_stream = (db_user.stream if db_user and db_user.stream else None) or stream
    parsed_subjects = [s.strip() for s in (subjects or "").split(",") if s.strip()]
    effective_subjects = list(db_user.subjects or []) if (db_user and db_user.subjects) else parsed_subjects
    effective_marksheet = dict(db_user.marksheet_data or {}) if (db_user and isinstance(db_user.marksheet_data, dict)) else {}
    effective_prev_pct = (
        db_user.previous_class_percentage
        if (db_user and db_user.previous_class_percentage is not None)
        else (
            float(effective_marksheet["percentage"])
            if effective_marksheet.get("percentage") is not None
            else previous_class_percentage
        )
    )
    effective_cat = (db_user.performance_category if db_user and db_user.performance_category else None) or "average"
    parsed_weak = [s.strip() for s in (weak_subjects or "").split(",") if s.strip()]
    parsed_strong = [s.strip() for s in (strong_subjects or "").split(",") if s.strip()]
    effective_weak = list(db_user.weak_subjects or []) if (db_user and db_user.weak_subjects) else parsed_weak
    effective_strong = list(db_user.strong_subjects or []) if (db_user and db_user.strong_subjects) else parsed_strong
    effective_tone = (db_user.buddy_tone if db_user and db_user.buddy_tone else None) or "friendly"
    effective_lang = language or (db_user.language if db_user and db_user.language else "hi")

    session = UnifiedLiveAudioSession(
        websocket=websocket,
        mode=mode,
        language=effective_lang,
        voice=voice,
        user_id=effective_uid,
        student_name=effective_name,
        student_class=effective_class,
        board=effective_board,
        school=effective_school,
        stream=effective_stream,
        subjects=effective_subjects,
        previous_class_percentage=effective_prev_pct,
        marksheet_data=effective_marksheet,
        category=effective_cat,
        weak_subjects=effective_weak,
        strong_subjects=effective_strong,
        buddy_tone=effective_tone,
        subject=subject,
        topic=topic,
        skip_greeting=skip_greeting,
    )
    await session.run()
