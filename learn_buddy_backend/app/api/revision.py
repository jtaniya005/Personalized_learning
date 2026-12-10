import uuid
from datetime import datetime
from typing import Optional
from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.dependencies.auth_deps import get_current_user, get_current_user_optional
from app.models.user import User
from app.models.learning import SavedCheatSheet
from app.services.ai.gemini_service import gemini_mentor_service

router = APIRouter(prefix="/revision", tags=["1-Tap Revision Cheat Sheet"])


class CheatSheetRequest(BaseModel):
    subject: str
    chapter: str
    force_refresh: bool = False
    student_class: Optional[int] = None


@router.post("/cheat-sheet")
async def create_or_get_cheat_sheet(
    payload: CheatSheetRequest,
    current_user: Optional[User] = Depends(get_current_user_optional),
    db: Session = Depends(get_db),
):
    """Generates & saves a 1-page exam revision cheat sheet for any Class 10/12 chapter."""
    student_class = (
        (current_user.student_class if current_user and current_user.student_class else None)
        or payload.student_class
        or 10
    )

    if current_user and not payload.force_refresh:
        existing = (
            db.query(SavedCheatSheet)
            .filter(
                SavedCheatSheet.user_id == current_user.id,
                SavedCheatSheet.student_class == student_class,
                SavedCheatSheet.subject == payload.subject,
                SavedCheatSheet.chapter == payload.chapter,
            )
            .order_by(SavedCheatSheet.created_at.desc())
            .first()
        )
        if existing and existing.content:
            return {
                "id": existing.id,
                "subject": existing.subject,
                "chapter": existing.chapter,
                "student_class": existing.student_class,
                "cheat_sheet": existing.content,
                "cached": True,
            }

    content = await gemini_mentor_service.generate_cheat_sheet(
        subject=payload.subject,
        chapter=payload.chapter,
        student_class=student_class,
    )

    sheet_id = f"cs_{uuid.uuid4().hex[:12]}"
    if current_user:
        sheet = SavedCheatSheet(
            id=sheet_id,
            user_id=current_user.id,
            student_class=student_class,
            subject=payload.subject,
            chapter=payload.chapter,
            title=content.get("title", f"{payload.subject} — {payload.chapter}"),
            content=content,
            created_at=datetime.utcnow(),
        )
        db.add(sheet)
        current_user.xp_points = (current_user.xp_points or 0) + 15
        db.commit()

    return {
        "id": sheet_id,
        "subject": payload.subject,
        "chapter": payload.chapter,
        "student_class": student_class,
        "cheat_sheet": content,
        "cached": False,
    }


@router.get("/saved")
def list_saved_cheat_sheets(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rows = (
        db.query(SavedCheatSheet)
        .filter(SavedCheatSheet.user_id == current_user.id)
        .order_by(SavedCheatSheet.created_at.desc())
        .limit(30)
        .all()
    )
    return {
        "cheat_sheets": [
            {
                "id": r.id,
                "subject": r.subject,
                "chapter": r.chapter,
                "student_class": r.student_class,
                "title": r.title,
                "cheat_sheet": r.content,
                "created_at": r.created_at.isoformat() if r.created_at else "",
            }
            for r in rows
        ]
    }
