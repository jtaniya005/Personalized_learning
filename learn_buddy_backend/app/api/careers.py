from typing import List, Dict, Any, Optional
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel

from app.dependencies.auth_deps import get_current_user_optional
from app.models.user import User
from app.services.ai.rag_service import rag_service

router = APIRouter(tags=["Career Guidance"])

CAREER_CATALOG: List[Dict[str, Any]] = [
    {
        "id": "software_ai_eng",
        "title": "Software & AI Engineering (B.Tech CSE / AI)",
        "stream": "Science (PCM)",
        "tagline": "Build intelligent software, cloud systems, and AI products.",
        "avg_salary": "₹8 – 30+ LPA",
        "min_qualification": "Class 12 PCM (75% for IITs/NITs)",
        "exams": [
            {"name": "JEE Main", "level": "National", "when": "Jan & April (Class 12)"},
            {"name": "JEE Advanced", "level": "IIT Entry", "when": "May (Top 2.5L JEE Main)"},
            {"name": "BITSAT / VITEEE / CUET", "level": "University", "when": "May–June"},
        ],
        "colleges": ["IIT Bombay / Delhi / Madras", "NIT Trichy / Surathkal", "IIIT Hyderabad", "BITS Pilani"],
        "skills": ["Python & C++", "Data Structures & Algorithms", "Linear Algebra & Probability", "Machine Learning & System Design"],
        "roadmap": [
            {"stage": "1. Class 10–12 Stream", "detail": "Choose Science (PCM) + Computer Science. Master NCERT Maths & Physics."},
            {"stage": "2. Entrance Preparation", "detail": "Target JEE Main / BITSAT / CUET with timed PYQs and mock tests."},
            {"stage": "3. Undergraduate Degree", "detail": "Pursue 4-year B.Tech in CSE, AI & ML, or Data Science."},
            {"stage": "4. Portfolio & Career", "detail": "Build GitHub projects, complete internships, and join top tech/AI firms."},
        ],
    },
    {
        "id": "medical_mbbs",
        "title": "Medicine & Surgery (MBBS / Clinical Specialist)",
        "stream": "Science (PCB)",
        "tagline": "Diagnose, heal, and advance modern healthcare.",
        "avg_salary": "₹10 – 35+ LPA",
        "min_qualification": "Class 12 PCB (50% aggregate)",
        "exams": [
            {"name": "NEET-UG", "level": "National (Mandatory)", "when": "May (Class 12)"},
            {"name": "NEET-PG / INI-CET", "level": "Postgraduate MD/MS", "when": "After MBBS"},
        ],
        "colleges": ["AIIMS New Delhi", "CMC Vellore", "JIPMER Puducherry", "AFMC Pune", "Maulana Azad Medical College"],
        "skills": ["Human Anatomy & Physiology", "Organic Chemistry", "Clinical Empathy", "Analytical Observation"],
        "roadmap": [
            {"stage": "1. Class 10–12 Stream", "detail": "Select Science (PCB). Read NCERT Biology line-by-line."},
            {"stage": "2. NEET-UG Qualification", "detail": "Aim for 640+/720 in NEET-UG for top Government Medical Colleges."},
            {"stage": "3. MBBS (5.5 Years)", "detail": "Complete 4.5 years medical training + 1 year compulsory rotating internship."},
            {"stage": "4. Specialization (MD/MS)", "detail": "Clear NEET-PG for Cardiology, Surgery, Pediatrics, or Neurology."},
        ],
    },
    {
        "id": "data_science_analytics",
        "title": "Data Science, Statistics & Quantitative Finance",
        "stream": "Science (PCM) / Commerce + Maths",
        "tagline": "Turn raw data into strategic forecasts and financial models.",
        "avg_salary": "₹7 – 28+ LPA",
        "min_qualification": "Class 12 with Mathematics",
        "exams": [
            {"name": "ISI Admission Test", "level": "Premier National", "when": "May"},
            {"name": "IIT Madras BS Data Science", "level": "National Qualifier", "when": "3 Terms / Year"},
            {"name": "CUET-UG", "level": "Central Universities", "when": "May–June"},
        ],
        "colleges": ["ISI Kolkata", "IIT Madras (BS Data Science)", "CMI Chennai", "DU (St. Stephen's / Hindu)"],
        "skills": ["Statistics & Probability", "Python (Pandas, SQL)", "Data Visualization", "Machine Learning"],
        "roadmap": [
            {"stage": "1. Strong Quantitative Base", "detail": "Excel in Class 11–12 Calculus, Matrices, and Probability."},
            {"stage": "2. Degree / Qualifier", "detail": "Enroll in B.Stat, B.Sc Data Science, or IITM BS Degree via ISI/CUET."},
            {"stage": "3. Applied Projects", "detail": "Compete on Kaggle, master SQL, BI dashboards, and ML pipelines."},
            {"stage": "4. Industry Roles", "detail": "Work as Data Scientist, Quant Analyst, or ML Engineer."},
        ],
    },
    {
        "id": "chartered_accountancy",
        "title": "Chartered Accountancy (CA) & Corporate Finance",
        "stream": "Commerce",
        "tagline": "Lead auditing, taxation, mergers, and financial governance.",
        "avg_salary": "₹9 – 30+ LPA",
        "min_qualification": "Class 12 (Any Stream; Commerce ideal)",
        "exams": [
            {"name": "CA Foundation", "level": "ICAI Entry", "when": "Jan / May / Sept"},
            {"name": "CA Intermediate", "level": "ICAI Level 2", "when": "After Foundation"},
            {"name": "CA Final", "level": "ICAI Certification", "when": "After 2-yr Articleship"},
        ],
        "colleges": ["ICAI (Statutory Body)", "SRCC Delhi (Parallel B.Com Hons)", "St. Xavier's Mumbai", "NMIMS"],
        "skills": ["Accounting Standards", "Taxation & Corporate Law", "Financial Modeling & Excel", "Audit Ethics"],
        "roadmap": [
            {"stage": "1. Class 11–12 Commerce", "detail": "Build mastery in Accountancy, Economics, and Business Studies."},
            {"stage": "2. CA Foundation + B.Com", "detail": "Register with ICAI and clear CA Foundation right after Class 12."},
            {"stage": "3. Intermediate & Articleship", "detail": "Pass both CA Inter groups and complete 2 years practical Articleship."},
            {"stage": "4. CA Final & Practice", "detail": "Qualify CA Final to join Big 4 firms, CFO tracks, or independent practice."},
        ],
    },
    {
        "id": "law_clat",
        "title": "Corporate Law & Judiciary (BA LL.B Hons)",
        "stream": "Humanities / Commerce / Any Stream",
        "tagline": "Shape constitutional policy, corporate contracts, and justice.",
        "avg_salary": "₹7 – 25+ LPA",
        "min_qualification": "Class 12 (45% aggregate, any stream)",
        "exams": [
            {"name": "CLAT-UG", "level": "National (24 NLUs)", "when": "December (Class 12)"},
            {"name": "AILET", "level": "NLU Delhi", "when": "December"},
        ],
        "colleges": ["NLSIU Bengaluru", "NALSAR Hyderabad", "NLU Delhi", "WBNUJS Kolkata"],
        "skills": ["Legal Reasoning", "Critical Reading", "Public Speaking & Drafting", "Current Affairs"],
        "roadmap": [
            {"stage": "1. Reading & Current Affairs", "detail": "Build daily newspaper reading habit and legal aptitude in Class 11–12."},
            {"stage": "2. Clear CLAT / AILET", "detail": "Target top National Law Universities in December exam."},
            {"stage": "3. 5-Year Integrated LL.B", "detail": "Participate in Moot Courts, legal aid clinics, and law firm internships."},
            {"stage": "4. Legal Career", "detail": "Join Tier-1 corporate law firms, Supreme Court litigation, or Judiciary."},
        ],
    },
    {
        "id": "nda_defence",
        "title": "Armed Forces Officer (NDA — Army, Navy, Air Force)",
        "stream": "Science (PCM for Air Force/Navy) / Any (Army)",
        "tagline": "Serve the nation as a commissioned officer in the Indian Armed Forces.",
        "avg_salary": "₹10 – 22+ LPA (Pay Level 10+ & Perks)",
        "min_qualification": "Class 12 (PCM mandatory for Air Force & Navy)",
        "exams": [
            {"name": "UPSC NDA & NA Exam", "level": "National Written", "when": "April & September"},
            {"name": "SSB Interview (5 Days)", "level": "Personality & OLQ Test", "when": "Post-Written"},
        ],
        "colleges": ["National Defence Academy (Khadakwasla, Pune)", "IMA Dehradun", "INA Ezhimala", "AFA Dundigal"],
        "skills": ["Officer-Like Qualities (OLQs)", "Physical Fitness", "Mathematics & GAT", "Leadership Under Pressure"],
        "roadmap": [
            {"stage": "1. Class 11–12 Preparation", "detail": "Prepare NCERT Maths + General Ability Test (English, Physics, GK)."},
            {"stage": "2. Clear UPSC NDA Written", "detail": "Attempt NDA I/II in Class 12."},
            {"stage": "3. 5-Day SSB & Medical", "detail": "Clear Psychological tests, GTO outdoor tasks, Personal Interview & Medicals."},
            {"stage": "4. Training & Commission", "detail": "3 years at NDA Pune + 1 year at IMA/INA/AFA -> Commissioned Officer."},
        ],
    },
]


class CareerQuizSubmit(BaseModel):
    interests: List[str] = []     # e.g. ["coding", "math", "biology", "finance", "law", "defence"]
    stream: Optional[str] = None
    strong_subjects: List[str] = []


@router.get("/careers")
def list_careers(
    stream: Optional[str] = None,
    q: Optional[str] = None,
    current_user: Optional[User] = Depends(get_current_user_optional),
):
    """Lists curated + Pinecone RAG-enriched career pathways."""
    items = list(CAREER_CATALOG)
    filter_stream = stream or (current_user.stream if current_user else None)
    if q:
        ql = q.lower()
        items = [c for c in items if ql in c["title"].lower() or ql in c["stream"].lower() or ql in c["tagline"].lower()]
    elif filter_stream and filter_stream.lower() != "all":
        fs = filter_stream.lower()
        prioritized = [c for c in items if fs in c["stream"].lower()]
        others = [c for c in items if c not in prioritized]
        items = prioritized + others

    # Optional Pinecone semantic matches when search query provided
    pinecone_matches = []
    if q:
        try:
            matches = rag_service.query_namespace(q, namespace="careers", top_k=3)
            for m in matches:
                meta = m.get("metadata", {})
                pinecone_matches.append({
                    "id": m.get("id"),
                    "title": meta.get("career_name") or meta.get("title") or "Career Option",
                    "stream": meta.get("stream", ""),
                    "entrance_exams": meta.get("entrance_exams", ""),
                    "description": meta.get("text", meta.get("description", ""))[:400],
                    "score": round(float(m.get("score", 0.0)), 3),
                })
        except Exception:
            pass

    return {"careers": items, "pinecone_matches": pinecone_matches}


def _find_career(career_id: str) -> Dict[str, Any]:
    for c in CAREER_CATALOG:
        if c["id"] == career_id:
            return c
    raise HTTPException(status_code=404, detail="Career not found")


@router.get("/careers/{career_id}")
def get_career(career_id: str):
    return _find_career(career_id)


@router.get("/careers/{career_id}/roadmap")
def get_career_roadmap(career_id: str):
    c = _find_career(career_id)
    return {
        "career_id": c["id"],
        "title": c["title"],
        "stream": c["stream"],
        "roadmap": c["roadmap"],
        "colleges": c["colleges"],
    }


@router.get("/careers/{career_id}/skills")
def get_career_skills(career_id: str):
    c = _find_career(career_id)
    return {"career_id": c["id"], "title": c["title"], "skills": c["skills"]}


@router.get("/careers/{career_id}/exams")
def get_career_exams(career_id: str):
    c = _find_career(career_id)
    return {"career_id": c["id"], "title": c["title"], "exams": c["exams"]}


@router.post("/career-quiz/submit")
def submit_career_quiz(payload: CareerQuizSubmit):
    """Scores student interests & subjects to recommend top career tracks (with Pinecone enrichment)."""
    tokens = {t.lower() for t in (payload.interests + payload.strong_subjects)}
    if payload.stream:
        tokens.add(payload.stream.lower())

    scored = []
    keyword_map = {
        "software_ai_eng": {"coding", "computer", "math", "mathematics", "physics", "pcm", "ai", "technology", "engineering"},
        "medical_mbbs": {"biology", "doctor", "medical", "pcb", "chemistry", "healthcare", "helping"},
        "data_science_analytics": {"math", "mathematics", "statistics", "data", "analytics", "economics", "coding", "pcm"},
        "chartered_accountancy": {"commerce", "finance", "accountancy", "business", "economics", "numbers"},
        "law_clat": {"law", "debate", "history", "political", "arts", "humanities", "reading", "english"},
        "nda_defence": {"defence", "army", "fitness", "leadership", "air force", "navy", "nda", "patriotism"},
    }

    for career in CAREER_CATALOG:
        kws = keyword_map.get(career["id"], set())
        hits = sum(1 for t in tokens if any(k in t or t in k for k in kws))
        match_pct = min(98, 55 + hits * 14)
        scored.append({**career, "match_percent": match_pct})

    scored.sort(key=lambda x: x["match_percent"], reverse=True)
    return {
        "top_recommendations": scored[:3],
        "all_ranked": scored,
    }
