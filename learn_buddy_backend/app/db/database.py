import os
from sqlalchemy import create_engine
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker
from app.core.config import settings

db_url = settings.DATABASE_URL

# Absolute path to backend's SQLite DB to prevent empty DB creation when run from root
BACKEND_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SQLITE_DB_PATH = os.path.join(BACKEND_DIR, "sql_app.db")
SQLITE_URL = f"sqlite:///{SQLITE_DB_PATH.replace(os.sep, '/')}"

# If explicitly set to local SQLite, or if pointing to the expired legacy Supabase tenant, use SQLite directly
if os.getenv("USE_LOCAL_DB", "").lower() in ("true", "1") or "fxhklhfapzplvvafndqq" in db_url:
    db_url = SQLITE_URL

if db_url.startswith("postgresql://"):
    db_url = db_url.replace("postgresql://", "postgresql+psycopg2://", 1)

# Attempt to connect to primary DATABASE_URL, fallback to SQLite if paused/unreachable
try:
    if db_url.startswith("sqlite"):
        engine = create_engine(db_url, connect_args={"check_same_thread": False})
    else:
        connect_args = {"connect_timeout": 3} if "postgres" in db_url else {}
        engine = create_engine(db_url, connect_args=connect_args)
        # Test DB connection
        with engine.connect() as conn:
            pass
except Exception:
    # Clean fallback to SQLite for local development
    engine = create_engine(SQLITE_URL, connect_args={"check_same_thread": False})

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base = declarative_base()

# Dependency to get db session
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
