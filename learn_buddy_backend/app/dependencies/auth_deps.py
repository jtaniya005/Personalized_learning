from fastapi import Depends, HTTPException, status, Request
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from typing import Optional, Dict, Any
from sqlalchemy.orm import Session

try:
    import firebase_admin
    from firebase_admin import auth as fb_auth
except ImportError:
    firebase_admin = None
    fb_auth = None

try:
    from google.oauth2 import id_token as google_id_token
    from google.auth.transport import requests as google_requests
except ImportError:
    google_id_token = None
    google_requests = None

from app.core.config import settings
from app.db.database import get_db
from app.models.user import User
from app.core.security import decode_access_token

security = HTTPBearer(auto_error=False)
_google_req = google_requests.Request() if google_requests is not None else None


def _verify_firebase_token(token: str) -> Dict[str, Any]:
    """
    Cryptographically verifies a Firebase ID token:
    1. Uses firebase_admin.auth.verify_id_token if Firebase Admin SDK was initialized with a service account.
    2. Otherwise verifies directly against Google's official public x509 Firebase certs via google.oauth2.id_token
       (requires only FIREBASE_PROJECT_ID — no service account JSON needed).
    """
    if firebase_admin is not None and fb_auth is not None and getattr(firebase_admin, "_apps", None):
        return fb_auth.verify_id_token(token)

    if google_id_token is not None and _google_req is not None:
        return google_id_token.verify_firebase_token(
            token,
            _google_req,
            audience=settings.FIREBASE_PROJECT_ID,
        )

    raise RuntimeError("No Firebase token verifier available on server.")


def _find_or_provision_firebase_user(decoded_token: Dict[str, Any], db: Session) -> User:
    user_id = decoded_token.get("uid") or decoded_token.get("user_id") or decoded_token.get("sub")
    if not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid token claims: user id missing.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    email = decoded_token.get("email")
    email_norm = email.strip().lower() if isinstance(email, str) and email.strip() else None
    phone = decoded_token.get("phone_number")
    name = decoded_token.get("name") or (email_norm.split("@")[0].title() if email_norm else "Student")

    # Match by Firebase UID first, then fallback to normalized email to avoid duplicate user records
    user = db.query(User).filter(User.id == user_id).first()
    if not user and email_norm:
        user = db.query(User).filter(User.email == email_norm).first()

    if not user:
        user = User(id=user_id, email=email_norm, phone=phone, name=name)
        db.add(user)
        db.commit()
        db.refresh(user)
    else:
        changed = False
        if email_norm and not user.email:
            user.email = email_norm
            changed = True
        if phone and user.phone != phone:
            user.phone = phone
            changed = True
        if changed:
            db.commit()
            db.refresh(user)

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Unauthorized access.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return user


def get_current_user(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(security),
    db: Session = Depends(get_db),
) -> User:
    if not credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing Authorization header",
            headers={"WWW-Authenticate": "Bearer"},
        )
    token = credentials.credentials

    # 1. Try custom HS256 JWT first
    jwt_payload = decode_access_token(token)
    if jwt_payload and "sub" in jwt_payload:
        user_id = jwt_payload["sub"]
        user = db.query(User).filter(User.id == user_id).first()
        if user and user.is_active:
            return user
        if user and not user.is_active:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="User account is deactivated.",
                headers={"WWW-Authenticate": "Bearer"},
            )

    # 2. Verify Firebase ID Token (Admin SDK or Google public-key OIDC fallback)
    try:
        decoded_token = _verify_firebase_token(token)
        return _find_or_provision_firebase_user(decoded_token, db)
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Could not validate credentials: {str(e)}",
            headers={"WWW-Authenticate": "Bearer"},
        )


def get_current_user_optional(
    request: Request,
    db: Session = Depends(get_db),
) -> Optional[User]:
    auth_header = request.headers.get("Authorization")
    if not auth_header or not auth_header.startswith("Bearer "):
        return None
    token = auth_header.split(" ", 1)[1].strip()
    if not token:
        return None

    # Try custom JWT
    jwt_payload = decode_access_token(token)
    if jwt_payload and "sub" in jwt_payload:
        user = db.query(User).filter(User.id == jwt_payload["sub"]).first()
        return user if user and user.is_active else None

    # Try Firebase ID token
    try:
        decoded_token = _verify_firebase_token(token)
        return _find_or_provision_firebase_user(decoded_token, db)
    except Exception:
        return None
