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
    weak_subs = state.get("weak_subjects") or []
    strong_subs = state.get("strong_subjects") or []
    journey_summary = (state.get("journey_summary") or "").strip()
    rag_context = (state.get("rag_context") or "").strip()

    skill_prompt = prompt_manager.get_prompt_for_node(
        intent=intent,
        language=language,
        channel=channel,
    )

    sections = [
        skill_prompt,
        f"""STUDENT PROFILE (ALREADY KNOWN — DO NOT ASK THE STUDENT THEIR NAME, CLASS, BOARD OR STREAM):
- Name: {user_name}
- Current Class: Class {student_class}
- Board: {board}
{f"- School: {school}" if school else ""}
- Stream: {stream}
- Enrolled Subjects: {', '.join(subjects) if subjects else 'Standard Class ' + str(student_class) + ' syllabus'}
- Academic Performance Tier: {cat_info['title']} ({cat_info.get('title_hi', '')}) — {cat_info.get('prompt_tone', '')}
- Preferred Mentor Tone ({tone_key}): {tone_guide}
- Weak / Priority Subjects: {', '.join(weak_subs) if weak_subs else 'None flagged yet'}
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
    client = get_gemini_client()
    sys_prompt = _build_specialist_system_prompt(state, intent)
    contents = _build_conversation_contents(state)
    if state.get("channel") == "voice":
        max_tokens = min(max_tokens, 320)

    try:
        res = await asyncio.wait_for(
            asyncio.to_thread(
                client.models.generate_content,
                model=settings.GEMINI_MODEL,
                contents=contents,
                config=types.GenerateContentConfig(
                    system_instruction=sys_prompt,
                    temperature=temperature,
                    max_output_tokens=max_tokens,
                ),
            ),
            timeout=25.0,
        )
        return _sanitize_reply(res.text or "")
    except Exception as e:
        print(f"[LangGraph][{intent}_node] Gemini error: {e}")
        user_name = state.get("user_name") or "Student"
        return (
            f"Hi {user_name}! Main aapka Learn Buddy hoon. Abhi network thoda slow lag raha hai — "
            "ek baar phir se apna doubt ya career question puchho, main turant help karta hoon!"
        )


# ────────────────────────────────────────────────────────────────────────
# LangGraph Nodes (100% server-side; internal state never exposed to user)
# ────────────────────────────────────────────────────────────────────────

async def memory_load_node(state: MentorState) -> Dict[str, Any]:
    """Loads student's past ChromaDB learning journey & recent conversation turns."""
    user_id = state.get("user_id") or "guest_student"
    query = state.get("query") or ""
    journey = await asyncio.to_thread(
        chroma_journey_service.get_journey_context,
        user_id,
        query,
        3,
        5,
    )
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
    Silent Intent Classification Node powered by Gemini 2.5 Flash + app/skill/intent_node.txt.
    Understands what the student needs and routes invisibly to the right specialist node.
    """
    query = (state.get("query") or "").strip()
    recent = state.get("recent_history") or []
    recent_hint = ""
    if recent:
        last = recent[-1]
        recent_hint = f"\nPrevious turn context: Student asked '{(last.get('query') or '')[:120]}'"

    intent_prompt = prompt_manager.get_intent_classifier_prompt()
    client = get_gemini_client()

    detected_intent, detected_subject, needs_rag = _heuristic_intent(query)

    if intent_prompt:
        try:
            res = await asyncio.wait_for(
                asyncio.to_thread(
                    client.models.generate_content,
                    model=settings.GEMINI_MODEL,
                    contents=[
                        types.Content(
                            role="user",
                            parts=[types.Part.from_text(text=f"Student message: {query}{recent_hint}")],
                        )
                    ],
                    config=types.GenerateContentConfig(
                        system_instruction=intent_prompt,
                        temperature=0.0,
                        max_output_tokens=256,
                        response_mime_type="application/json",
                        thinking_config=types.ThinkingConfig(thinking_budget=0),
                    ),
                ),
                timeout=8.0,
            )
            parsed = _extract_json_block(res.text or "")
            if isinstance(parsed, dict):
                cand_intent = str(parsed.get("intent", "")).strip().lower()
                if cand_intent in VALID_INTENTS:
                    detected_intent = cand_intent
                cand_sub = str(parsed.get("subject", "")).strip()
                if cand_sub:
                    detected_subject = cand_sub
                needs_rag = bool(parsed.get("needs_career_rag", detected_intent == "career"))
        except Exception as e:
            print(f"[LangGraph][intent_node] heuristic fallback used ({e})")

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
        syllabus_ctx = await asyncio.to_thread(rag_service.search_syllabus_and_faqs, q)
    except Exception:
        pass
    enriched_state: MentorState = {**state, "rag_context": syllabus_ctx} if syllabus_ctx else state
    reply = await _call_specialist_llm(enriched_state, intent="doubt", temperature=0.55, max_tokens=1050)
    return {"reply": reply, "rag_context": syllabus_ctx, "career_grounded": False}


async def career_node(state: MentorState) -> Dict[str, Any]:
    rag_ctx, grounded = await asyncio.to_thread(
        _fetch_career_rag_context,
        state.get("query", ""),
        state.get("student_class", 10),
        state.get("stream", ""),
    )
    enriched_state: MentorState = {**state, "rag_context": rag_ctx}
    reply = await _call_specialist_llm(enriched_state, intent="career", temperature=0.6, max_tokens=1050)
    return {"reply": reply, "rag_context": rag_ctx, "career_grounded": grounded}


async def study_plan_node(state: MentorState) -> Dict[str, Any]:
    syllabus_ctx = ""
    try:
        q = f"Class {state.get('student_class', 10)} {state.get('stream', '')} {state.get('query', '')}".strip()
        syllabus_ctx = await asyncio.to_thread(rag_service.search_syllabus_and_faqs, q)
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
