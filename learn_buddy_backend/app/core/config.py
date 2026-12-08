import os
from dotenv import load_dotenv

# Always resolve paths relative to learn_buddy_backend/ regardless of CWD
BACKEND_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

# Load environment variables strictly from learn_buddy_backend/.env
load_dotenv(os.path.join(BACKEND_DIR, ".env"))


def _resolve_backend_path(raw_path: str, default_rel: str) -> str:
    val = (raw_path or default_rel).strip()
    if os.path.isabs(val):
        return val
    return os.path.abspath(os.path.join(BACKEND_DIR, val))


class Settings:
    BACKEND_DIR: str = BACKEND_DIR
    PROJECT_NAME: str = "Learn Buddy API"
    API_V1_STR: str = "/api/v1"

    # Database (Defaults to local SQLite inside learn_buddy_backend/, or Supabase Postgres via .env)
    DATABASE_URL: str = os.getenv(
        "DATABASE_URL",
        f"sqlite:///{os.path.join(BACKEND_DIR, 'sql_app.db').replace(os.sep, '/')}",
    )

    # CORS configuration (tightened via env for production)
    CORS_ALLOW_ORIGINS: list[str] = [
        origin.strip()
        for origin in os.getenv("CORS_ALLOW_ORIGINS", "").split(",")
        if origin.strip()
    ]
    CORS_ALLOW_ORIGIN_REGEX: str = os.getenv(
        "CORS_ALLOW_ORIGIN_REGEX",
        r"^https?://(localhost|127\.0\.0\.1|10\.0\.2\.2)(:\d+)?$",
    )

    # Supabase credentials (for storage — avatars, future content uploads)
    SUPABASE_URL: str = os.getenv("SUPABASE_URL", "")
    SUPABASE_KEY: str = os.getenv("SUPABASE_KEY", "")  # Use service_role key for admin actions
    SUPABASE_BUCKET: str = os.getenv("SUPABASE_BUCKET", "avatars")

    # Firebase (Google sign-in ID token verification)
    FIREBASE_CREDENTIALS_PATH: str = _resolve_backend_path(
        os.getenv("FIREBASE_CREDENTIALS_PATH", ""), "./firebase-service-account.json"
    )

    # Google Vertex AI / Gemini Configuration (moved out of hardcoded service values)
    GEMINI_API_KEY: str = os.getenv("GEMINI_API_KEY", "")
    GCP_SERVICE_ACCOUNT_PATH: str = _resolve_backend_path(
        os.getenv("GCP_SERVICE_ACCOUNT_PATH", ""), "./project-534aac59-9682-41a2-b0d-0ccc0840f05c.json"
    )
    GCP_PROJECT_ID: str = os.getenv("GCP_PROJECT_ID", "freekey-2026")
    GCP_LOCATION: str = os.getenv("GCP_LOCATION", "us-central1")
    GEMINI_MODEL: str = os.getenv("GEMINI_MODEL", "gemini-2.5-flash")
    GEMINI_LIVE_MODEL: str = os.getenv(
        "GEMINI_LIVE_MODEL", "gemini-live-2.5-flash-native-audio"
    )

    # Optional secondary LLM keys
    OPENAI_API_KEY: str = os.getenv("OPENAI_API_KEY", "")
    ANTHROPIC_API_KEY: str = os.getenv("ANTHROPIC_API_KEY", "")
    CHROMA_PERSIST_DIR: str = _resolve_backend_path(
        os.getenv("CHROMA_PERSIST_DIR", ""), "./chroma_data"
    )

    # Pinecone Vector DB (loaded strictly from environment)
    PINECONE_API_KEY: str = os.getenv("PINECONE_API_KEY", "")
    PINECONE_INDEX_NAME: str = os.getenv("PINECONE_INDEX_NAME", "learn-buddy")

    # OCR Config
    TESSERACT_CMD: str = os.getenv("TESSERACT_CMD", "")


settings = Settings()
