import glob
import json
import os
from dotenv import load_dotenv

# Always resolve paths relative to learn_buddy_backend/ regardless of CWD
BACKEND_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
WORKSPACE_ROOT = os.path.abspath(os.path.join(BACKEND_DIR, ".."))

# Load environment variables strictly from learn_buddy_backend/.env
load_dotenv(os.path.join(BACKEND_DIR, ".env"))


def _resolve_backend_path(raw_path: str, default_rel: str) -> str:
    val = (raw_path or default_rel).strip()
    if os.path.isabs(val):
        return val
    return os.path.abspath(os.path.join(BACKEND_DIR, val))


def _discover_gcp_service_account() -> tuple[str, str]:
    """
    Auto-discovers the Google Cloud / Vertex AI service account JSON file.
    Supports both Docker/Cloud env vars and local JSON files:
      0. GCP_SERVICE_ACCOUNT_JSON (raw JSON or base64-encoded JSON env var — ideal for Docker/Cloud)
      1. GCP_SERVICE_ACCOUNT_PATH env var (relative to backend dir or workspace root)
      2. Default project-*.json in backend dir or workspace root
      3. Any service_account JSON (excluding Firebase Admin JSON) in backend dir or root
    Returns (resolved_path, project_id_from_json_or_env).
    """
    import base64
    import tempfile

    env_sa_json = os.getenv("GCP_SERVICE_ACCOUNT_JSON", "").strip()
    if env_sa_json:
        try:
            raw_text = env_sa_json
            if not raw_text.startswith("{"):
                raw_text = base64.b64decode(raw_text).decode("utf-8")
            parsed = json.loads(raw_text)
            if isinstance(parsed, dict) and parsed.get("type") == "service_account" and parsed.get("project_id"):
                target_path = os.path.join(tempfile.gettempdir(), "learn_buddy_gcp_sa.json")
                with open(target_path, "w", encoding="utf-8") as f:
                    json.dump(parsed, f)
                proj = os.getenv("GCP_PROJECT_ID", "").strip() or str(parsed["project_id"])
                return target_path, proj
        except Exception as exc:
            print(f"[Config] Warning: Could not parse GCP_SERVICE_ACCOUNT_JSON env var: {exc}")

    env_sa = os.getenv("GCP_SERVICE_ACCOUNT_PATH", "").strip()
    candidates: list[str] = []

    if env_sa:
        if os.path.isabs(env_sa):
            candidates.append(env_sa)
        else:
            candidates.append(os.path.abspath(os.path.join(BACKEND_DIR, env_sa)))
            candidates.append(os.path.abspath(os.path.join(WORKSPACE_ROOT, env_sa)))

    default_name = "project-534aac59-9682-41a2-b0d-0ccc0840f05c.json"
    candidates.append(os.path.join(BACKEND_DIR, default_name))
    candidates.append(os.path.join(WORKSPACE_ROOT, default_name))

    # Scan for any GCP Vertex AI service account JSON in backend dir or workspace root
    for folder in (BACKEND_DIR, WORKSPACE_ROOT):
        for path in sorted(glob.glob(os.path.join(folder, "*.json"))):
            fname = os.path.basename(path).lower()
            if "firebase" in fname or "package" in fname or "tsconfig" in fname:
                continue
            if path not in candidates:
                candidates.append(path)

    for path in candidates:
        if os.path.isfile(path):
            try:
                with open(path, "r", encoding="utf-8") as f:
                    data = json.load(f)
                if data.get("type") == "service_account" and data.get("project_id"):
                    proj = os.getenv("GCP_PROJECT_ID", "").strip() or str(data["project_id"])
                    return path, proj
            except Exception:
                continue

    fallback_path = os.path.join(BACKEND_DIR, default_name)
    return fallback_path, os.getenv("GCP_PROJECT_ID", "freekey-2026")


_SA_PATH, _SA_PROJECT_ID = _discover_gcp_service_account()

_DEFAULT_GOOGLE_CLIENT_ID = (
    "636718829223-uk3qjut3h15vlblimfh6tq6r5m64glqq.apps.googleusercontent.com"
)
_DEFAULT_GOOGLE_WEB_CLIENT_ID = (
    "580620131552-f5c620d1bmu992mvsnovj135l9vdhts3.apps.googleusercontent.com"
)
_DEFAULT_GOOGLE_ANDROID_CLIENT_ID = (
    "636718829223-phrv9pkjdpjo7arr0oppvg7h1m5jh9n4.apps.googleusercontent.com"
)
_DEFAULT_GOOGLE_IOS_CLIENT_ID = (
    "636718829223-os031t1uf9mbb9e8ie8qjmtg0nf5telt.apps.googleusercontent.com"
)


def _load_google_client_ids() -> list[str]:
    """Load allowed Google OAuth 2.0 client IDs from env, defaulting to the app's OAuth IDs."""
    raw_values = [
        os.getenv("GOOGLE_CLIENT_ID", ""),
        os.getenv("GOOGLE_CLIENT_IDS", ""),
    ]
    configured = list(
        dict.fromkeys(
            cid.strip()
            for raw in raw_values
            for cid in raw.split(",")
            if cid.strip()
        )
    )
    if configured:
        return configured
    return [
        _DEFAULT_GOOGLE_CLIENT_ID,
        _DEFAULT_GOOGLE_WEB_CLIENT_ID,
        _DEFAULT_GOOGLE_ANDROID_CLIENT_ID,
        _DEFAULT_GOOGLE_IOS_CLIENT_ID,
    ]


class Settings:
    BACKEND_DIR: str = BACKEND_DIR
    WORKSPACE_ROOT: str = WORKSPACE_ROOT
    SKILL_DIR: str = os.path.join(BACKEND_DIR, "app", "skill")
    PROJECT_NAME: str = "Learn Buddy API"
    API_V1_STR: str = "/api/v1"

    # Database (Supabase Postgres via .env, auto-fallback to local SQLite in database.py)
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
    SUPABASE_KEY: str = os.getenv("SUPABASE_KEY", "")
    SUPABASE_BUCKET: str = os.getenv("SUPABASE_BUCKET", "avatars")

    # Firebase (Google sign-in / Phone OTP / Email ID token verification)
    FIREBASE_PROJECT_ID: str = os.getenv("FIREBASE_PROJECT_ID", "learnbuddy-63a40")
    FIREBASE_CREDENTIALS_PATH: str = _resolve_backend_path(
        os.getenv("FIREBASE_CREDENTIALS_PATH", ""), "./firebase-service-account.json"
    )

    # Google OAuth 2.0 (Direct Google Sign-In ID token audience verification)
    GOOGLE_CLIENT_ID: str = (
        os.getenv("GOOGLE_CLIENT_ID", "").strip() or _DEFAULT_GOOGLE_CLIENT_ID
    )
    GOOGLE_CLIENT_IDS: list[str] = _load_google_client_ids()

    # Google Vertex AI / Gemini Configuration (auto-discovered from SA JSON)
    GEMINI_API_KEY: str = os.getenv("GEMINI_API_KEY", "")
    GCP_SERVICE_ACCOUNT_PATH: str = _SA_PATH
    GCP_PROJECT_ID: str = _SA_PROJECT_ID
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

    # SMTP Email OTP Verification
    MAIL_USERNAME: str = os.getenv("MAIL_USERNAME", "").strip()
    MAIL_PASSWORD: str = os.getenv("MAIL_PASSWORD", "").replace(" ", "").strip()
    MAIL_FROM: str = os.getenv("MAIL_FROM", "").strip() or os.getenv("MAIL_USERNAME", "").strip()
    MAIL_PORT: int = int(os.getenv("MAIL_PORT", "587") or "587")
    MAIL_SERVER: str = os.getenv("MAIL_SERVER", "smtp.gmail.com").strip()
    MAIL_FROM_NAME: str = os.getenv("MAIL_FROM_NAME", "Learn Buddy").strip()


settings = Settings()
