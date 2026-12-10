"""
Ad-hoc schema patches — run after changing a model, when create_all
(which only ADDS missing tables, never alters existing ones) isn't
enough. Add an ALTER TABLE block here each time you add/rename a
column on an existing table, matching the pattern below.

Usage:
    python migrate_db.py
"""
import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from dotenv import load_dotenv
load_dotenv()

from sqlalchemy import text
from app.db.database import engine, Base
import app.models  # noqa: F401 — registers all models on Base.metadata


def run_safe(conn, sql: str, description: str):
    try:
        conn.execute(text(sql))
        conn.commit()
        print(f"OK: {description}")
    except Exception as e:
        try:
            conn.rollback()
        except Exception:
            pass
        print(f"Skipped ({description}): {e}")


def main():
    print("Creating any missing tables...")
    Base.metadata.create_all(bind=engine)
    print(f"Tables tracked: {list(Base.metadata.tables.keys())}")

    # Example of the pattern to follow for future column additions —
    # commented out since nothing needs patching yet:
    #
    with engine.connect() as conn:
        run_safe(
            conn,
            "ALTER TABLE users ADD COLUMN IF NOT EXISTS stream VARCHAR",
            "add users.stream",
        )
        run_safe(
            conn,
            "ALTER TABLE users ADD COLUMN google_id VARCHAR",
            "add users.google_id",
        )
        run_safe(
            conn,
            "CREATE UNIQUE INDEX IF NOT EXISTS ix_users_google_id ON users (google_id)",
            "index users.google_id",
        )
        run_safe(
            conn,
            "ALTER TABLE users ADD COLUMN auth_provider VARCHAR NOT NULL DEFAULT 'email'",
            "add users.auth_provider",
        )
        is_pg = engine.url.drivername.startswith("postgres")
        pct_col_type = "DOUBLE PRECISION" if is_pg else "REAL"
        run_safe(
            conn,
            f"ALTER TABLE users ADD COLUMN previous_class_percentage {pct_col_type}",
            "add users.previous_class_percentage",
        )
        if is_pg:
            run_safe(
                conn,
                """
                UPDATE users
                SET previous_class_percentage = CAST(marksheet_data->>'percentage' AS DOUBLE PRECISION)
                WHERE previous_class_percentage IS NULL
                  AND marksheet_data IS NOT NULL
                  AND marksheet_data->>'percentage' IS NOT NULL
                """,
                "backfill users.previous_class_percentage from marksheet_data",
            )
        else:
            run_safe(
                conn,
                """
                UPDATE users
                SET previous_class_percentage = CAST(json_extract(marksheet_data, '$.percentage') AS REAL)
                WHERE previous_class_percentage IS NULL
                  AND marksheet_data IS NOT NULL
                  AND json_extract(marksheet_data, '$.percentage') IS NOT NULL
                """,
                "backfill users.previous_class_percentage from marksheet_data (sqlite)",
            )

    print("Done.")


if __name__ == "__main__":
    main()
