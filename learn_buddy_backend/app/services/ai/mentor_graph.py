import asyncio
import base64
import json
import re
from typing import Any, Dict, List, Literal, Optional, TypedDict

from google.genai import types
from langgraph.graph import END, START, StateGraph

from app.core.config import settings
from app.services.ai.categorization_service import CATEGORIES
from app.services.ai.chroma_service import chroma_journey_service
from app.services.ai.gemini_service import (
    TONE_INSTRUCTIONS,
    _extract_json_block,
    gemini_mentor_service,
    get_gemini_client,
)
from app.services.ai.prompt_manager import prompt_manager
from app.services.ai.rag_service import rag_service

VALID_INTENTS = ("doubt", "career", "study_plan", "motivation", "viva", "conversation")

# Regex to strip any accidental internal meta-notes so routing stays 100% invisible to students
_INTERNAL_META_RE = re.compile(
    r"(?:calling\s+`?switch_intent`?\s+with\s+`?intent=['\"]?\w+['\"]?`?\s*|"
    r"\s*[\(\[]\s*(?:switched\s+to|intent|node|mode|routing|tool|background)[^\]\)]*[\)\]]\s*)",
    re.IGNORECASE,
)


class MentorState(TypedDict, total=False):
    # Caller inputs
    user_id: str
    user_name: str
    student_class: int
    board: str
    school: str
    stream: str
    subjects: List[str]
    previous_class_percentage: Optional[float]
    marksheet_data: Dict[str, Any]
    performance_category: str
    weak_subjects: List[str]
    strong_subjects: List[str]
    buddy_tone: str
    language: str
    channel: str  # "chat" | "voice"
    query: str
    subject: str
    generate_tts: bool
    save_memory: bool

    # Internal server-side state (NEVER leaked to student UI)
    journey_summary: str
    recent_history: List[Dict[str, Any]]
    context_used: List[str]
    detected_intent: str
    detected_subject: str
    needs_career_rag: bool
    rag_context: str
    career_grounded: bool

    # Final student-facing output
    reply: str
    audio_base64: Optional[str]
    tts_provider: str


def _sanitize_reply(text: str) -> str:
    cleaned = _INTERNAL_META_RE.sub(" ", text or "").strip()
    return cleaned or "I am here to help you! Tell me which topic or career question you want to explore."


def _heuristic_intent(query: str) -> tuple[str, str, bool]:
    """Fast deterministic fallback classifier if LLM intent call times out."""
    q = (query or "").lower()

    career_kws = (
        "career", "job", "salary", "college", "iit", "nit", "aiims", "jee", "neet",
        "cuet", "clat", "nda", "upsc", "ca ", "chartered", "btech", "b.tech", "mbbs",
        "stream", "pcm", "pcb", "commerce", "arts", "humanities", "after 10", "after 12",
        "kya banu", "kya karu", "scope", "entrance", "admission", "future", "pilot",
        "engineer", "doctor", "lawyer", "ias", "ips", "diploma", "mba",
    )
    if any(k in q for k in career_kws):
        return "career", "Career", True

    motivation_kws = (
        "demotivat", "stress", "anxious", "anxiety", "scared", "dar lag", "tension",
        "fail", "low marks", "can't focus", "cant focus", "burnout", "tired", "hopeless",
        "motivat", "give up", "haar", "himmat", "nervous", "depress", "overwhelm",
    )
    if any(k in q for k in motivation_kws):
        return "motivation", "General", False

    plan_kws = (
        "study plan", "timetable", "time table", "schedule", "routine", "roadmap",
        "how to study", "kaise padh", "syllabus cover", "revision plan", "strategy",
        "board exam plan", "daily plan", "pomodoro", "weak subject",
    )
    if any(k in q for k in plan_kws):
        return "study_plan", "General", False

    viva_kws = (
        "take my viva", "oral viva", "test me", "quiz me", "teach buddy", "viva lo",
        "mera test", "cross question", "feynman",
    )
    if any(k in q for k in viva_kws):
        return "viva", "General", False

    casual_only = {"hi", "hello", "hey", "namaste", "hii", "helo", "good morning", "good evening", "how are you", "thanks", "thank you", "ok", "okay"}
    if q.strip(" !?.,") in casual_only:
        return "conversation", "General", False

    return "doubt", "General", False


def _fetch_career_rag_context(query: str, student_class: int, stream: str) -> tuple[str, bool]:
    """Queries Pinecone `careers`, `colleges`, and `faqs` namespaces; falls back to curated catalog."""
    try:
        enriched_query = f"Class {student_class} {stream or ''} {query}".strip()
        pinecone_ctx = rag_service.search_career_and_colleges(enriched_query)
        if pinecone_ctx:
            return pinecone_ctx, True
    except Exception as e:
        print(f"[LangGraph][CareerRAG] Pinecone lookup skipped: {e}")

    # Curated verified Indian career fallback so career_node is always grounded
    from app.api.careers import CAREER_CATALOG

    q_lower = (query or "").lower()
    stream_lower = (stream or "").lower()
    scored = []
    for c in CAREER_CATALOG:
        blob = f"{c['title']} {c['stream']} {c['tagline']} {' '.join(c['skills'])}".lower()
        score = sum(1 for tok in re.findall(r"[a-z]+", q_lower) if len(tok) > 2 and tok in blob)
        if stream_lower and stream_lower in c["stream"].lower():
            score += 2
        scored.append((score, c))
    scored.sort(key=lambda x: x[0], reverse=True)
    top_items = [c for _, c in scored[:3]]

    blocks = []
    for c in top_items:
        exams_str = ", ".join(f"{e['name']} ({e['when']})" for e in c.get("exams", []))
        colleges_str = ", ".join(c.get("colleges", [])[:4])
        steps_str = " -> ".join(r["stage"] for r in c.get("roadmap", []))
        blocks.append(
            f"- Career: {c['title']} | Stream: {c['stream']} | Avg Salary: {c['avg_salary']}\n"
            f"  Min Qualification: {c['min_qualification']}\n"
            f"  Entrance Exams: {exams_str}\n"
            f"  Top Colleges: {colleges_str}\n"
            f"  Roadmap: {steps_str}"
        )
    return "\n\n".join(blocks), True


def format_marksheet_summary(
    marksheet_data: Optional[Dict[str, Any]],
    previous_class_percentage: Optional[float] = None,
) -> tuple[Optional[float], str, List[str], List[str]]:
    """
    Extracts (overall_percentage, formatted_subject_marks, derived_weak, derived_strong)
    from a student's DB marksheet_data and previous_class_percentage.
    """
    ms = marksheet_data if isinstance(marksheet_data, dict) else {}
    pct = previous_class_percentage
    if pct is None and ms.get("percentage") is not None:
        try:
            pct = float(ms["percentage"])
        except (TypeError, ValueError):
            pct = None

    marks_list = ms.get("marks") if isinstance(ms.get("marks"), list) else []
    formatted_items: List[str] = []
    derived_weak: List[str] = []
    derived_strong: List[str] = []

    for item in marks_list:
        if not isinstance(item, dict):
            continue
        sub = str(item.get("subject") or "").strip()
        if not sub:
            continue
        obt = item.get("marks_obtained", item.get("obtained"))
        tot = item.get("total_marks", item.get("total", 100))
        sub_pct = item.get("percentage")
        try:
            obt_f = float(obt) if obt is not None else None
            tot_f = float(tot) if tot is not None else 100.0
            if sub_pct is None and obt_f is not None and tot_f > 0:
                sub_pct = round((obt_f / tot_f) * 100.0, 1)
            elif sub_pct is not None:
                sub_pct = round(float(sub_pct), 1)
        except (TypeError, ValueError):
            obt_f, tot_f, sub_pct = None, 100.0, None

        if obt_f is not None:
            obt_str = str(int(obt_f)) if obt_f.is_integer() else f"{obt_f:.1f}"
            tot_str = str(int(tot_f)) if tot_f.is_integer() else f"{tot_f:.1f}"
            pct_str = f" ({sub_pct}%)" if sub_pct is not None else ""
            formatted_items.append(f"{sub}: {obt_str}/{tot_str}{pct_str}")
        elif sub_pct is not None:
            formatted_items.append(f"{sub}: {sub_pct}%")

        if sub_pct is not None:
            if sub_pct < 65.0 and sub not in derived_weak:
                derived_weak.append(sub)
            elif sub_pct >= 85.0 and sub not in derived_strong:
                derived_strong.append(sub)

    return pct, ", ".join(formatted_items), derived_weak, derived_strong


def _build_specialist_system_prompt(state: MentorState, intent: str) -> str:
    """Combines app/skill/*.txt prompt + student profile + ChromaDB journey + RAG context."""
    language = state.get("language") or "hi"
    channel = state.get("channel") or "chat"
    user_name = state.get("user_name") or "Student"
    student_class = state.get("student_class") or 10
    board = state.get("board") or "CBSE"
    school = state.get("school") or ""
    stream = state.get("stream") or ("General (Class 10)" if student_class == 10 else "Science")
    subjects = state.get("subjects") or []
    cat_id = state.get("performance_category") or "average"
    cat_info = CATEGORIES.get(cat_id, CATEGORIES["average"])
    tone_key = state.get("buddy_tone") or "friendly"
    tone_guide = TONE_INSTRUCTIONS.get(tone_key, TONE_INSTRUCTIONS["friendly"])
    prev_pct, marks_summary, derived_weak, derived_strong = format_marksheet_summary(
        state.get("marksheet_data"),
        state.get("previous_class_percentage"),
    )
    weak_subs = list(state.get("weak_subjects") or []) or derived_weak
    strong_subs = list(state.get("strong_subjects") or []) or derived_strong
    prev_class_label = "Class 9th" if student_class == 10 else "Class 11th"
    prev_pct_str = f"{round(prev_pct, 2)}%" if prev_pct is not None else "Not provided yet"
    journey_summary = (state.get("journey_summary") or "").strip()
    rag_context = (state.get("rag_context") or "").strip()

    skill_prompt = prompt_manager.get_prompt_for_node(
        intent=intent,
        language=language,
        channel=channel,
    )

    sections = [
        skill_prompt,
        f"""STUDENT PROFILE (ALREADY KNOWN — DO NOT ASK THE STUDENT THEIR NAME, CLASS, BOARD, STREAM, PREVIOUS MARKS, OR WEAK SUBJECTS):
- Name: {user_name}
- Current Class: Class {student_class}
- Board: {board}
{f"- School: {school}" if school else ""}
- Stream: {stream}
- Enrolled Subjects: {', '.join(subjects) if subjects else 'Standard Class ' + str(student_class) + ' syllabus'}
- Previous Class ({prev_class_label}) Overall Percentage: {prev_pct_str}
{f"- Previous Class Subject-wise Marks: {marks_summary}" if marks_summary else "- Previous Class Subject-wise Marks: Not uploaded yet"}
- Academic Performance Tier: {cat_info['title']} ({cat_info.get('title_hi', '')}) — {cat_info.get('prompt_tone', '')}
- Preferred Mentor Tone ({tone_key}): {tone_guide}
- Weak / Priority Subjects (Give extra care & step-by-step clarity here): {', '.join(weak_subs) if weak_subs else 'None flagged yet'}
- Strong Subjects: {', '.join(strong_subs) if strong_subs else 'General'}""",
    ]

    if journey_summary:
        sections.append(f"STUDENT PAST LEARNING JOURNEY (ChromaDB Memory — use naturally for continuity):\n{journey_summary}")

    if rag_context:
        sections.append(f"VERIFIED CAREER & EXAM KNOWLEDGE BASE (Ground your career advice in this data):\n{rag_context}")

    return "\n\n".join(sections)


def _build_conversation_contents(state: MentorState) -> List[types.Content]:
    """Builds recent multi-turn context + current student query for Gemini 2.5 Flash."""
    contents: List[types.Content] = []
    recent = state.get("recent_history") or []
    for item in recent[-4:]:
        q = (item.get("query") or "").strip()
        r = (item.get("response") or "").strip()
        if q:
            contents.append(types.Content(role="user", parts=[types.Part.from_text(text=q[:400])]))
        if r:
            contents.append(types.Content(role="model", parts=[types.Part.from_text(text=r[:500])]))
    contents.append(types.Content(role="user", parts=[types.Part.from_text(text=state.get("query", ""))]))
    return contents


async def _call_specialist_llm(
    state: MentorState,
    intent: str,
    temperature: float = 0.65,
    max_tokens: int = 950,
) -> str:
    sys_prompt = _build_specialist_system_prompt(state, intent)
    contents = _build_conversation_contents(state)
    is_voice = state.get("channel") == "voice"
    if is_voice:
        max_tokens = min(max_tokens, 320)

    gen_config_kwargs: Dict[str, Any] = {
        "system_instruction": sys_prompt,
        "temperature": temperature,
        "max_output_tokens": max_tokens,
        # Zero thinking budget keeps Gemini 2.5 Flash fast & snappy for both text chat and voice
        "thinking_config": types.ThinkingConfig(thinking_budget=0),
    }

    try:
        client = get_gemini_client()
        res = await asyncio.wait_for(
            asyncio.to_thread(
                client.models.generate_content,
                model=settings.GEMINI_MODEL,
                contents=contents,
                config=types.GenerateContentConfig(**gen_config_kwargs),
            ),
            timeout=25.0,
        )
        return _sanitize_reply(res.text or "")
    except Exception as e:
        print(f"[LangGraph][{intent}_node] Gemini error: {e}")
        user_name = state.get("user_name") or "Student"
        return (
            f"Hi {user_name}! Main Learn Buddy Mentor hoon (created by Taniya Joshi). Abhi network thoda slow lag raha hai — "
            "ek baar phir se apna doubt ya career question puchho, main turant help karta hoon!"
        )


# ────────────────────────────────────────────────────────────────────────
# LangGraph Nodes (100% server-side; internal state never exposed to user)
# ────────────────────────────────────────────────────────────────────────

async def memory_load_node(state: MentorState) -> Dict[str, Any]:
    """Loads student's past ChromaDB learning journey & recent conversation turns (bounded for low latency)."""
    user_id = state.get("user_id") or "guest_student"
    query = state.get("query") or ""
    try:
        journey = await asyncio.wait_for(
            asyncio.to_thread(
                chroma_journey_service.get_journey_context,
                user_id,
                query,
                3,
                5,
            ),
            timeout=1.2,
        )
    except Exception as e:
        print(f"[LangGraph][memory_load_node] skipped fast ({e})")
        journey = {}
    context_titles = [
        (m.get("metadata") or {}).get("query", "")
        for m in journey.get("semantic_matches", [])
        if (m.get("metadata") or {}).get("query")
    ]
    return {
        "journey_summary": journey.get("summary_text", ""),
        "recent_history": journey.get("recent_history", []),
        "context_used": context_titles,
    }


async def intent_node(state: MentorState) -> Dict[str, Any]:
    """
    Fast deterministic Intent Classification Node (0ms latency) so text chat makes
    only ONE Gemini 2.5 Flash call per user turn instead of two sequential LLM calls.
    """
    query = (state.get("query") or "").strip()
    detected_intent, detected_subject, needs_rag = _heuristic_intent(query)

    # Preserve explicit subject if caller passed a specific subject (not "General")
    explicit_sub = (state.get("subject") or "").strip()
    final_subject = (
        explicit_sub
        if explicit_sub and explicit_sub.lower() != "general"
        else detected_subject
    )

    # Server-side debug log only — never sent to user UI
    print(
        f"[LangGraph] user={state.get('user_id')} channel={state.get('channel')} "
        f"-> intent={detected_intent} subject={final_subject} career_rag={needs_rag}"
    )

    return {
        "detected_intent": detected_intent,
        "detected_subject": final_subject or "General",
        "needs_career_rag": needs_rag or detected_intent == "career",
    }


def _route_by_intent(
    state: MentorState,
) -> Literal["doubt_node", "career_node", "study_plan_node", "motivation_node", "viva_node", "conversation_node"]:
    intent = state.get("detected_intent") or "conversation"
    mapping = {
        "doubt": "doubt_node",
        "career": "career_node",
        "study_plan": "study_plan_node",
        "motivation": "motivation_node",
        "viva": "viva_node",
        "conversation": "conversation_node",
    }
    return mapping.get(intent, "conversation_node")


async def doubt_node(state: MentorState) -> Dict[str, Any]:
    syllabus_ctx = ""
    try:
        q = f"Class {state.get('student_class', 10)} {state.get('detected_subject', '')} {state.get('query', '')}".strip()
        syllabus_ctx = await asyncio.wait_for(
            asyncio.to_thread(rag_service.search_syllabus_and_faqs, q),
            timeout=2.5,
        )
    except Exception:
        pass
    enriched_state: MentorState = {**state, "rag_context": syllabus_ctx} if syllabus_ctx else state
    reply = await _call_specialist_llm(enriched_state, intent="doubt", temperature=0.55, max_tokens=1050)
    return {"reply": reply, "rag_context": syllabus_ctx, "career_grounded": False}


async def career_node(state: MentorState) -> Dict[str, Any]:
    try:
        rag_ctx, grounded = await asyncio.wait_for(
            asyncio.to_thread(
                _fetch_career_rag_context,
                state.get("query", ""),
                state.get("student_class", 10),
                state.get("stream", ""),
            ),
            timeout=3.5,
        )
    except Exception:
        rag_ctx, grounded = "", False
    enriched_state: MentorState = {**state, "rag_context": rag_ctx}
    reply = await _call_specialist_llm(enriched_state, intent="career", temperature=0.6, max_tokens=1050)
    return {"reply": reply, "rag_context": rag_ctx, "career_grounded": grounded}


async def study_plan_node(state: MentorState) -> Dict[str, Any]:
    syllabus_ctx = ""
    try:
        q = f"Class {state.get('student_class', 10)} {state.get('stream', '')} {state.get('query', '')}".strip()
        syllabus_ctx = await asyncio.wait_for(
            asyncio.to_thread(rag_service.search_syllabus_and_faqs, q),
            timeout=2.5,
        )
    except Exception:
        pass
    enriched_state: MentorState = {**state, "rag_context": syllabus_ctx} if syllabus_ctx else state
    reply = await _call_specialist_llm(enriched_state, intent="study_plan", temperature=0.6, max_tokens=1000)
    return {"reply": reply, "rag_context": syllabus_ctx, "career_grounded": False}


async def motivation_node(state: MentorState) -> Dict[str, Any]:
    reply = await _call_specialist_llm(state, intent="motivation", temperature=0.75, max_tokens=600)
    return {"reply": reply, "career_grounded": False}


async def viva_node(state: MentorState) -> Dict[str, Any]:
    reply = await _call_specialist_llm(state, intent="viva", temperature=0.65, max_tokens=450)
    return {"reply": reply, "career_grounded": False}


async def conversation_node(state: MentorState) -> Dict[str, Any]:
    rag_ctx = ""
    grounded = False
    if state.get("needs_career_rag"):
        rag_ctx, grounded = await asyncio.to_thread(
            _fetch_career_rag_context,
            state.get("query", ""),
            state.get("student_class", 10),
            state.get("stream", ""),
        )
    enriched_state: MentorState = {**state, "rag_context": rag_ctx}
    reply = await _call_specialist_llm(enriched_state, intent="conversation", temperature=0.7, max_tokens=650)
    return {"reply": reply, "career_grounded": grounded}


async def memory_save_node(state: MentorState) -> Dict[str, Any]:
    """Saves interaction to ChromaDB journey memory and synthesizes Edge-TTS when requested."""
    clean_reply = _sanitize_reply(state.get("reply") or "")
    save_memory = state.get("save_memory", True)
    generate_tts = state.get("generate_tts", True)

    if save_memory:
        await asyncio.to_thread(
            chroma_journey_service.log_interaction,
            state.get("user_id") or "guest_student",
            state.get("query") or "",
            clean_reply,
            state.get("detected_subject") or state.get("subject") or "General",
            state.get("performance_category") or "average",
            state.get("detected_intent") or "conversation",
            state.get("channel") or "chat",
        )

    audio_b64: Optional[str] = None
    if generate_tts:
        try:
            tts_snippet = clean_reply[:420]
            audio_bytes = await asyncio.wait_for(
                gemini_mentor_service.generate_speech_bytes(
                    tts_snippet,
                    language=state.get("language") or "hi",
                ),
                timeout=10.0,
            )
            if audio_bytes:
                audio_b64 = base64.b64encode(audio_bytes).decode("utf-8")
        except Exception as e:
            print(f"[LangGraph][TTS] skipped: {e}")

    return {
        "reply": clean_reply,
        "audio_base64": audio_b64,
        "tts_provider": "edge_tts",
    }


def _build_mentor_graph():
    builder = StateGraph(MentorState)
    builder.add_node("memory_load", memory_load_node)
    builder.add_node("intent", intent_node)
    builder.add_node("doubt_node", doubt_node)
    builder.add_node("career_node", career_node)
    builder.add_node("study_plan_node", study_plan_node)
    builder.add_node("motivation_node", motivation_node)
    builder.add_node("viva_node", viva_node)
    builder.add_node("conversation_node", conversation_node)
    builder.add_node("memory_save", memory_save_node)

    builder.add_edge(START, "memory_load")
    builder.add_edge("memory_load", "intent")
    builder.add_conditional_edges(
        "intent",
        _route_by_intent,
        {
            "doubt_node": "doubt_node",
            "career_node": "career_node",
            "study_plan_node": "study_plan_node",
            "motivation_node": "motivation_node",
            "viva_node": "viva_node",
            "conversation_node": "conversation_node",
        },
    )

    for node_name in (
        "doubt_node",
        "career_node",
        "study_plan_node",
        "motivation_node",
        "viva_node",
        "conversation_node",
    ):
        builder.add_edge(node_name, "memory_save")

    builder.add_edge("memory_save", END)
    return builder.compile()


class MentorGraphService:
    """Singleton wrapper around the compiled LangGraph StateGraph."""

    def __init__(self):
        self.graph = _build_mentor_graph()
        print("[LangGraph] Learn Buddy multi-node intent graph compiled successfully.")

    async def invoke(
        self,
        *,
        query: str,
        user_id: str = "guest_student",
        user_name: str = "Student",
        student_class: int = 10,
        board: Optional[str] = None,
        school: Optional[str] = None,
        stream: Optional[str] = None,
        subjects: Optional[List[str]] = None,
        previous_class_percentage: Optional[float] = None,
        marksheet_data: Optional[Dict[str, Any]] = None,
        performance_category: str = "average",
        weak_subjects: Optional[List[str]] = None,
        strong_subjects: Optional[List[str]] = None,
        buddy_tone: str = "friendly",
        language: str = "hi",
        subject: str = "General",
        channel: str = "chat",
        generate_tts: bool = True,
        save_memory: bool = True,
    ) -> Dict[str, Any]:
        initial_state: MentorState = {
            "user_id": str(user_id or "guest_student"),
            "user_name": user_name or "Student",
            "student_class": int(student_class or 10),
            "board": board or "CBSE",
            "school": school or "",
            "stream": stream or ("General (Class 10)" if int(student_class or 10) == 10 else "Science"),
            "subjects": list(subjects or []),
            "previous_class_percentage": previous_class_percentage,
            "marksheet_data": dict(marksheet_data or {}),
            "performance_category": performance_category or "average",
            "weak_subjects": list(weak_subjects or []),
            "strong_subjects": list(strong_subjects or []),
            "buddy_tone": buddy_tone or "friendly",
            "language": language or "hi",
            "subject": subject or "General",
            "channel": channel or "chat",
            "query": query.strip(),
            "generate_tts": generate_tts,
            "save_memory": save_memory,
        }

        final_state = await self.graph.ainvoke(initial_state)

        # Notice: detected_intent is intentionally NOT exposed to user-facing text
        return {
            "reply": final_state.get("reply", ""),
            "subject": final_state.get("detected_subject") or subject or "General",
            "context_used": final_state.get("context_used", []),
            "audio_base64": final_state.get("audio_base64"),
            "tts_provider": final_state.get("tts_provider", "edge_tts"),
            "career_grounded": bool(final_state.get("career_grounded", False)),
            "model_used": settings.GEMINI_MODEL,
        }


mentor_graph_service = MentorGraphService()
