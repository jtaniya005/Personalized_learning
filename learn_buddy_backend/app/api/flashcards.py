import uuid
from datetime import datetime
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.dependencies.auth_deps import get_current_user, get_current_user_optional
from app.models.user import User
from app.models.learning import FlashcardDeck
from app.services.ai.gemini_service import gemini_mentor_service

router = APIRouter(prefix="/flashcards", tags=["Swipe Flashcards"])


class FlashcardGenerateRequest(BaseModel):
    subject: str
    chapter: str
    card_type: str = "Mixed"  # Formulas | Definitions | Reactions | Mixed
    count: int = 10
    force_refresh: bool = False
    student_class: Optional[int] = None


class FlashcardProgressRequest(BaseModel):
    deck_id: str
    mastered_count: int
    revise_count: int


@router.post("/generate")
async def generate_flashcard_deck(
    payload: FlashcardGenerateRequest,
    current_user: Optional[User] = Depends(get_current_user_optional),
    db: Session = Depends(get_db),
):
    """Generates (or returns cached) flashcards for a Class 10/12 subject & chapter."""
    student_class = (
        (current_user.student_class if current_user and current_user.student_class else None)
        or payload.student_class
        or 10
    )

    if current_user and not payload.force_refresh:
        cached = (
            db.query(FlashcardDeck)
            .filter(
                FlashcardDeck.user_id == current_user.id,
                FlashcardDeck.student_class == student_class,
                FlashcardDeck.subject == payload.subject,
                FlashcardDeck.chapter == payload.chapter,
                FlashcardDeck.card_type == payload.card_type,
            )
            .order_by(FlashcardDeck.created_at.desc())
            .first()
        )
        if cached and cached.cards:
            return {
                "deck_id": cached.id,
                "subject": cached.subject,
                "chapter": cached.chapter,
                "card_type": cached.card_type,
                "student_class": cached.student_class,
                "cards": cached.cards,
                "mastered_count": cached.mastered_count,
                "revise_count": cached.revise_count,
                "cached": True,
            }

    count = max(4, min(15, payload.count))
    cards = await gemini_mentor_service.generate_flashcards(
        subject=payload.subject,
        chapter=payload.chapter,
        student_class=student_class,
        card_type=payload.card_type,
        count=count,
    )

    deck_id = f"fc_{uuid.uuid4().hex[:12]}"
    if current_user:
        deck = FlashcardDeck(
            id=deck_id,
            user_id=current_user.id,
            student_class=student_class,
            subject=payload.subject,
            chapter=payload.chapter,
            card_type=payload.card_type,
            cards=cards,
            mastered_count=0,
            revise_count=0,
            created_at=datetime.utcnow(),
            updated_at=datetime.utcnow(),
        )
        db.add(deck)
        db.commit()

    return {
        "deck_id": deck_id,
        "subject": payload.subject,
        "chapter": payload.chapter,
        "card_type": payload.card_type,
        "student_class": student_class,
        "cards": cards,
        "mastered_count": 0,
        "revise_count": 0,
        "cached": False,
    }


@router.get("/decks")
def list_flashcard_decks(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    decks = (
        db.query(FlashcardDeck)
        .filter(FlashcardDeck.user_id == current_user.id)
        .order_by(FlashcardDeck.updated_at.desc())
        .limit(30)
        .all()
    )
    return {
        "decks": [
            {
                "deck_id": d.id,
                "subject": d.subject,
                "chapter": d.chapter,
                "card_type": d.card_type,
                "total_cards": len(d.cards or []),
                "mastered_count": d.mastered_count,
                "revise_count": d.revise_count,
                "cards": d.cards or [],
                "updated_at": d.updated_at.isoformat() if d.updated_at else "",
            }
            for d in decks
        ]
    }


@router.post("/progress")
def save_flashcard_progress(
    payload: FlashcardProgressRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    deck = (
        db.query(FlashcardDeck)
        .filter(FlashcardDeck.id == payload.deck_id, FlashcardDeck.user_id == current_user.id)
        .first()
    )
    if not deck:
        raise HTTPException(status_code=404, detail="Flashcard deck not found")

    prev_mastered = deck.mastered_count or 0
    new_mastered = max(0, payload.mastered_count)
    deck.mastered_count = new_mastered
    deck.revise_count = max(0, payload.revise_count)
    deck.updated_at = datetime.utcnow()

    newly_mastered = max(0, new_mastered - prev_mastered)
    xp_bonus = min(40, newly_mastered * 3)
    current_user.xp_points = (current_user.xp_points or 0) + xp_bonus
    db.commit()
    db.refresh(deck)

    return {
        "status": "saved",
        "deck_id": deck.id,
        "mastered_count": deck.mastered_count,
        "revise_count": deck.revise_count,
        "xp_earned": xp_bonus,
        "total_xp": current_user.xp_points,
    }
