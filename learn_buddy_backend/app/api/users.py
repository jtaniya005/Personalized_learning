from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.dependencies.auth_deps import get_current_user
from app.models.user import User
from app.schemas.user import UserOut, UserProfileUpdate, UserSettingsUpdate
from app.services.ai.categorization_service import get_category_for_percentage

router = APIRouter(tags=["User"])


@router.get("/user/profile", response_model=UserOut)
@router.get("/users/me", response_model=UserOut)
def get_profile(current_user: User = Depends(get_current_user)):
    return current_user


@router.put("/user/profile", response_model=UserOut)
def update_profile(
    payload: UserProfileUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    updates = payload.dict(exclude_unset=True)
    for field, value in updates.items():
        setattr(current_user, field, value)
    if (
        updates.get("previous_class_percentage") is not None
        and not current_user.performance_category
    ):
        current_user.performance_category = get_category_for_percentage(
            float(updates["previous_class_percentage"])
        )["id"]
    db.commit()
    db.refresh(current_user)
    return current_user


@router.put("/user/settings", response_model=UserOut)
@router.put("/users/me", response_model=UserOut)
def update_settings(
    payload: UserSettingsUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    for field, value in payload.dict(exclude_unset=True).items():
        setattr(current_user, field, value)
    db.commit()
    db.refresh(current_user)
    return current_user


@router.delete("/user/account", status_code=204)
def delete_account(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    current_user.is_active = False
    db.commit()
