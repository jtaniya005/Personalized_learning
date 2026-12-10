import asyncio
import os
import sys
import time
import unittest
from types import SimpleNamespace
from unittest.mock import patch

from fastapi import HTTPException
from pydantic import ValidationError
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

BACKEND_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
if BACKEND_DIR not in sys.path:
    sys.path.insert(0, BACKEND_DIR)

os.environ["USE_LOCAL_DB"] = "true"

from app.api.flashcards import FlashcardProgressRequest, save_flashcard_progress  # noqa: E402
from app.api.progress import progress_quiz_leaderboard, progress_summary  # noqa: E402
from app.api.quiz import QuizAnswerItem, QuizSubmitRequest, submit_chapter_quiz  # noqa: E402
from app.api.students import extract_marksheet  # noqa: E402
from app.api.study_material import CURRICULUM_CATALOG, _chapters_for_subject, list_subjects  # noqa: E402
from app.core.security import create_access_token  # noqa: E402
from app.db.database import Base  # noqa: E402
from app.dependencies.auth_deps import get_current_user_optional  # noqa: E402
from app.main import _load_user_for_ws  # noqa: E402
from app.models.learning import FlashcardDeck, QuizAttempt  # noqa: E402
from app.models.user import User  # noqa: E402
from app.schemas.user import RegisterWithOTPRequest, UserRegister  # noqa: E402
from app.services.ai.categorization_service import get_career_recommendations  # noqa: E402
from app.services.ai.gemini_service import gemini_mentor_service  # noqa: E402
from app.services.ai.mentor_graph import _call_specialist_llm  # noqa: E402
from app.services.ocr_service import parse_ocr_text  # noqa: E402


class BugFixRegressionTests(unittest.TestCase):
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

    def tearDown(self):
        self.db.close()
        Base.metadata.drop_all(bind=self.engine)
        self.engine.dispose()

    def test_missing_gemini_credentials_triggers_fallbacks_without_crash(self):
        async def _run_all():
            with (
                patch(
                    "app.services.ai.gemini_service.get_gemini_client",
                    side_effect=ValueError("No API key was provided"),
                ),
                patch(
                    "app.services.ai.mentor_graph.get_gemini_client",
                    side_effect=ValueError("No API key was provided"),
                ),
            ):
                quiz = await gemini_mentor_service.generate_quiz("Science", "Light", 10, 3)
                cards = await gemini_mentor_service.generate_flashcards("Science", "Light", 10)
                sheet = await gemini_mentor_service.generate_cheat_sheet("Science", "Light", 10)
                viva = await gemini_mentor_service.evaluate_viva(
                    "Science", "Ohm's Law", "V is directly proportional to I at constant T", 10
                )
                graph_reply = await _call_specialist_llm(
                    {
                        "user_name": "Aarav",
                        "student_class": 10,
                        "query": "Explain Ohm's law",
                        "language": "hi",
                        "channel": "chat",
                    },
                    intent="doubt",
                )
                return quiz, cards, sheet, viva, graph_reply

        quiz, cards, sheet, viva, graph_reply = asyncio.run(_run_all())
        self.assertGreaterEqual(len(quiz), 3)
        self.assertGreaterEqual(len(cards), 3)
        self.assertIn("key_formulas", sheet)
        self.assertIn("score", viva)
        self.assertTrue(graph_reply)

    def test_ocr_parser_handles_cbse_alphanumeric_grades(self):
        raw = (
            "Mathematics 100 94 A1\n"
            "Physics 100 58 C1\n"
            "English (Core) 100 81 B1\n"
            "Hindi (Course A) 100 76 B2\n"
        )
        parsed = parse_ocr_text(raw)
        by_sub = {m["subject"]: m for m in parsed["marks"]}
        self.assertEqual(by_sub["Mathematics"]["marks_obtained"], 94.0)
        self.assertEqual(by_sub["Physics"]["marks_obtained"], 58.0)
        self.assertEqual(by_sub["English"]["marks_obtained"], 81.0)
        self.assertEqual(by_sub["Hindi"]["marks_obtained"], 76.0)

    def test_deactivated_user_rejected_on_optional_auth_and_ws(self):
        inactive = User(
            id="u-inactive",
            name="Deleted User",
            email="deleted@example.com",
            password_hash="hash",
            is_active=False,
        )
        self.db.add(inactive)
        self.db.commit()

        token = create_access_token({"sub": inactive.id})
        fake_req = SimpleNamespace(headers={"Authorization": f"Bearer {token}"})

        resolved = get_current_user_optional(request=fake_req, db=self.db)
        self.assertIsNone(resolved)

        with patch("app.main.SessionLocal", return_value=self.SessionLocal()):
            ws_user = _load_user_for_ws(user_id=inactive.id, token=token)
        self.assertIsNone(ws_user)

    def test_flashcard_progress_awards_delta_xp_only(self):
        user = User(
            id="u-xp",
            name="Riya",
            email="riya@example.com",
            password_hash="hash",
            xp_points=100,
            is_active=True,
        )
        deck = FlashcardDeck(
            id="deck-1",
            user_id=user.id,
            subject="Physics",
            chapter="Optics",
            card_type="Mixed",
            cards=[],
            mastered_count=0,
            revise_count=0,
        )
        self.db.add_all([user, deck])
        self.db.commit()

        r1 = save_flashcard_progress(
            FlashcardProgressRequest(deck_id="deck-1", mastered_count=2, revise_count=1),
            current_user=user,
            db=self.db,
        )
        self.assertEqual(r1["xp_earned"], 6)
        self.assertEqual(r1["total_xp"], 106)

        # Repeated save at same mastered_count must not farm XP
        r2 = save_flashcard_progress(
            FlashcardProgressRequest(deck_id="deck-1", mastered_count=2, revise_count=2),
            current_user=user,
            db=self.db,
        )
        self.assertEqual(r2["xp_earned"], 0)
        self.assertEqual(r2["total_xp"], 106)

        # Newly mastered 3rd card grants delta (+3 XP)
        r3 = save_flashcard_progress(
            FlashcardProgressRequest(deck_id="deck-1", mastered_count=3, revise_count=2),
            current_user=user,
            db=self.db,
        )
        self.assertEqual(r3["xp_earned"], 3)
        self.assertEqual(r3["total_xp"], 109)

    def test_quiz_timeout_uses_total_questions(self):
        req = QuizSubmitRequest(
            subject="Mathematics",
            chapter="Real Numbers",
            total_questions=5,
            answers=[
                QuizAnswerItem(question="Q1", selected_index=0, correct_index=0),
                QuizAnswerItem(question="Q2", selected_index=1, correct_index=1),
            ],
        )
        res = submit_chapter_quiz(req, current_user=None, db=self.db)
        self.assertEqual(res["total_questions"], 5)
        self.assertEqual(res["correct_answers"], 2)
        self.assertEqual(res["score_percent"], 40.0)
        self.assertTrue(res["needs_revision"])

    def test_password_min_length_enforced(self):
        with self.assertRaises(ValidationError):
            UserRegister(name="A", email="a@example.com", password="123")
        with self.assertRaises(ValidationError):
            RegisterWithOTPRequest(
                name="A", email="a@example.com", password="", otp="123456"
            )

    def test_career_recommendations_does_not_block_on_slow_rag(self):
        def _slow_query(*_args, **_kwargs):
            time.sleep(6)
            return []

        analysis = {"strong_subjects": ["Mathematics", "Science"]}
        start = time.monotonic()
        with patch("app.services.ai.categorization_service.rag_service.query_namespace", side_effect=_slow_query):
            recs = get_career_recommendations(10, "Science (PCM)", analysis)
        elapsed = time.monotonic() - start
        self.assertLess(elapsed, 4.0)
        self.assertGreaterEqual(len(recs), 1)

    def test_ocr_tesseract_allows_missing_name_with_warning_and_rejects_mismatch(self):
        parsed = parse_ocr_text("Candidate's Name  Aarav Sharma\nMathematics 100 91 A1\n")
        self.assertEqual(parsed["detected_name"], "Aarav Sharma")

        class _FakeFile:
            def __init__(self, payload: bytes):
                self.filename = "marksheet.png"
                self.content_type = "image/png"
                self._payload = payload

            async def read(self):
                return self._payload

        user = User(id="u-ocr", name="Aarav Sharma", email="aarav@example.com", student_class=10)
        no_name_result = {
            "is_valid_marksheet": True,
            "detected_name": None,
            "detected_class": 10,
            "marks": [{"subject": "Science", "marks_obtained": 50.0, "total_marks": 60.0}],
            "extractor": "tesseract",
        }
        with patch("app.api.students.extract_marksheet_data", return_value=no_name_result):
            res = asyncio.run(extract_marksheet(file=_FakeFile(b"x" * 200), current_user=user))
        self.assertTrue(res["is_valid"])
        self.assertTrue(res["warnings"])

        mismatch_result = dict(no_name_result, detected_name="Rohan Verma")
        with patch("app.api.students.extract_marksheet_data", return_value=mismatch_result):
            with self.assertRaises(HTTPException) as ctx:
                asyncio.run(extract_marksheet(file=_FakeFile(b"x" * 200), current_user=user))
        self.assertEqual(ctx.exception.status_code, 400)

    def test_every_subject_has_at_least_10_chapters(self):
        for cls_num, subj_map in CURRICULUM_CATALOG.items():
            for subj_name, chapters in subj_map.items():
                self.assertGreaterEqual(
                    len(chapters),
                    10,
                    f"Class {cls_num} {subj_name} should have at least 10 chapters",
                )

        # Custom / elective subject fallback also yields >= 10 chapters
        custom_chaps = _chapters_for_subject(10, "Marathi")
        self.assertGreaterEqual(len(custom_chaps), 10)

        # Endpoint response returns >= 10 chapters for every enrolled subject
        user = User(
            id="u-curr",
            name="Test",
            email="curr@example.com",
            student_class=10,
            subjects=["Mathematics", "Science", "Social Science", "English", "Hindi"],
            is_active=True,
        )
        res = list_subjects(current_user=user, db=self.db)
        for s in res["subjects"]:
            self.assertGreaterEqual(len(s["chapters"]), 10, s["name"])

    def test_class_quiz_leaderboard_ranks_by_quiz_marks_within_same_class(self):
        # 5 Class 10 students + 1 Class 12 student in DB
        u1 = User(id="c10-1", name="Aarav", email="a1@ex.com", student_class=10, is_active=True)
        u2 = User(id="c10-2", name="Riya", email="a2@ex.com", student_class=10, is_active=True)
        u3 = User(id="c10-3", name="Kabir", email="a3@ex.com", student_class=10, is_active=True)
        u4 = User(id="c10-4", name="Meera", email="a4@ex.com", student_class=10, is_active=True)
        u5 = User(id="c10-5", name="Dev", email="a5@ex.com", student_class=10, is_active=True)  # no quiz attempt
        u12 = User(id="c12-1", name="Senior", email="s12@ex.com", student_class=12, is_active=True)
        self.db.add_all([u1, u2, u3, u4, u5, u12])

        # Only 4 of 5 Class 10 students attempted quizzes; Senior is Class 12 (excluded)
        self.db.add_all([
            QuizAttempt(id="q1", user_id="c10-2", subject="Mathematics", chapter="Real Numbers", student_class=10, total_questions=5, correct_answers=5, score_percent=100.0),
            QuizAttempt(id="q2", user_id="c10-1", subject="Mathematics", chapter="Real Numbers", student_class=10, total_questions=5, correct_answers=4, score_percent=80.0),
            QuizAttempt(id="q3", user_id="c10-1", subject="Science", chapter="Light", student_class=10, total_questions=5, correct_answers=4, score_percent=80.0),
            QuizAttempt(id="q4", user_id="c10-3", subject="Mathematics", chapter="Real Numbers", student_class=10, total_questions=5, correct_answers=4, score_percent=80.0),
            QuizAttempt(id="q5", user_id="c10-4", subject="Science", chapter="Light", student_class=10, total_questions=5, correct_answers=2, score_percent=40.0),
            QuizAttempt(id="q6", user_id="c12-1", subject="Physics", chapter="Optics", student_class=12, total_questions=5, correct_answers=5, score_percent=100.0),
        ])
        self.db.commit()

        lb = progress_quiz_leaderboard(current_user=u1, db=self.db)
        self.assertEqual(lb["student_class"], 10)
        self.assertEqual(lb["total_class_students"], 5)
        self.assertEqual(lb["quiz_attempters_count"], 4)
        self.assertEqual(lb["my_rank"], 2)  # Aarav: 80% with 8/10 marks ranks #2 behind Riya (100%) and ahead of Kabir (80%, 4/5)
        self.assertEqual([r["user_id"] for r in lb["leaderboard"]], ["c10-2", "c10-1", "c10-3", "c10-4"])
        self.assertEqual([r["rank"] for r in lb["leaderboard"]], [1, 2, 3, 4])

        # Student in Class 10 who hasn't attempted any quiz has my_rank = None
        lb_no_attempt = progress_quiz_leaderboard(current_user=u5, db=self.db)
        self.assertIsNone(lb_no_attempt["my_rank"])

        # Summary also carries class_rank
        summary = progress_summary(current_user=u1, db=self.db)
        self.assertEqual(summary["class_rank"], 2)
        self.assertEqual(summary["total_class_students"], 5)


if __name__ == "__main__":
    unittest.main()
