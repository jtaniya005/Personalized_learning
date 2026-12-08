import os
from sqlalchemy import create_engine
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker
from app.core.config import settings

db_url = (settings.DATABASE_URL or "").strip()

# Absolute path to backend's SQLite DB to prevent empty DB creation when run from root
BACKEND_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SQLITE_DB_PATH = os.path.join(BACKEND_DIR, "sql_app.db")
SQLITE_URL = f"sqlite:///{SQLITE_DB_PATH.replace(os.sep, '/')}"

if os.getenv("USE_LOCAL_DB", "").lower() in ("true", "1") or not db_url:
    db_url = SQLITE_URL

if db_url.startswith("postgresql://"):
    db_url = db_url.replace("postgresql://", "postgresql+psycopg2://", 1)

ACTIVE_DB_BACKEND = "sqlite"

# Attempt to connect to primary DATABASE_URL (e.g. Supabase Postgres), fallback cleanly to SQLite if unreachable
try:
    if db_url.startswith("sqlite"):
        engine = create_engine(db_url, connect_args={"check_same_thread": False})
        ACTIVE_DB_BACKEND = "sqlite"
    else:
        connect_args = {"connect_timeout": 4} if "postgres" in db_url else {}
        engine = create_engine(db_url, pool_pre_ping=True, connect_args=connect_args)
        with engine.connect() as conn:
            pass
        ACTIVE_DB_BACKEND = "postgres"
        print("[DB] Connected to primary PostgreSQL (Supabase) database.")
except Exception as e:
    print(f"[DB] Primary PostgreSQL unreachable ({e}). Falling back to local SQLite: {SQLITE_DB_PATH}")
    engine = create_engine(SQLITE_URL, connect_args={"check_same_thread": False})
    ACTIVE_DB_BACKEND = "sqlite"

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
