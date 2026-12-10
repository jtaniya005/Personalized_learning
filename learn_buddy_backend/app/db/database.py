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

if db_url.startswith("postgresql+psycopg://"):
    db_url = db_url.replace("postgresql+psycopg://", "postgresql+psycopg2://", 1)
elif db_url.startswith("postgres://"):
    db_url = db_url.replace("postgres://", "postgresql+psycopg2://", 1)
elif db_url.startswith("postgresql://"):
    db_url = db_url.replace("postgresql://", "postgresql+psycopg2://", 1)

ACTIVE_DB_BACKEND = "sqlite"

# Attempt to connect to primary DATABASE_URL (e.g. Supabase Postgres), auto-trying :5432 if :6543 times out,
# then falling back cleanly to local SQLite if completely unreachable.
if db_url.startswith("sqlite"):
    engine = create_engine(db_url, connect_args={"check_same_thread": False})
    ACTIVE_DB_BACKEND = "sqlite"
else:
    candidates = [db_url]
    if ":6543/" in db_url:
        candidates.append(db_url.replace(":6543/", ":5432/"))
    elif ":5432/" in db_url:
        candidates.append(db_url.replace(":5432/", ":6543/"))

    engine = None
    last_err = None
    for cand in candidates:
        try:
            connect_args = {"connect_timeout": 8} if "postgres" in cand else {}
            cand_engine = create_engine(cand, pool_pre_ping=True, connect_args=connect_args)
            with cand_engine.connect() as conn:
                pass
            engine = cand_engine
            ACTIVE_DB_BACKEND = "postgres"
            port_hint = ":5432" if ":5432/" in cand else (":6543" if ":6543/" in cand else "")
            print(f"[DB] Connected to primary PostgreSQL (Supabase {port_hint}) database.")
            break
        except Exception as exc:
            last_err = exc

    if engine is None:
        print(f"[DB] Primary PostgreSQL unreachable ({last_err}). Falling back to local SQLite: {SQLITE_DB_PATH}")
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
