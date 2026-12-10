from datetime import datetime
from fastapi import APIRouter, File, UploadFile, HTTPException, Depends, status
from sqlalchemy.orm import Session
from typing import Dict, Any, List
import difflib
import re

from app.services.ocr_service import extract_marksheet_data, KNOWN_SUBJECTS
from app.dependencies.auth_deps import get_current_user
from app.db.database import get_db
from app.models.user import User
from app.schemas.user import MarksheetSaveRequest, UserOut
from app.services.ai.categorization_service import (
    analyze_student_marks,
    generate_study_plan,
    get_career_recommendations,
    build_category_system_prompt
)

router = APIRouter(prefix="/students", tags=["Students"])

def get_expected_subjects(student_class: int) -> list[str]:
    return KNOWN_SUBJECTS

_NAME_HONORIFICS = {"mr", "ms", "mrs", "miss", "master", "shri", "smt", "kumari", "km", "dr"}


def _normalize_name_tokens(name: str) -> tuple[str, list[str]]:
    cleaned = re.sub(r"[^a-zA-Z\s]", " ", (name or "").lower())
    tokens = [t for t in cleaned.split() if t and t not in _NAME_HONORIFICS]
    return " ".join(tokens), tokens


def verify_student_name_match(detected_name: str | None, profile_name: str | None) -> bool:
    """
    Strictly verifies whether the marksheet's printed student name matches the user's profile name.
    Allows minor OCR typos and middle-name differences (e.g. 'Amit Sharma' vs 'Amit Kumar Sharma'),
    while rejecting marksheets belonging to a different student.
    """
    prof_full, prof_tokens = _normalize_name_tokens(profile_name or "")
    det_full, det_tokens = _normalize_name_tokens(detected_name or "")
    if not prof_tokens or not det_tokens:
        return False

    # 1. Overall similarity check
    if difflib.SequenceMatcher(None, prof_full, det_full).ratio() >= 0.72:
        return True

    # Helper: does token a closely match any token in list b?
    def _token_in(tok: str, pool: list[str]) -> bool:
        return any(difflib.SequenceMatcher(None, tok, cand).ratio() >= 0.80 for cand in pool)

    # 2. All profile tokens appear in marksheet name (handles middle names on board marksheets)
    if all(_token_in(t, det_tokens) for t in prof_tokens):
        return True

    # 3. All marksheet tokens appear in profile name
    if all(_token_in(t, prof_tokens) for t in det_tokens):
        return True

    return False


@router.post("/me/marksheet/extract")
async def extract_marksheet(
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user)
):
    """
    Extracts marksheet data with strict verification:
    - Verifies the uploaded image/PDF is a genuine academic marksheet.
    - Verifies the student name on the marksheet matches the logged-in user's profile name.
    - Verifies valid subject-wise marks are extracted.
    - Rejects invalid classes (< 9) or someone else's marksheet with clear English errors.
    """
    print(f"Extracting marksheet: {file.filename}, type: {file.content_type}")
    contents = await file.read()
    if not contents or len(contents) < 100:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="The uploaded file is empty or corrupted. Please upload a valid marksheet image or PDF."
        )

    try:
        result = extract_marksheet_data(contents, file.filename or "marksheet.jpg", file.content_type or "")
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Could not read the uploaded marksheet: {str(e)}"
        )

    detected_class = result.get("detected_class")
    marks = result.get("marks", [])

    # 1. Strict subject-wise marks validation
    if not marks:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Could not extract subject-wise marks from this file. Please upload a clear photo or PDF of your valid marksheet."
        )

    # 2. Validation: Marksheet must be Class 9/10/11/12 (reject below Class 9)
    if detected_class is not None and detected_class < 9:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Invalid marksheet: Detected Class {detected_class}. Only Class 9th, 10th, 11th, or 12th marksheets are supported. Please upload the correct marksheet."
        )

    # 3. Student Name Verification against user's profile name
    detected_name = (result.get("detected_name") or "").strip()
    profile_name = (current_user.name or "").strip()
    warnings = []
    if profile_name and profile_name.lower() != "student":
        if not detected_name:
            if result.get("extractor") == "gemini_vision":
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Student name could not be verified on this marksheet. Please upload a clearer photo or PDF showing your full name and subject-wise marks."
                )
            warnings.append(
                "Could not auto-detect your printed name with offline OCR; please review the extracted marks carefully."
            )
        elif not verify_student_name_match(detected_name, profile_name):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Name mismatch: This marksheet belongs to '{detected_name}', which does not match your profile name '{profile_name}'. Please upload your own valid marksheet."
            )

    # Class compatibility soft warning
    if detected_class is not None:
        expected_prev = 9 if current_user.student_class == 10 else 11
        valid_classes = [9, 10] if current_user.student_class == 10 else [10, 11, 12]
        if detected_class not in valid_classes:
            warnings.append(
                f"Marksheet indicates Class {detected_class}, whereas for Class {current_user.student_class} we usually expect Class {expected_prev} or board results."
            )

    result["warnings"] = warnings
    result["is_valid"] = True
    return result

@router.post("/me/marksheet/save")
def save_marksheet(
    payload: MarksheetSaveRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """
    Saves confirmed/edited marksheet data, computes the 6-tier performance categorization,
    generates personalized study plan, and queries Pinecone for grounded career paths.
    """
    raw_marks = [m.dict() for m in payload.marks]
    if not raw_marks:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Please provide at least one subject with marks."
        )

    # Run 6-Tier Categorization Engine
    analysis = analyze_student_marks(raw_marks, payload.percentage)

    # Generate Personalized Study Plan
    study_plan = generate_study_plan(
        student_name=current_user.name,
        student_class=current_user.student_class,
        stream=current_user.stream or "",
        analysis=analysis
    )

    # Fetch Grounded Career Recommendations from Pinecone
    career_recs = get_career_recommendations(
        student_class=current_user.student_class,
        stream=current_user.stream or "",
        analysis=analysis
    )

    # Persist in DB + append historical snapshot for Term 1 vs Term 2 comparison
    snapshot = {
        "term_label": payload.term_label or f"Upload #{len(current_user.marksheet_history or []) + 1}",
        "uploaded_at": datetime.utcnow().isoformat(),
        "percentage": analysis["overall_percentage"],
        "category_id": analysis["overall_category"]["id"],
        "category_title": analysis["overall_category"]["title"],
        "marks": analysis["subject_details"],
        "detected_class": payload.detected_class,
        "detected_name": payload.detected_name,
    }
    history = list(current_user.marksheet_history or [])
    history.append(snapshot)

    current_user.marksheet_data = {
        "percentage": analysis["overall_percentage"],
        "marks": analysis["subject_details"],
        "detected_class": payload.detected_class,
        "detected_name": payload.detected_name,
    }
    current_user.previous_class_percentage = analysis["overall_percentage"]
    current_user.marksheet_history = history
    current_user.performance_category = analysis["overall_category"]["id"]
    current_user.weak_subjects = analysis["weak_subjects"]
    current_user.strong_subjects = analysis["strong_subjects"]
    current_user.study_plan = study_plan
    current_user.career_recommendations = career_recs

    # Keep user's enrolled subjects synced with manually entered / confirmed marksheet subjects
    saved_subjects = [
        item["subject"].strip()
        for item in analysis["subject_details"]
        if item.get("subject") and str(item["subject"]).strip()
    ]
    if saved_subjects:
        merged_subjects = list(dict.fromkeys(saved_subjects + list(current_user.subjects or [])))
        current_user.subjects = merged_subjects

    db.commit()
    db.refresh(current_user)

    return {
        "status": "success",
        "category": analysis["overall_category"],
        "subject_details": analysis["subject_details"],
        "weak_subjects": analysis["weak_subjects"],
        "strong_subjects": analysis["strong_subjects"],
        "study_plan": study_plan,
        "career_recommendations": career_recs,
        "marksheet_history": history,
        "user": UserOut.from_orm(current_user),
    }


@router.get("/me/marksheet/history")
def get_marksheet_history(current_user: User = Depends(get_current_user)):
    """Retrieve historical marksheet uploads for Term 1 vs Term 2 improvement tracking."""
    history = list(current_user.marksheet_history or [])
    delta = None
    if len(history) >= 2:
        prev_pct = float(history[-2].get("percentage", 0))
        curr_pct = float(history[-1].get("percentage", 0))
        delta = round(curr_pct - prev_pct, 1)
    return {
        "history": history,
        "count": len(history),
        "latest_improvement_delta": delta,
    }

@router.get("/me/study-plan")
def get_student_study_plan(current_user: User = Depends(get_current_user)):
    """Retrieve the student's personalized study plan and career recommendations."""
    return {
        "category": current_user.performance_category or "average",
        "weak_subjects": current_user.weak_subjects or [],
        "strong_subjects": current_user.strong_subjects or [],
        "study_plan": current_user.study_plan or {},
        "career_recommendations": current_user.career_recommendations or []
    }
