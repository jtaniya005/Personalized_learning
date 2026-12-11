import os
import sys
import unittest
from unittest.mock import patch

from fastapi import FastAPI, HTTPException
from fastapi.security import HTTPAuthorizationCredentials
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

BACKEND_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
if BACKEND_DIR not in sys.path:
    sys.path.insert(0, BACKEND_DIR)

# Force local SQLite before importing app modules that initialize database.py
os.environ["USE_LOCAL_DB"] = "true"

from app.api.auth import google_login, login, register, router as auth_router  # noqa: E402
from app.core.config import _load_google_client_ids, settings  # noqa: E402
from app.core.security import decode_access_token  # noqa: E402
from app.db.database import Base  # noqa: E402
from app.dependencies.auth_deps import get_current_user  # noqa: E402
from app.models.user import User  # noqa: E402
from app.schemas.user import GoogleAuthRequest, UserLogin, UserRegister  # noqa: E402


class GoogleAuthTests(unittest.TestCase):
    def setUp(self):
        self.engine = create_engine(
            "sqlite:///:memory:",
            connect_args={"check_same_thread": False},
            poolclass=StaticPool,
        )
        Base.metadata.create_all(bind=self.engine)
        self.SessionLocal = sessionmaker(
            autocommit=False, autoflush=False, bind=self.engine
        )
        self.db = self.SessionLocal()

        self._orig_client_ids = list(settings.GOOGLE_CLIENT_IDS)
        settings.GOOGLE_CLIENT_IDS = ["test-web-client-id.apps.googleusercontent.com"]

    def tearDown(self):
        self.db.close()
        settings.GOOGLE_CLIENT_IDS = self._orig_client_ids
        Base.metadata.drop_all(bind=self.engine)
        self.engine.dispose()

    def test_route_registered_in_fastapi_openapi(self):
        app = FastAPI()
        app.include_router(auth_router, prefix=settings.API_V1_STR)
        schema = app.openapi()
        self.assertIn("/api/v1/auth/google", schema["paths"])
        self.assertIn("post", schema["paths"]["/api/v1/auth/google"])
        self.assertIn("/api/v1/auth/login", schema["paths"])
        self.assertIn("/api/v1/auth/register", schema["paths"])

    def test_existing_register_and_login_still_work(self):
        reg_data = register(
            UserRegister(
                name="Aarav Sharma",
                email="aarav@example.com",
                password="secret-password",
                student_class=12,
                board="CBSE",
            ),
            db=self.db,
        )
        self.assertEqual(reg_data.token_type, "bearer")
        self.assertTrue(reg_data.is_new_user)
        self.assertEqual(reg_data.user.email, "aarav@example.com")

        login_data = login(
            UserLogin(email="aarav@example.com", password="secret-password"),
            db=self.db,
        )
        self.assertFalse(login_data.is_new_user)

        authed_user = get_current_user(
            credentials=HTTPAuthorizationCredentials(
                scheme="Bearer", credentials=login_data.access_token
            ),
            db=self.db,
        )
        self.assertEqual(authed_user.id, reg_data.user.id)

    def test_google_login_requires_server_client_id_config(self):
        settings.GOOGLE_CLIENT_IDS = []
        with self.assertRaises(HTTPException) as ctx:
            google_login(GoogleAuthRequest(id_token="dummy-token"), db=self.db)
        self.assertEqual(ctx.exception.status_code, 503)

    def test_google_login_requires_token_payload(self):
        with self.assertRaises(HTTPException) as ctx:
            google_login(GoogleAuthRequest(), db=self.db)
        self.assertEqual(ctx.exception.status_code, 400)

    @patch("app.api.auth.google_id_token.verify_oauth2_token")
    def test_google_login_rejects_invalid_token(self, mock_verify):
        mock_verify.side_effect = ValueError("Invalid token")
        with self.assertRaises(HTTPException) as ctx:
            google_login(GoogleAuthRequest(id_token="bad-token"), db=self.db)
        self.assertEqual(ctx.exception.status_code, 401)
        mock_verify.assert_called_once()

    @patch("app.api.auth.google_id_token.verify_oauth2_token")
    def test_google_login_rejects_unverified_email(self, mock_verify):
        mock_verify.return_value = {
            "sub": "google-sub-999",
            "email": "unverified@example.com",
            "email_verified": False,
            "name": "Unverified Student",
        }
        with self.assertRaises(HTTPException) as ctx:
            google_login(
                GoogleAuthRequest(id_token="valid-sig-unverified-email"), db=self.db
            )
        self.assertEqual(ctx.exception.status_code, 401)

    @patch("app.api.auth.google_id_token.verify_oauth2_token")
    def test_google_login_creates_new_user_and_returns_valid_jwt(self, mock_verify):
        mock_verify.return_value = {
            "sub": "google-sub-123",
            "email": "Priya.Verma@Example.com",
            "email_verified": True,
            "name": "Priya Verma",
            "picture": "https://example.com/avatar.png",
        }

        data = google_login(
            GoogleAuthRequest(id_token="valid-google-id-token"), db=self.db
        )
        self.assertEqual(data.token_type, "bearer")
        self.assertTrue(data.is_new_user)
        self.assertEqual(data.user.email, "priya.verma@example.com")
        self.assertEqual(data.user.name, "Priya Verma")
        self.assertEqual(data.user.profile_photo, "https://example.com/avatar.png")
        self.assertTrue(data.user.id.startswith("usr_"))

        claims = decode_access_token(data.access_token)
        self.assertIsNotNone(claims)
        self.assertEqual(claims["sub"], data.user.id)
        self.assertEqual(claims["email"], "priya.verma@example.com")

        # Subsequent login should reuse the exact same user and return is_new_user=False
        data2 = google_login(
            GoogleAuthRequest(id_token="valid-google-id-token"), db=self.db
        )
        self.assertFalse(data2.is_new_user)
        self.assertEqual(data2.user.id, data.user.id)

        # JWT authorizes protected endpoints via get_current_user
        authed = get_current_user(
            credentials=HTTPAuthorizationCredentials(
                scheme="Bearer", credentials=data.access_token
            ),
            db=self.db,
        )
        self.assertEqual(authed.id, data.user.id)

        # Password login for Google-only account returns clear 401
        with self.assertRaises(HTTPException) as pw_ctx:
            login(
                UserLogin(email="priya.verma@example.com", password="anything"),
                db=self.db,
            )
        self.assertEqual(pw_ctx.exception.status_code, 401)
        self.assertIn("Google Sign-In", pw_ctx.exception.detail)

    @patch("app.api.auth.google_id_token.verify_oauth2_token")
    def test_google_login_links_existing_email_user(self, mock_verify):
        reg_data = register(
            UserRegister(
                name="Rohan Das",
                email="rohan@example.com",
                password="my-password",
                student_class=12,
                board="ICSE",
            ),
            db=self.db,
        )
        existing_id = reg_data.user.id

        mock_verify.return_value = {
            "sub": "google-sub-rohan",
            "email": "rohan@example.com",
            "email_verified": True,
            "name": "Rohan Das",
            "picture": "https://example.com/rohan.png",
        }
        g_data = google_login(
            GoogleAuthRequest(id_token="valid-google-token"), db=self.db
        )
        self.assertFalse(g_data.is_new_user)
        self.assertEqual(g_data.user.id, existing_id)
        self.assertEqual(g_data.user.board, "ICSE")

        # Existing password login continues to work seamlessly
        pw_data = login(
            UserLogin(email="rohan@example.com", password="my-password"),
            db=self.db,
        )
        self.assertEqual(pw_data.user.id, existing_id)

    @patch("app.api.auth.google_id_token.verify_oauth2_token")
    def test_google_login_rejects_deactivated_user(self, mock_verify):
        self.db.add(
            User(
                id="usr_deactivated",
                name="Blocked Student",
                email="blocked@example.com",
                google_id="google-sub-blocked",
                auth_provider="google",
                is_active=False,
            )
        )
        self.db.commit()

        mock_verify.return_value = {
            "sub": "google-sub-blocked",
            "email": "blocked@example.com",
            "email_verified": True,
        }
        with self.assertRaises(HTTPException) as ctx:
            google_login(GoogleAuthRequest(id_token="valid-token"), db=self.db)
        self.assertEqual(ctx.exception.status_code, 403)

    @patch("app.api.auth._verify_firebase_token")
    def test_google_login_accepts_firebase_id_token(self, mock_fb_verify):
        settings.GOOGLE_CLIENT_IDS = []
        mock_fb_verify.return_value = {
            "uid": "firebase-uid-123",
            "email": "ananya@example.com",
            "email_verified": True,
            "name": "Ananya Roy",
            "picture": "https://example.com/ananya.png",
            "firebase": {
                "identities": {
                    "google.com": ["google-sub-ananya"],
                }
            },
        }
        data = google_login(
            GoogleAuthRequest(firebase_id_token="valid-firebase-id-token"),
            db=self.db,
        )
        self.assertTrue(data.is_new_user)
        self.assertEqual(data.user.email, "ananya@example.com")
        self.assertEqual(data.user.name, "Ananya Roy")
        mock_fb_verify.assert_called_once_with("valid-firebase-id-token")

    def test_load_google_client_ids_falls_back_to_defaults_when_unset(self):
        with patch.dict(os.environ, {"GOOGLE_CLIENT_ID": "", "GOOGLE_CLIENT_IDS": ""}, clear=False):
            cids = _load_google_client_ids()
        self.assertIn(
            "636718829223-uk3qjut3h15vlblimfh6tq6r5m64glqq.apps.googleusercontent.com",
            cids,
        )
        self.assertIn(
            "580620131552-f5c620d1bmu992mvsnovj135l9vdhts3.apps.googleusercontent.com",
            cids,
        )
        self.assertIn(
            "636718829223-phrv9pkjdpjo7arr0oppvg7h1m5jh9n4.apps.googleusercontent.com",
            cids,
        )
        self.assertIn(
            "636718829223-os031t1uf9mbb9e8ie8qjmtg0nf5telt.apps.googleusercontent.com",
            cids,
        )

    def test_load_google_client_ids_uses_env_overrides(self):
        with patch.dict(
            os.environ,
            {
                "GOOGLE_CLIENT_ID": "custom-1.apps.googleusercontent.com",
                "GOOGLE_CLIENT_IDS": "custom-1.apps.googleusercontent.com, custom-2.apps.googleusercontent.com",
            },
            clear=False,
        ):
            cids = _load_google_client_ids()
        self.assertEqual(
            cids,
            [
                "custom-1.apps.googleusercontent.com",
                "custom-2.apps.googleusercontent.com",
            ],
        )


if __name__ == "__main__":
    unittest.main()
