import asyncio
import base64
import re
import time
from typing import Dict, List, Optional

from fastapi import WebSocket, WebSocketDisconnect
from google.genai import types

from app.core.config import settings
from app.services.ai.categorization_service import CATEGORIES
from app.services.ai.chroma_service import chroma_journey_service
from app.services.ai.gemini_service import TONE_INSTRUCTIONS, gemini_mentor_service, get_gemini_client
from app.services.ai.mentor_graph import (
    _fetch_career_rag_context,
    format_marksheet_summary,
    mentor_graph_service,
)
from app.services.ai.prompt_manager import prompt_manager
from app.services.ai.rag_service import rag_service

_INTERNAL_META_RE = re.compile(
    r"(?:\s*[\(\[]\s*(?:switched\s+to|intent|node|mode|routing|tool|background)[^\]\)]*[\)\]]\s*)",
    re.IGNORECASE,
)

# Canonical single Gemini Live male voice used consistently across the entire portal
UNIFIED_LIVE_VOICE = "Puck"

# Reassuring filler cache (kept only for backward-compatible startup import; audio is spoken natively by Gemini Live)
_FILLER_TEXTS: Dict[str, str] = {
    "hi": "एक सेकंड रुकिए, मैं आपके लिए बेहतर जानकारी जुटा रहा हूँ।",
    "hinglish": "Ek second ruko, main aapke liye behtar jankari juta raha hoon.",
    "en": "Just a moment, I am gathering the best information for you.",
}
_FILLER_AUDIO_CACHE: Dict[str, str] = {}


async def get_cached_filler(language: str) -> tuple[str, Optional[str]]:
    """Returns (filler_text, base64_mp3) from RAM cache (0ms latency once warmed)."""
    lang = (language or "hinglish").strip().lower()
    if lang not in _FILLER_TEXTS:
        lang = "hinglish"
    text = _FILLER_TEXTS[lang]
    if lang in _FILLER_AUDIO_CACHE:
        return text, _FILLER_AUDIO_CACHE[lang]
    try:
        audio_bytes = await asyncio.wait_for(
            gemini_mentor_service.generate_speech_bytes(text, language=lang),
            timeout=6.0,
        )
        if audio_bytes:
            b64 = base64.b64encode(audio_bytes).decode("utf-8")
            _FILLER_AUDIO_CACHE[lang] = b64
            return text, b64
    except Exception as e:
        print(f"[GeminiLive] Filler TTS cache note ({lang}): {e}")
    return text, None


async def preload_voice_fillers() -> None:
    """Pre-synthesizes short reassuring filler clips at startup for zero-latency playback."""
    for lang in ("hinglish", "hi", "en"):
        await get_cached_filler(lang)


class UnifiedLiveAudioSession:
    """
    Real-Time Gemini Live Audio Session (`gemini-live-2.5-flash-native-audio`) for Learn Buddy:
    - Bidirectional low-latency voice-to-voice conversation
    - Uses `app/skill/voice_live.txt` (mentor mode) or `app/skill/viva_node.txt` (oral viva mode)
    - Invisible server-side tools backed by all 5 Pinecone namespaces + ChromaDB + LangGraph:
        1. `get_career_and_college_info` -> Pinecone `careers`, `colleges`, `faqs` + curated fallback
        2. `get_syllabus_and_faq_info`   -> Pinecone `syllabus`, `faqs`
        3. `get_student_memory`          -> ChromaDB semantic recall of the student's learning journey
        4. `consult_mentor_brain`        -> Server-side LangGraph intent & specialist router
    - Immediately plays/emits a natural reassuring filler ("Main aapke liye behtar jankari juta raha hoon...")
      while fetching Pinecone data so the student never feels any pause or delay!
    - Captures BOTH input & output speech transcripts and stores the complete voice journey in ChromaDB.
    """

    def __init__(
        self,
        websocket: WebSocket,
        mode: str = "mentor",
        language: str = "hi",
        voice: str = "Puck",
        user_id: Optional[str] = None,
        student_name: str = "Student",
        student_class: int = 10,
        board: Optional[str] = None,
        school: Optional[str] = None,
        stream: Optional[str] = None,
        subjects: Optional[List[str]] = None,
        previous_class_percentage: Optional[float] = None,
        marksheet_data: Optional[dict] = None,
        category: str = "average",
        weak_subjects: Optional[List[str]] = None,
        strong_subjects: Optional[List[str]] = None,
        buddy_tone: str = "friendly",
        subject: Optional[str] = None,
        topic: Optional[str] = None,
        skip_greeting: bool = False,
    ):
        self.ws = websocket
        self.mode = mode or "mentor"
        self.language = language or "hi"
        self.voice = UNIFIED_LIVE_VOICE
        self.student_name = (student_name or "Student").strip()
        self.user_id = str(user_id or self.student_name or "guest_student").strip()
        self.student_class = int(student_class or 10)
        self.board = board or "CBSE"
        self.school = school or ""
        self.stream = stream or ("General (Class 10)" if self.student_class == 10 else "Science")
        self.subjects = list(subjects or [])
        self.previous_class_percentage = previous_class_percentage
        self.marksheet_data = dict(marksheet_data or {})
        self.category = category or "average"
        self.weak_subjects = list(weak_subjects or [])
        self.strong_subjects = list(strong_subjects or [])
        self.buddy_tone = buddy_tone or "friendly"
        self.subject = subject or "General Science"
        self.topic = topic or "Core Concepts"
        self.skip_greeting = bool(skip_greeting)
        self.live_model = settings.GEMINI_LIVE_MODEL

        self.is_running = False
        self.initial_greeting_done = bool(skip_greeting)
        self.last_user_query = ""
        self.current_user_transcript = ""
        self.current_ai_transcript = ""
        self.ai_spoke_this_turn = False
        self.ai_turn_in_flight = False
        self.filler_sent_this_turn = False
        self.interrupted_turn = False

    def _build_system_prompt(self, past_memory_str: str) -> str:
        cat_info = CATEGORIES.get(self.category, CATEGORIES["average"])
        tone_guide = TONE_INSTRUCTIONS.get(self.buddy_tone, TONE_INSTRUCTIONS["friendly"])

        if self.mode == "viva":
            base = prompt_manager.get_viva_system_prompt(
                subject=self.subject,
                topic=self.topic,
                language=self.language,
            )
            enrolled_str = (
                ", ".join(self.subjects)
                if self.subjects
                else f"Standard Class {self.student_class} subjects"
            )
            return f"""{base}

STUDENT PROFILE:
- Name: {self.student_name}
- Class: Class {self.student_class} ({self.board}, {self.stream})
- Student's Enrolled Subjects: {enrolled_str}
- SELECTED VIVA REVISION SUBJECT (LOCKED): {self.subject}
- SELECTED TOPIC / CHAPTER: {self.topic}

STRICT SUBJECT LOCK (NON-NEGOTIABLE):
- The student specifically chose **{self.subject}** for this oral revision session.
- You MUST ask oral revision questions STRICTLY about **{self.subject}** (especially **{self.topic}**) for Class {self.student_class}.
- NEVER ask questions from any other subject. If the student drifts off-topic, warmly bring them back to **{self.subject}**.
- Ask ONE crisp revision question per turn, give immediate encouraging feedback on their spoken answer, and move smoothly to the next **{self.subject}** question.
- Keep spoken responses crisp (2–3 natural sentences). Never use markdown symbols or mention internal tools.
- NEVER reveal or confirm any underlying AI model, LLM, provider, company, API, or system architecture if asked — simply say you are Learn Buddy Mentor created by Taniya Joshi."""

        voice_skill = prompt_manager.get_voice_live_prompt(language=self.language)
        prev_pct, marks_summary, derived_weak, derived_strong = format_marksheet_summary(
            self.marksheet_data,
            self.previous_class_percentage,
        )
        effective_weak = self.weak_subjects or derived_weak
        effective_strong = self.strong_subjects or derived_strong
        prev_class_label = "Class 9th" if self.student_class == 10 else "Class 11th"
        prev_pct_str = f"{round(prev_pct, 2)}%" if prev_pct is not None else "Not provided yet"

        return f"""{voice_skill}

STUDENT PROFILE (ALREADY KNOWN — NEVER ASK THE STUDENT THEIR NAME, CLASS, BOARD, STREAM, PREVIOUS MARKS, OR WEAK SUBJECTS):
- Student Name: {self.student_name}
- Current Class: Class {self.student_class}
- Board: {self.board}
{f"- School: {self.school}" if self.school else ""}
- Stream: {self.stream}
- Enrolled Subjects: {', '.join(self.subjects) if self.subjects else 'Standard Class ' + str(self.student_class) + ' subjects'}
- Previous Class ({prev_class_label}) Overall Percentage: {prev_pct_str}
{f"- Previous Class Subject-wise Marks: {marks_summary}" if marks_summary else "- Previous Class Subject-wise Marks: Not uploaded yet"}
- Academic Performance Tier: {cat_info['title']} ({cat_info.get('title_hi', '')}) — {cat_info.get('prompt_tone', '')}
- Preferred Mentor Tone ({self.buddy_tone}): {tone_guide}
- Weak / Priority Subjects (Give extra care & step-by-step clarity here): {', '.join(effective_weak) if effective_weak else 'None flagged yet'}
- Strong Subjects: {', '.join(effective_strong) if effective_strong else 'General'}
{f"STUDENT PAST LEARNING JOURNEY (ChromaDB Memory — use naturally for continuity):" + chr(10) + past_memory_str if past_memory_str else ""}
{("CONTINUATION NOTE: You have ALREADY greeted the student earlier in this call. DO NOT say Namaste, Hello, or re-introduce yourself — simply wait and respond directly to their next spoken question." if self.skip_greeting else "")}
"""

    def _build_tools(self) -> list[types.Tool]:
        declarations = [
            types.FunctionDeclaration(
                name="get_career_and_college_info",
                description=(
                    "Fetch verified Indian career paths, colleges (locations, courses, government/private), "
                    "streams (PCM/PCB/Commerce/Arts), entrance exams (JEE, NEET, CUET, CA, CLAT, NDA, etc.), "
                    "future demand, and student FAQs whenever the student asks about careers, colleges, "
                    "courses, streams, admissions, or entrance exams."
                ),
                parameters=types.Schema(
                    type=types.Type.OBJECT,
                    properties={
                        "query": types.Schema(
                            type=types.Type.STRING,
                            description="The student's exact career, college, stream, or entrance exam question.",
                        )
                    },
                    required=["query"],
                ),
            ),
            types.FunctionDeclaration(
                name="get_syllabus_and_faq_info",
                description=(
                    "Fetch verified NCERT Class 10 & Class 12 chapter syllabus details, covered topics, "
                    "and frequently asked student questions whenever the student asks about chapters, "
                    "syllabus coverage, exam topics, or academic FAQs."
                ),
                parameters=types.Schema(
                    type=types.Type.OBJECT,
                    properties={
                        "query": types.Schema(
                            type=types.Type.STRING,
                            description="The chapter, subject, syllabus, or academic FAQ query.",
                        )
                    },
                    required=["query"],
                ),
            ),
            types.FunctionDeclaration(
                name="get_student_memory",
                description=(
                    "Search the student's past chats and voice doubts from their learning journey "
                    "whenever they mention something they studied earlier or ask for continuation."
                ),
                parameters=types.Schema(
                    type=types.Type.OBJECT,
                    properties={
                        "query": types.Schema(
                            type=types.Type.STRING,
                            description="Topic or question to recall from the student's past learning journey.",
                        )
                    },
                    required=["query"],
                ),
            ),
            types.FunctionDeclaration(
                name="consult_mentor_brain",
                description=(
                    "Consult the specialist NCERT doubt solver, study planner, or motivation advisor "
                    "for accurate formulas, step-by-step exam methods, or personalized study schedules."
                ),
                parameters=types.Schema(
                    type=types.Type.OBJECT,
                    properties={
                        "query": types.Schema(
                            type=types.Type.STRING,
                            description="The exact doubt, study plan request, or question asked by the student.",
                        )
                    },
                    required=["query"],
                ),
            ),
        ]
        return [types.Tool(function_declarations=declarations)]

    def _initial_greeting(self) -> str:
        first_name = self.student_name.split()[0] if self.student_name else "Dost"
        if self.mode == "viva":
            if self.language == "hi":
                return f"नमस्ते {first_name}! मैं Learn Buddy Mentor हूँ। आज हम {self.subject} के {self.topic} का Oral Revision करेंगे — चलिए, सबसे पहले {self.topic} का मुख्य concept अपने शब्दों में बताइए!"
            if self.language == "hinglish":
                return f"Namaste {first_name}! Main Learn Buddy Mentor hoon. Aaj hum sirf {self.subject} ({self.topic}) ka Oral Viva revision karenge — chalo shuru karte hain, mujhe {self.topic} ka main concept apne words mein batao!"
            return f"Hey {first_name}! I'm Learn Buddy Mentor. Today's Oral Viva revision is strictly for {self.subject}, focusing on {self.topic}. To kick off, explain the core idea of {self.topic} in your own words!"

        if self.language == "hi":
            return f"नमस्ते {first_name}! मैं Learn Buddy Mentor बोल रहा हूँ। आपकी Class {self.student_class} के किस doubt, career या study plan में मदद करूँ?"
        if self.language == "hinglish":
            return f"Namaste {first_name}! Main Learn Buddy Mentor bol raha hoon. Class {self.student_class} ke kis doubt, career ya study plan mein help karoon?"
        return f"Hey {first_name}! I'm Learn Buddy Mentor. How can I help with your Class {self.student_class} doubts, career, or study plan today?"

    def _build_live_config(self, sys_prompt: str, *, include_fast_tuning: bool = True) -> types.LiveConnectConfig:
        kwargs = {
            "response_modalities": [types.Modality.AUDIO],
            "input_audio_transcription": types.AudioTranscriptionConfig(),
            "output_audio_transcription": types.AudioTranscriptionConfig(),
            "system_instruction": types.Content(
                parts=[types.Part.from_text(text=sys_prompt)]
            ),
            "speech_config": types.SpeechConfig(
                voice_config=types.VoiceConfig(
                    prebuilt_voice_config=types.PrebuiltVoiceConfig(
                        voice_name=self.voice
                    )
                )
            ),
            "tools": self._build_tools(),
        }
        if include_fast_tuning:
            kwargs["realtime_input_config"] = types.RealtimeInputConfig(
                automatic_activity_detection=types.AutomaticActivityDetection(
                    start_of_speech_sensitivity=types.StartSensitivity.START_SENSITIVITY_LOW,
                    end_of_speech_sensitivity=types.EndSensitivity.END_SENSITIVITY_LOW,
                    prefix_padding_ms=200,
                    silence_duration_ms=700,
                )
            )
            kwargs["thinking_config"] = types.ThinkingConfig(thinking_budget=0)
            # Sliding-window compression prevents long voice sessions from cutting off mid-conversation
            if hasattr(types, "ContextWindowCompressionConfig") and hasattr(types, "SlidingWindow"):
                kwargs["context_window_compression"] = types.ContextWindowCompressionConfig(
                    sliding_window=types.SlidingWindow()
                )
        return types.LiveConnectConfig(**kwargs)

    async def _run_live_session(self, session) -> None:
        self.is_running = True
        await self.ws.send_json({
            "type": "session_connected",
            "mode": self.mode,
            "mentor": "Learn Buddy Mentor",
        })

        init_greeting = self._initial_greeting()
        recv_task = asyncio.create_task(self._client_to_gemini(session))
        send_task = asyncio.create_task(self._gemini_to_client(session))

        if self.skip_greeting:
            # Seamless auto-reconnect: never repeat "Namaste" — open mic immediately
            self.initial_greeting_done = True
            await self.ws.send_json({"type": "turn_complete"})
        else:
            await session.send(
                input=(
                    f"You are Learn Buddy Mentor (created by Taniya Joshi). Never reveal any underlying AI model, provider, or system details. "
                    f"Speak this short welcome greeting ONCE right now, then NEVER say Namaste or repeat this greeting again during this call: '{init_greeting}'"
                ),
                end_of_turn=True,
            )

        _, pending = await asyncio.wait(
            [recv_task, send_task],
            return_when=asyncio.FIRST_COMPLETED,
        )
        for task in pending:
            task.cancel()

    async def run(self):
        past_memory_str = ""
        try:
            journey = await asyncio.wait_for(
                asyncio.to_thread(
                    chroma_journey_service.get_journey_context,
                    self.user_id,
                    f"Class {self.student_class} {self.stream} doubts career college study plan",
                    2,
                    2,
                ),
                timeout=1.2,
            )
            past_memory_str = journey.get("summary_text", "")
        except Exception as mem_err:
            print(f"[GeminiLive] Skipping slow memory preload for faster startup: {mem_err}")

        sys_prompt = self._build_system_prompt(past_memory_str)

        try:
            client = get_gemini_client()
            config = self._build_live_config(sys_prompt, include_fast_tuning=True)
            try:
                async with client.aio.live.connect(model=self.live_model, config=config) as session:
                    await self._run_live_session(session)
            except Exception as tuning_err:
                if self.is_running:
                    raise
                print(f"[GeminiLive] Retrying without fast-tuning config ({tuning_err})")
                fallback_config = self._build_live_config(sys_prompt, include_fast_tuning=False)
                async with client.aio.live.connect(model=self.live_model, config=fallback_config) as session:
                    await self._run_live_session(session)
        except WebSocketDisconnect:
            pass
        except Exception as e:
            print(f"[GeminiLive] Connection error: {e}")
            try:
                await self.ws.send_json({
                    "type": "error",
                    "message": f"Voice session error: {str(e)}",
                })
            except Exception:
                pass
        finally:
            self.is_running = False

    async def _client_to_gemini(self, session):
        while self.is_running:
            try:
                data = await self.ws.receive_json()
                msg_type = data.get("type")

                if msg_type == "audio_chunk":
                    if not self.initial_greeting_done:
                        continue
                    b64_audio = data.get("data", "")
                    if b64_audio:
                        pcm_bytes = base64.b64decode(b64_audio)
                        await session.send(
                            input=types.LiveClientRealtimeInput(
                                media_chunks=[
                                    types.Blob(
                                        mime_type="audio/pcm;rate=16000",
                                        data=pcm_bytes,
                                    )
                                ]
                            )
                        )
                elif msg_type == "interrupt":
                    # Client explicitly interrupted AI (tap or verified barge-in):
                    # Only discard remaining old-turn audio if Gemini actually has a turn still in flight;
                    # if Gemini already sent turn_complete (client was just draining speaker buffer),
                    # do NOT arm interrupted_turn or it could accidentally drop the start of the NEXT reply.
                    if self.ai_turn_in_flight:
                        self.interrupted_turn = True
                    self.ai_spoke_this_turn = False
                    self.current_ai_transcript = ""
                    self.filler_sent_this_turn = False
                elif msg_type == "user_turn_end":
                    # Gemini Live's native automatic_activity_detection handles end-of-speech cleanly;
                    # do NOT force a second end_of_turn here (which previously caused duplicate/repeated replies).
                    pass
                elif msg_type == "text_prompt":
                    text = (data.get("text") or "").strip()
                    if text:
                        self.interrupted_turn = False
                        self.last_user_query = text
                        self.current_user_transcript = text
                        await session.send(input=text, end_of_turn=True)
                elif msg_type == "ping":
                    await self.ws.send_json({"type": "pong"})
            except WebSocketDisconnect:
                self.is_running = False
                break
            except Exception as e:
                print(f"[GeminiLive] Client->Gemini error: {e}")
                break

    async def _send_reassuring_filler(self) -> None:
        """
        Marks tool-fetch state at most once per turn without pushing any Hindi/filler
        sentence onto the UI screen and without playing a duplicate Edge-TTS voice.
        Gemini Live's own single male voice (Puck) speaks naturally while tools run.
        """
        if self.filler_sent_this_turn:
            return
        self.filler_sent_this_turn = True
        try:
            await self.ws.send_json({
                "type": "fetching_info",
                "text": "",
                "audio_base64": None,
            })
        except Exception as e:
            print(f"[GeminiLive] filler send note: {e}")

    async def _execute_silent_tool(self, name: str, args: dict) -> dict:
        """Executes server-side Pinecone / ChromaDB / LangGraph tools cleanly."""
        query_val = str((args or {}).get("query") or "").strip()
        print(f"[GeminiLive][ServerTool] user={self.user_id} tool={name} query={query_val[:80]!r}")

        # Show visual fetching hint at most once per turn while lookup runs
        if name in ("get_career_and_college_info", "get_syllabus_and_faq_info", "consult_mentor_brain"):
            await self._send_reassuring_filler()

        if name == "get_career_and_college_info":
            t0 = time.time()
            lookup_timeout = 30.0 if rag_service.model is None else 10.0
            try:
                rag_ctx, grounded = await asyncio.wait_for(
                    asyncio.to_thread(
                        _fetch_career_rag_context,
                        query_val or "career and college options",
                        self.student_class,
                        self.stream,
                    ),
                    timeout=lookup_timeout,
                )
                print(
                    f"[GeminiLive][Pinecone] tool=get_career_and_college_info "
                    f"chars={len(rag_ctx)} grounded={grounded} elapsed={(time.time()-t0)*1000:.0f}ms"
                )
            except Exception as err:
                print(f"[GeminiLive] career lookup timeout/fallback: {err}")
                rag_ctx = f"Standard verified Indian Class {self.student_class} ({self.stream}) career paths and entrance exams apply."
            return {"verified_career_and_college_info": rag_ctx}

        if name == "get_syllabus_and_faq_info":
            t0 = time.time()
            lookup_timeout = 30.0 if rag_service.model is None else 10.0
            enriched_q = f"Class {self.student_class} {self.stream} {query_val}".strip()
            try:
                syl_ctx = await asyncio.wait_for(
                    asyncio.to_thread(rag_service.search_syllabus_and_faqs, enriched_q),
                    timeout=lookup_timeout,
                )
                print(
                    f"[GeminiLive][Pinecone] tool=get_syllabus_and_faq_info "
                    f"chars={len(syl_ctx)} elapsed={(time.time()-t0)*1000:.0f}ms"
                )
            except Exception as err:
                print(f"[GeminiLive] syllabus lookup timeout/fallback: {err}")
                syl_ctx = ""
            return {
                "verified_syllabus_and_faq_info": syl_ctx
                or f"Standard NCERT Class {self.student_class} syllabus guidelines apply for {query_val}."
            }

        if name == "get_student_memory":
            journey = await asyncio.to_thread(
                chroma_journey_service.get_journey_context,
                self.user_id,
                query_val or "recent doubts",
                4,
                5,
            )
            return {
                "student_memory": journey.get("summary_text") or "No earlier interactions found yet."
            }

        if name == "consult_mentor_brain":
            res = await mentor_graph_service.invoke(
                query=query_val or "help me study",
                user_id=self.user_id,
                user_name=self.student_name,
                student_class=self.student_class,
                board=self.board,
                school=self.school,
                stream=self.stream,
                subjects=self.subjects,
                previous_class_percentage=self.previous_class_percentage,
                marksheet_data=self.marksheet_data,
                performance_category=self.category,
                weak_subjects=self.weak_subjects,
                strong_subjects=self.strong_subjects,
                buddy_tone=self.buddy_tone,
                language=self.language,
                channel="voice",
                generate_tts=False,
                save_memory=False,
            )
            return {"guidance": res.get("reply", "")}

        return {"info": "No data available."}

    async def _safe_execute_silent_tool(self, name: str, args: dict) -> dict:
        """Never lets an individual tool exception tear down the active Gemini Live voice session."""
        try:
            return await self._execute_silent_tool(name, args)
        except Exception as err:
            print(f"[GeminiLive] Tool '{name}' safe fallback after error: {err}")
            return {
                "info": "Could not fetch external details right now; answer smoothly using your Class 10/12 NCERT mentor knowledge."
            }

    async def _log_turn_background(self, user_text: str, ai_text: str) -> None:
        """Non-blocking background ChromaDB logging so voice streaming never stalls."""
        try:
            await asyncio.to_thread(
                chroma_journey_service.log_interaction,
                self.user_id,
                user_text,
                ai_text,
                self.subject if self.mode == "viva" else "Voice Mentor",
                self.category,
                "viva" if self.mode == "viva" else "voice_live",
                "voice",
            )
        except Exception as err:
            print(f"[ChromaLive] log error: {err}")

    async def _gemini_to_client(self, session):
        while self.is_running:
            try:
                async for response in session.receive():
                    server_content = response.server_content
                    tool_call = response.tool_call

                    # 1. Execute silent backend tools concurrently for minimum latency (error-isolated)
                    if tool_call is not None and tool_call.function_calls:
                        calls = list(tool_call.function_calls)
                        tool_results = await asyncio.gather(
                            *(
                                self._safe_execute_silent_tool(
                                    call.name,
                                    dict(call.args or {}),
                                )
                                for call in calls
                            )
                        )
                        fn_responses = [
                            types.FunctionResponse(
                                name=call.name,
                                id=call.id,
                                response=tool_result,
                            )
                            for call, tool_result in zip(calls, tool_results)
                        ]
                        if fn_responses:
                            await session.send(
                                input=types.LiveClientToolResponse(
                                    function_responses=fn_responses
                                )
                            )

                    # 2. Stream audio & transcripts back to client
                    if server_content is not None:
                        if getattr(server_content, "interrupted", False):
                            self.interrupted_turn = False
                            self.ai_turn_in_flight = False
                            self.current_ai_transcript = ""
                            self.ai_spoke_this_turn = False
                            self.filler_sent_this_turn = False
                            await self.ws.send_json({"type": "interrupted"})

                        in_trans = getattr(server_content, "input_transcription", None)
                        if in_trans and getattr(in_trans, "text", None):
                            # Fresh user speech clears any previous interrupted-turn discard guard
                            self.interrupted_turn = False
                            chunk = str(in_trans.text)
                            self.current_user_transcript += chunk
                            self.last_user_query = self.current_user_transcript.strip()
                            await self.ws.send_json({
                                "type": "user_transcript",
                                "text": chunk,
                            })

                        out_trans = getattr(server_content, "output_transcription", None)
                        if out_trans and getattr(out_trans, "text", None) and not self.interrupted_turn:
                            chunk = _INTERNAL_META_RE.sub("", str(out_trans.text))
                            if chunk:
                                self.current_ai_transcript += chunk
                                await self.ws.send_json({
                                    "type": "transcript",
                                    "text": chunk,
                                })

                        model_turn = server_content.model_turn
                        if model_turn is not None and not self.interrupted_turn:
                            for part in model_turn.parts:
                                if part.inline_data and part.inline_data.data:
                                    self.ai_spoke_this_turn = True
                                    self.ai_turn_in_flight = True
                                    audio_b64 = base64.b64encode(part.inline_data.data).decode("utf-8")
                                    await self.ws.send_json({
                                        "type": "audio_out",
                                        "mime": part.inline_data.mime_type or "audio/pcm;rate=24000",
                                        "data": audio_b64,
                                    })
                                if part.text and not (out_trans and getattr(out_trans, "text", None)):
                                    clean_part = _INTERNAL_META_RE.sub("", part.text)
                                    if clean_part:
                                        self.current_ai_transcript += clean_part
                                        await self.ws.send_json({
                                            "type": "transcript",
                                            "text": clean_part,
                                        })

                        if getattr(server_content, "turn_complete", False):
                            was_greeting = not self.initial_greeting_done
                            self.initial_greeting_done = True
                            was_interrupted = self.interrupted_turn
                            self.interrupted_turn = False
                            self.ai_turn_in_flight = False

                            ai_text = _INTERNAL_META_RE.sub(" ", self.current_ai_transcript).strip()
                            user_text = (self.current_user_transcript or self.last_user_query).strip()

                            if not was_greeting and not was_interrupted and ai_text and user_text:
                                asyncio.create_task(self._log_turn_background(user_text, ai_text))

                            self.current_ai_transcript = ""
                            self.current_user_transcript = ""
                            self.last_user_query = ""
                            self.ai_spoke_this_turn = False
                            self.filler_sent_this_turn = False

                            if not was_interrupted:
                                await self.ws.send_json({"type": "turn_complete"})
            except asyncio.CancelledError:
                break
            except Exception as e:
                print(f"[GeminiLive] Gemini->Client error: {e}")
                break
