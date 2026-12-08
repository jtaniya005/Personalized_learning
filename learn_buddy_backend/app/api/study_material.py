import uuid
from typing import List, Dict, Any, Optional
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.dependencies.auth_deps import get_current_user, get_current_user_optional
from app.models.user import User
from app.models.learning import ChapterProgress

router = APIRouter(tags=["Study Material"])

# Curated NCERT Class 10 & Class 12 Curriculum Catalog
CURRICULUM_CATALOG: Dict[int, Dict[str, List[Dict[str, Any]]]] = {
    10: {
        "Mathematics": [
            {"id": "c10_math_1", "title": "Real Numbers", "hours": "1.5h", "weightage": "High", "topics": ["Euclid's Division Lemma", "Fundamental Theorem of Arithmetic", "Irrational Numbers"]},
            {"id": "c10_math_2", "title": "Polynomials & Quadratic Equations", "hours": "2h", "weightage": "High", "topics": ["Zeroes of Polynomials", "Quadratic Formula", "Nature of Roots"]},
            {"id": "c10_math_3", "title": "Trigonometry & Heights/Distances", "hours": "2.5h", "weightage": "Very High", "topics": ["Trigonometric Ratios", "Identities", "Angle of Elevation & Depression"]},
            {"id": "c10_math_4", "title": "Surface Areas, Volumes & Statistics", "hours": "2h", "weightage": "High", "topics": ["Combined Solids", "Mean, Median & Mode", "Probability"]},
        ],
        "Science": [
            {"id": "c10_sci_1", "title": "Chemical Reactions & Equations", "hours": "1.5h", "weightage": "High", "topics": ["Balancing Equations", "Redox Reactions", "Corrosion & Rancidity"]},
            {"id": "c10_sci_2", "title": "Light — Reflection & Refraction", "hours": "2h", "weightage": "Very High", "topics": ["Mirror Formula", "Snell's Law", "Lens Power & Ray Diagrams"]},
            {"id": "c10_sci_3", "title": "Electricity & Magnetic Effects", "hours": "2.5h", "weightage": "Very High", "topics": ["Ohm's Law", "Series & Parallel Resistors", "Fleming's Rules"]},
            {"id": "c10_sci_4", "title": "Life Processes & Heredity", "hours": "2h", "weightage": "High", "topics": ["Nutrition & Respiration", "Mendel's Laws", "Control & Coordination"]},
        ],
        "Social Science": [
            {"id": "c10_sst_1", "title": "Nationalism in India", "hours": "1.5h", "weightage": "High", "topics": ["Non-Cooperation Movement", "Civil Disobedience", "Salt March"]},
            {"id": "c10_sst_2", "title": "Resources, Agriculture & Minerals", "hours": "1.5h", "weightage": "Medium", "topics": ["Soil Types", "Cropping Patterns", "Energy Resources"]},
            {"id": "c10_sst_3", "title": "Power Sharing & Federalism", "hours": "1.5h", "weightage": "High", "topics": ["Decentralisation", "Coalition Government", "Indian Federal Structure"]},
        ],
        "English": [
            {"id": "c10_eng_1", "title": "Reading Comprehension & Grammar", "hours": "1h", "weightage": "High", "topics": ["Unseen Passages", "Tenses & Modals", "Reported Speech"]},
            {"id": "c10_eng_2", "title": "First Flight & Footprints Prose", "hours": "1.5h", "weightage": "High", "topics": ["Character Sketches", "Theme Extraction", "Formal Letter Writing"]},
        ],
        "Hindi": [
            {"id": "c10_hin_1", "title": "Kshitij & Kritika Sahitya", "hours": "1.5h", "weightage": "High", "topics": ["Kavya Khand", "Gadya Khand", "Vyakaran & Patra Lekhan"]},
        ],
    },
    12: {
        "Mathematics": [
            {"id": "c12_math_1", "title": "Relations, Functions & Matrices", "hours": "2h", "weightage": "High", "topics": ["Equivalence Relations", "Inverse Trigonometric Functions", "Determinants & Adjoint"]},
            {"id": "c12_math_2", "title": "Calculus — Continuity, Differentiation & Integrals", "hours": "3h", "weightage": "Very High", "topics": ["Chain Rule", "Maxima & Minima", "Integration by Parts", "Differential Equations"]},
            {"id": "c12_math_3", "title": "Vectors & 3D Geometry", "hours": "2h", "weightage": "Very High", "topics": ["Dot & Cross Product", "Shortest Distance Between Skew Lines", "Direction Cosines"]},
            {"id": "c12_math_4", "title": "Probability & Linear Programming", "hours": "1.5h", "weightage": "High", "topics": ["Bayes' Theorem", "Random Variables", "Graphical Optimization"]},
        ],
        "Physics": [
            {"id": "c12_phy_1", "title": "Electric Charges, Fields & Gauss's Law", "hours": "2h", "weightage": "Very High", "topics": ["Coulomb's Law", "Electric Dipole", "Gauss's Theorem Applications"]},
            {"id": "c12_phy_2", "title": "Current Electricity & Magnetism", "hours": "2.5h", "weightage": "Very High", "topics": ["Kirchhoff's Laws", "Wheatstone Bridge", "Biot-Savart & Ampere's Law"]},
            {"id": "c12_phy_3", "title": "Ray & Wave Optics", "hours": "2h", "weightage": "High", "topics": ["Lens Maker's Formula", "Young's Double Slit", "Diffraction"]},
            {"id": "c12_phy_4", "title": "Dual Nature, Atoms & Semiconductors", "hours": "2h", "weightage": "High", "topics": ["Photoelectric Effect", "Bohr Model", "p-n Junction Diode & Rectifier"]},
        ],
        "Chemistry": [
            {"id": "c12_chem_1", "title": "Solutions & Electrochemistry", "hours": "2h", "weightage": "Very High", "topics": ["Raoult's Law", "Colligative Properties", "Nernst Equation", "Kohlrausch Law"]},
            {"id": "c12_chem_2", "title": "Chemical Kinetics & Coordination Compounds", "hours": "2h", "weightage": "High", "topics": ["First Order Rate Law", "IUPAC Nomenclature", "Crystal Field Theory"]},
            {"id": "c12_chem_3", "title": "Aldehydes, Ketones & Carboxylic Acids", "hours": "2.5h", "weightage": "Very High", "topics": ["Aldol Condensation", "Cannizzaro Reaction", "Named Organic Conversions"]},
        ],
        "Biology": [
            {"id": "c12_bio_1", "title": "Molecular Basis of Inheritance", "hours": "2h", "weightage": "Very High", "topics": ["DNA Replication", "Transcription & Lac Operon", "Genetic Code"]},
            {"id": "c12_bio_2", "title": "Biotechnology: Principles & Applications", "hours": "2h", "weightage": "High", "topics": ["PCR & Gel Electrophoresis", "Recombinant DNA", "Bt Crops & Gene Therapy"]},
        ],
        "Accountancy": [
            {"id": "c12_acc_1", "title": "Partnership Firms & Goodwill", "hours": "2h", "weightage": "Very High", "topics": ["Profit Sharing Ratio", "Revaluation Account", "Admission & Retirement"]},
            {"id": "c12_acc_2", "title": "Company Accounts & Cash Flow Statement", "hours": "2.5h", "weightage": "High", "topics": ["Issue & Forfeiture of Shares", "Accounting Ratios", "Operating/Financing Cash Flow"]},
        ],
        "Business Studies": [
            {"id": "c12_bst_1", "title": "Principles of Management & Marketing", "hours": "1.5h", "weightage": "High", "topics": ["Fayol's 14 Principles", "Taylor's Scientific Management", "4Ps of Marketing"]},
        ],
        "Economics": [
            {"id": "c12_eco_1", "title": "National Income & Money Banking", "hours": "2h", "weightage": "Very High", "topics": ["GDP vs GNP", "Value Added Method", "RBI Credit Control"]},
        ],
        "English": [
            {"id": "c12_eng_1", "title": "Flamingo, Vistas & Unseen Comprehension", "hours": "1.5h", "weightage": "High", "topics": ["Critical Reading", "Notice & Article Writing", "Poetic Devices"]},
        ],
        "Computer Science": [
            {"id": "c12_cs_1", "title": "Python File Handling, Stacks & SQL", "hours": "2h", "weightage": "Very High", "topics": ["CSV/Binary Files", "Stack Push/Pop", "SQL Joins & Group By"]},
        ],
    },
}


def _subjects_for_user(user: Optional[User]) -> tuple[int, List[str], List[str]]:
    student_class = user.student_class if user and user.student_class in (10, 12) else 10
    weak = list(user.weak_subjects or []) if user else []
    if user and user.subjects:
        enrolled = list(user.subjects)
    elif student_class == 10:
        enrolled = ["Mathematics", "Science", "Social Science", "English", "Hindi"]
    else:
        stream = (user.stream or "Science").lower() if user else "science"
        if "commerce" in stream:
            enrolled = ["Accountancy", "Business Studies", "Economics", "English"]
        elif "pcb" in stream or "bio" in stream:
            enrolled = ["Physics", "Chemistry", "Biology", "English"]
        else:
            enrolled = ["Mathematics", "Physics", "Chemistry", "English"]
    return student_class, enrolled, weak


def _chapters_for_subject(student_class: int, subject_name: str) -> List[Dict[str, Any]]:
    cls_map = CURRICULUM_CATALOG.get(student_class, CURRICULUM_CATALOG[10])
    for key, chaps in cls_map.items():
        if key.lower() == subject_name.lower() or subject_name.lower() in key.lower():
            return chaps
    slug = subject_name.lower().replace(" ", "_")
    return [
        {"id": f"c{student_class}_{slug}_1", "title": f"Core Fundamentals of {subject_name}", "hours": "1.5h", "weightage": "High", "topics": ["Key Definitions", "NCERT Examples", "Board PYQs"]},
        {"id": f"c{student_class}_{slug}_2", "title": f"Application & Practice in {subject_name}", "hours": "2h", "weightage": "High", "topics": ["Case Study Questions", "Long Answer Strategy", "Revision Drills"]},
    ]


class ChapterProgressUpdate(BaseModel):
    subject: str
    chapter_title: str
    progress_percent: float
    is_weak: Optional[bool] = False


@router.get("/subjects")
def list_subjects(
    current_user: Optional[User] = Depends(get_current_user_optional),
    db: Session = Depends(get_db),
):
    student_class, enrolled, weak_subs = _subjects_for_user(current_user)
    progress_rows = []
    if current_user:
        progress_rows = db.query(ChapterProgress).filter(ChapterProgress.user_id == current_user.id).all()
    prog_by_chapter = {r.chapter_id: r.progress_percent for r in progress_rows}

    result = []
    for subj in enrolled:
        chapters = _chapters_for_subject(student_class, subj)
        enriched = []
        total_pct = 0.0
        for ch in chapters:
            pct = prog_by_chapter.get(ch["id"], 0.0)
            total_pct += pct
            enriched.append({
                **ch,
                "subject": subj,
                "progress": round(pct / 100.0, 2),
                "progress_percent": round(pct, 1),
                "is_weak": any(w.lower() == subj.lower() for w in weak_subs),
            })
        avg_pct = round(total_pct / len(chapters), 1) if chapters else 0.0
        result.append({
            "id": subj.lower().replace(" ", "_"),
            "name": subj,
            "student_class": student_class,
            "is_weak": any(w.lower() == subj.lower() for w in weak_subs),
            "chapter_count": len(chapters),
            "progress_percent": avg_pct,
            "chapters": enriched,
        })

    return {
        "student_class": student_class,
        "stream": current_user.stream if current_user else None,
        "weak_subjects": weak_subs,
        "study_plan": (current_user.study_plan or {}) if current_user else {},
        "subjects": result,
    }


@router.get("/subjects/{subject_id}/chapters")
def list_chapters(
    subject_id: str,
    current_user: Optional[User] = Depends(get_current_user_optional),
    db: Session = Depends(get_db),
):
    student_class = current_user.student_class if current_user and current_user.student_class in (10, 12) else 10
    subj_name = subject_id.replace("_", " ").title()
    chapters = _chapters_for_subject(student_class, subj_name)

    prog_map = {}
    if current_user:
        rows = db.query(ChapterProgress).filter(ChapterProgress.user_id == current_user.id).all()
        prog_map = {r.chapter_id: r.progress_percent for r in rows}

    return {
        "subject": subj_name,
        "student_class": student_class,
        "chapters": [
            {**c, "progress_percent": prog_map.get(c["id"], 0.0)}
            for c in chapters
        ],
    }


@router.get("/chapters/{chapter_id}")
def get_chapter(chapter_id: str):
    for cls_num, subj_map in CURRICULUM_CATALOG.items():
        for subj, chaps in subj_map.items():
            for ch in chaps:
                if ch["id"] == chapter_id:
                    return {**ch, "subject": subj, "student_class": cls_num}
    raise HTTPException(status_code=404, detail="Chapter not found")


@router.get("/chapters/{chapter_id}/topics")
def get_chapter_topics(chapter_id: str):
    chapter = get_chapter(chapter_id)
    return {
        "chapter_id": chapter_id,
        "title": chapter["title"],
        "subject": chapter["subject"],
        "topics": [
            {"index": i + 1, "title": t, "estimated_minutes": 20}
            for i, t in enumerate(chapter.get("topics", []))
        ],
    }


@router.post("/chapters/{chapter_id}/progress")
def update_chapter_progress(
    chapter_id: str,
    payload: ChapterProgressUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    pct = max(0.0, min(100.0, payload.progress_percent))
    status_str = "done" if pct >= 100.0 else ("in_progress" if pct > 0 else "not_started")

    row = (
        db.query(ChapterProgress)
        .filter(ChapterProgress.user_id == current_user.id, ChapterProgress.chapter_id == chapter_id)
        .first()
    )
    if not row:
        row = ChapterProgress(
            id=f"cp_{uuid.uuid4().hex[:12]}",
            user_id=current_user.id,
            subject=payload.subject,
            chapter_id=chapter_id,
            chapter_title=payload.chapter_title,
            progress_percent=pct,
            status=status_str,
            is_weak=bool(payload.is_weak),
        )
        db.add(row)
    else:
        row.progress_percent = pct
        row.status = status_str
        if payload.is_weak is not None:
            row.is_weak = payload.is_weak

    db.commit()
    db.refresh(row)
    return {
        "status": "updated",
        "chapter_id": row.chapter_id,
        "progress_percent": row.progress_percent,
        "chapter_status": row.status,
    }
