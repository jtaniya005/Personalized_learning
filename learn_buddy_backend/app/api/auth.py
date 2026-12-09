import uuid
from typing import Any, Dict

import httpx
from fastapi import APIRouter, Depends, HTTPException, status
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token as google_id_token
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.security import hash_password, verify_password, create_access_token
from app.db.database import get_db
from app.dependencies.auth_deps import _verify_firebase_token, get_current_user
from app.models.user import User
from app.schemas.user import (
    GoogleAuthRequest,
    TokenResponse,
    UserDetailsUpdate,
    UserLogin,
    UserOut,
    UserRegister,
)

router = APIRouter(prefix="/auth", tags=["Auth"])
_google_request = google_requests.Request()


def _build_token_response(user: User, is_new_user: bool = False) -> TokenResponse:
    """Issue a Learn Buddy JWT and return the standard TokenResponse payload."""
    access_token = create_access_token(data={"sub": user.id, "email": user.email})
    return TokenResponse(
        access_token=access_token,
        token_type="bearer",
        user=UserOut.from_orm(user),
        is_new_user=is_new_user,
    )


def _is_truthy_claim(value: Any) -> bool:
    if isinstance(value, bool):
        return value
    if isinstance(value, str):
        return value.strip().lower() == "true"
    return False


def _verify_google_id_token(token: str) -> Dict[str, Any]:
    """Verify a Google OAuth 2.0 ID token and return its claims."""
    try:
        idinfo = google_id_token.verify_oauth2_token(
            token,
            _google_request,
            audience=settings.GOOGLE_CLIENT_IDS,
        )
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired Google ID token.",
        ) from exc

    if not _is_truthy_claim(idinfo.get("email_verified")):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Google account email is not verified.",
        )
    return dict(idinfo)


def _verify_google_access_token(token: str) -> Dict[str, Any]:
    """Verify a Google OAuth 2.0 access token (used as Web fallback when no ID token is returned)."""
    try:
        info_resp = httpx.get(
            "https://www.googleapis.com/oauth2/v3/tokeninfo",
            params={"access_token": token},
            timeout=5.0,
        )
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Could not verify Google access token.",
        ) from exc

    if info_resp.status_code != 200:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired Google access token.",
        )

    tokeninfo = info_resp.json()
    audience = tokeninfo.get("aud") or tokeninfo.get("azp")
    if audience not in settings.GOOGLE_CLIENT_IDS:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Google token audience does not match this application.",
        )
    if not _is_truthy_claim(tokeninfo.get("email_verified")):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Google account email is not verified.",
        )

    profile: Dict[str, Any] = dict(tokeninfo)
    try:
        user_resp = httpx.get(
            "https://www.googleapis.com/oauth2/v3/userinfo",
            headers={"Authorization": f"Bearer {token}"},
            timeout=5.0,
        )
        if user_resp.status_code == 200:
            profile.update(user_resp.json())
    except Exception:
        pass
    return profile


def _verify_firebase_google_token(token: str) -> Dict[str, Any]:
    """Verify a Firebase ID token issued after Google popup/federated sign-in."""
    try:
        claims = dict(_verify_firebase_token(token))
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired Firebase Google token.",
        ) from exc

    if not _is_truthy_claim(claims.get("email_verified")):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Google account email is not verified.",
        )

    google_identities = (
        claims.get("firebase", {}).get("identities", {}).get("google.com")
        if isinstance(claims.get("firebase"), dict)
        else None
    )
    google_sub = (
        str(google_identities[0]).strip()
        if isinstance(google_identities, list) and google_identities
        else str(claims.get("sub") or claims.get("uid") or "").strip()
    )
    if google_sub:
        claims["sub"] = google_sub
    return claims


@router.post("/register", response_model=TokenResponse, status_code=status.HTTP_201_CREATED)
def register(payload: UserRegister, db: Session = Depends(get_db)):
    """Register a new student with unique ID, credentials, and academic profile."""
    # Check if email is already taken
    existing = db.query(User).filter(User.email == payload.email.lower()).first()
    if existing:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="A student with this email address already exists. Please login instead."
        )

    # Generate unique user id
    user_id = f"usr_{uuid.uuid4().hex[:12]}"
    pwd_hash = hash_password(payload.password)

    new_user = User(
        id=user_id,
        name=payload.name,
        email=payload.email.lower(),
        password_hash=pwd_hash,
        auth_provider="email",
        student_class=payload.student_class,
        school=payload.school,
        board=payload.board,
        stream=payload.stream,
        subjects=payload.subjects or [],
        weak_subjects=[],
        strong_subjects=[],
        marksheet_data={},
        study_plan={},
        career_recommendations=[]
    )

    db.add(new_user)
    db.commit()
    db.refresh(new_user)

    return _build_token_response(new_user, is_new_user=True)


@router.post("/login", response_model=TokenResponse)
def login(payload: UserLogin, db: Session = Depends(get_db)):
    """Login with registered email and password."""
    user = db.query(User).filter(User.email == payload.email.lower()).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password. Please check your credentials."
        )

    if not user.password_hash:
        if user.google_id:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="This account uses Google Sign-In. Please continue with Google."
            )
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password. Please check your credentials."
        )

    if not verify_password(payload.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password. Please check your credentials."
        )

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Your account has been deactivated."
        )

    return _build_token_response(user, is_new_user=False)


@router.post("/google", response_model=TokenResponse)
def google_login(payload: GoogleAuthRequest, db: Session = Depends(get_db)):
    """Verify a Google OAuth 2.0 ID/access token or Firebase Google ID token and issue a Learn Buddy JWT."""
    raw_id_token = (payload.id_token or "").strip()
    raw_access_token = (payload.access_token or "").strip()
    raw_firebase_token = (payload.firebase_id_token or "").strip()

    if raw_id_token:
        if not settings.GOOGLE_CLIENT_IDS:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Google Sign-In is not configured on the server (missing GOOGLE_CLIENT_ID).",
            )
        claims = _verify_google_id_token(raw_id_token)
    elif raw_access_token:
        if not settings.GOOGLE_CLIENT_IDS:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Google Sign-In is not configured on the server (missing GOOGLE_CLIENT_ID).",
            )
        claims = _verify_google_access_token(raw_access_token)
    elif raw_firebase_token:
        claims = _verify_firebase_google_token(raw_firebase_token)
    else:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Google ID token is required.",
        )

    google_sub = str(claims.get("sub") or "").strip()
    raw_email = claims.get("email")
    email_norm = raw_email.strip().lower() if isinstance(raw_email, str) and raw_email.strip() else ""
    if not google_sub or not email_norm:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Google token is missing required account identity claims.",
        )

    display_name = (claims.get("name") or "").strip() or email_norm.split("@")[0].title()
    picture = (claims.get("picture") or "").strip() or None

    user = db.query(User).filter(User.google_id == google_sub).first()
    if not user:
        user = db.query(User).filter(User.email == email_norm).first()

    is_new_user = False
    if user:
        if not user.is_active:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Your account has been deactivated.",
            )
        changed = False
        if not user.google_id:
            user.google_id = google_sub
            changed = True
        if not user.profile_photo and picture:
            user.profile_photo = picture
            changed = True
        if (not user.name or user.name == "Student") and display_name:
            user.name = display_name
            changed = True
        if changed:
            db.commit()
            db.refresh(user)
    else:
        user_id = f"usr_{uuid.uuid4().hex[:12]}"
        user = User(
            id=user_id,
            name=display_name,
            email=email_norm,
            google_id=google_sub,
            auth_provider="google",
            password_hash=None,
            profile_photo=picture,
            student_class=10,
            subjects=[],
            weak_subjects=[],
            strong_subjects=[],
            marksheet_data={},
            marksheet_history=[],
            study_plan={},
            career_recommendations=[],
        )
        db.add(user)
        db.commit()
        db.refresh(user)
        is_new_user = True

    return _build_token_response(user, is_new_user=is_new_user)

@router.put("/details", response_model=UserOut)
def update_student_details(
    payload: UserDetailsUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """Update student onboarding details: name, class, school, board, stream, subjects."""
    for field, value in payload.dict(exclude_unset=True).items():
        if value is not None:
            setattr(current_user, field, value)

    db.commit()
    db.refresh(current_user)
    return current_user

@router.get("/me", response_model=UserOut)
def get_current_user_profile(current_user: User = Depends(get_current_user)):
    """Get current authenticated user info."""
    return current_user
