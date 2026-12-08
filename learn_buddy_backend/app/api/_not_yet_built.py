"""
Notifications endpoints (formerly stubbed in _not_yet_built.py).
Study Material, Progress & Analytics, and Career Guidance have been moved
into dedicated production modules:
  - app/api/study_material.py
  - app/api/progress.py
  - app/api/careers.py
  - app/api/quiz.py
  - app/api/flashcards.py
  - app/api/revision.py
  - app/api/viva.py
"""
from typing import Optional
from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.dependencies.auth_deps import get_current_user
from app.models.user import User

router = APIRouter(prefix="/notifications", tags=["Notifications"])


class DeviceRegisterRequest(BaseModel):
    fcm_token: str
    platform: str = "android"


class NotificationPrefsRequest(BaseModel):
    daily_reminder_on: Optional[bool] = None
    reminder_time: Optional[str] = None
    streak_alert_on: Optional[bool] = None


@router.post("/register-device")
def register_device(
    payload: DeviceRegisterRequest,
    current_user: User = Depends(get_current_user),
):
    return {
        "status": "registered",
        "user_id": current_user.id,
        "platform": payload.platform,
    }


@router.put("/preferences")
def update_notification_prefs(
    payload: NotificationPrefsRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    for field, value in payload.dict(exclude_unset=True).items():
        setattr(current_user, field, value)
    db.commit()
    db.refresh(current_user)
    return {
        "status": "updated",
        "daily_reminder_on": current_user.daily_reminder_on,
        "reminder_time": current_user.reminder_time,
        "streak_alert_on": current_user.streak_alert_on,
    }
