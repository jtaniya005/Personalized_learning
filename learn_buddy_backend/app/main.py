import os
from typing import Optional
from fastapi import FastAPI, WebSocket, File, Form, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import Response
from sqlalchemy import inspect, text

from app.core.config import settings
from app.db.database import engine, Base
from app.models.user import User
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


def _ensure_user_columns():
    """Safely adds newly introduced columns to existing SQLite/Postgres 'users' tables."""
    try:
        inspector = inspect(engine)
        if "users" not in inspector.get_table_names():
            return
        existing = {col["name"] for col in inspector.get_columns("users")}
        migrations = [
            ("xp_points", "INTEGER NOT NULL DEFAULT 0"),
            ("exam_target_date", "VARCHAR"),
            ("marksheet_history", "JSON DEFAULT '[]'"),
        ]
        with engine.begin() as conn:
            for col_name, col_def in migrations:
                if col_name not in existing:
                    conn.execute(text(f"ALTER TABLE users ADD COLUMN {col_name} {col_def}"))
                    print(f"[DB Migration] Added column users.{col_name}")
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
    description="Backend for Learn Buddy — personalized learning ecosystem for Class 10 & 12 with Gemini 2.5 Flash, Oral Viva, Flashcards, Cheat Sheets, Quizzes, Progress Analytics & Pinecone Career RAG.",
    version="2.0.0",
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
    try:
        from app.services.ai.gemini_service import get_gemini_client

        get_gemini_client()
        print("[INIT] Gemini client successfully pre-warmed for instant voice connections.")
    except Exception as e:
        print(f"[WARN] Failed to pre-warm Gemini client: {e}")


@app.get("/health", tags=["Health"])
@app.get("/api/health", tags=["Health"])
@app.get("/api/warmup", tags=["Health"])
@app.get("/api/v1/warmup", tags=["Health"])
def health_check():
    return {
        "status": "healthy",
        "service": settings.PROJECT_NAME,
        "gemini_model": settings.GEMINI_MODEL,
        "voice_ready": True,
        "version": "2.0.0",
    }


# ── Voice AI & Gemini 2.5 Flash Compatibility Endpoints ──
@app.post("/api/chat", tags=["Voice Assistant"])
async def legacy_chat_endpoint(payload: dict):
    """Answers study/career questions with Gemini 2.5 Flash + Pinecone career grounding + Edge-TTS."""
    from app.api.chat import handle_voice_chat

    return await handle_voice_chat(payload)


@app.post("/api/ask", tags=["Voice Assistant"])
async def ask_voice_endpoint(
    file: Optional[UploadFile] = File(None),
    message: Optional[str] = Form(None),
    language: Optional[str] = Form("hi"),
):
    """Processes uploaded audio file (via Gemini multimodal transcription) or text query and returns AI reply + TTS."""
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

    res = await handle_voice_chat({"message": query, "language": language or "hi"})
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
def legacy_reset_endpoint():
    return {"ok": True, "message": "Session reset successfully"}


@app.get("/api/chat/history", tags=["Voice Assistant"])
@app.get("/api/history", tags=["Voice Assistant"])
def api_chat_history(limit: int = 40, user_id: Optional[str] = None):
    """Retrieves stored ChromaDB chat interactions."""
    from app.services.ai.chroma_service import chroma_journey_service

    uid = user_id or "Student"
    history = chroma_journey_service.get_recent_history(user_id=uid, limit=limit)
    return {"history": history, "count": len(history)}


# ── Real-Time WebSocket Voice-to-Voice (Gemini Live: Mentor & Oral Viva) ──
@app.websocket("/ws/live")
async def websocket_live_endpoint(
    websocket: WebSocket,
    mode: str = "mentor",
    language: str = "hi",
    voice: str = "Puck",
    name: str = "Student",
    student_class: int = 10,
    stream: Optional[str] = None,
    subject: Optional[str] = None,
    topic: Optional[str] = None,
):
    """
    Real-Time Gemini Live WebSocket endpoint:
    - mode='mentor': Personal AI Study & Career Mentor + Silent Pinecone Career Tool
    - mode='viva': 'Teach Buddy' Oral Viva Examiner (Feynman Technique) for selected subject & topic
    """
    await websocket.accept()
    session = UnifiedLiveAudioSession(
        websocket=websocket,
        mode=mode,
        language=language,
        voice=voice,
        student_name=name,
        student_class=student_class,
        stream=stream,
        subject=subject,
        topic=topic,
    )
    await session.run()
