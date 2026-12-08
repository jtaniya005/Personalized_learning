import asyncio
import base64
import re
from typing import Dict, List, Optional

from fastapi import WebSocket, WebSocketDisconnect
from google.genai import types

from app.core.config import settings
from app.services.ai.categorization_service import CATEGORIES
from app.services.ai.chroma_service import chroma_journey_service
from app.services.ai.gemini_service import TONE_INSTRUCTIONS, gemini_mentor_service, get_gemini_client
from app.services.ai.mentor_graph import _fetch_career_rag_context, mentor_graph_service
from app.services.ai.prompt_manager import prompt_manager
from app.services.ai.rag_service import rag_service

_INTERNAL_META_RE = re.compile(
    r"(?:\s*[\(\[]\s*(?:switched\s+to|intent|node|mode|routing|tool|background)[^\]\)]*[\)\]]\s*)",
    re.IGNORECASE,
)

# Reassuring spoken filler lines played immediately when accessing Pinecone knowledge
# so the student never feels any awkward silence or delay.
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
        category: str = "average",
        weak_subjects: Optional[List[str]] = None,
        strong_subjects: Optional[List[str]] = None,
        buddy_tone: str = "friendly",
        subject: Optional[str] = None,
        topic: Optional[str] = None,
    ):
        self.ws = websocket
        self.mode = mode or "mentor"
        self.language = language or "hi"
        self.voice = voice or "Puck"
        self.student_name = (student_name or "Student").strip()
        self.user_id = str(user_id or self.student_name or "guest_student").strip()
        self.student_class = int(student_class or 10)
        self.board = board or "CBSE"
        self.school = school or ""
        self.stream = stream or ("General (Class 10)" if self.student_class == 10 else "Science")
        self.subjects = list(subjects or [])
        self.category = category or "average"
        self.weak_subjects = list(weak_subjects or [])
        self.strong_subjects = list(strong_subjects or [])
        self.buddy_tone = buddy_tone or "friendly"
        self.subject = subject or "General Science"
        self.topic = topic or "Core Concepts"
        self.live_model = settings.GEMINI_LIVE_MODEL

        self.is_running = False
        self.initial_greeting_done = False
        self.last_user_query = ""
        self.current_user_transcript = ""
        self.current_ai_transcript = ""
        self.ai_spoke_this_turn = False

    def _build_system_prompt(self, past_memory_str: str) -> str:
        cat_info = CATEGORIES.get(self.category, CATEGORIES["average"])
        tone_guide = TONE_INSTRUCTIONS.get(self.buddy_tone, TONE_INSTRUCTIONS["friendly"])

        if self.mode == "viva":
            base = prompt_manager.get_viva_system_prompt(
                subject=self.subject,
                topic=self.topic,
                language=self.language,
            )
            return f"""{base}

STUDENT PROFILE:
- Name: {self.student_name}
- Class: Class {self.student_class} ({self.stream})
- Viva Subject: {self.subject}
- Viva Topic: {self.topic}
Keep spoken responses crisp (2-3 natural sentences), warm, and ask one sharp cross-question per turn. Never use markdown symbols or mention internal tools."""

        voice_skill = prompt_manager.get_voice_live_prompt(language=self.language)
        return f"""{voice_skill}

STUDENT PROFILE (ALREADY KNOWN — NEVER ASK THE STUDENT THEIR NAME, CLASS, BOARD OR STREAM):
- Student Name: {self.student_name}
- Current Class: Class {self.student_class}
- Board: {self.board}
{f"- School: {self.school}" if self.school else ""}
- Stream: {self.stream}
- Enrolled Subjects: {', '.join(self.subjects) if self.subjects else 'Standard Class ' + str(self.student_class) + ' subjects'}
- Academic Performance Tier: {cat_info['title']} ({cat_info.get('title_hi', '')}) — {cat_info.get('prompt_tone', '')}
- Preferred Mentor Tone ({self.buddy_tone}): {tone_guide}
- Weak / Priority Subjects: {', '.join(self.weak_subjects) if self.weak_subjects else 'None flagged yet'}
- Strong Subjects: {', '.join(self.strong_subjects) if self.strong_subjects else 'General'}
{f"STUDENT PAST LEARNING JOURNEY (ChromaDB Memory — use naturally for continuity):" + chr(10) + past_memory_str if past_memory_str else ""}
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
                return f"नमस्ते {first_name}! Teach Buddy Oral Viva में आपका स्वागत है। आज का टॉपिक है {self.subject} से {self.topic}। चलिए, इसे अपने शब्दों में समझाइए!"
            if self.language == "hinglish":
                return f"Namaste {first_name}! Welcome to Teach Buddy Oral Viva! Aaj aap mujhe {self.subject} ka topic {self.topic} apne words mein samjhaiye. Shuru karo!"
            return f"Hello {first_name}! Welcome to Teach Buddy Oral Viva. Today you are teaching me {self.topic} from {self.subject}. Go ahead and explain it in your own words!"

        if self.language == "hi":
            return f"नमस्ते {first_name}! मैं आपका Learn Buddy बोल रहा हूँ। आपकी Class {self.student_class} की तैयारी में आज किसी chapter का doubt clear करना है, career या college के बारे में जानना है, या study plan बनाना है? बेझिझक पूछो!"
        if self.language == "hinglish":
            return f"Namaste {first_name}! Main aapka Learn Buddy bol raha hoon. Aapki Class {self.student_class} ki preparation mein aaj koi doubt solve karna hai, career ya college ke baare mein jaanna hai, ya study plan banana hai? Bolo!"
        return f"Hey {first_name}! I'm Learn Buddy. Ready to help with your Class {self.student_class} doubts, careers, colleges, or study plan — what would you like to ask today?"

    async def run(self):
        client = get_gemini_client()

        journey = await asyncio.to_thread(
            chroma_journey_service.get_journey_context,
            self.user_id,
            f"Class {self.student_class} {self.stream} doubts career college study plan",
            3,
            4,
        )
        past_memory_str = journey.get("summary_text", "")
        sys_prompt = self._build_system_prompt(past_memory_str)

        config = types.LiveConnectConfig(
            response_modalities=[types.Modality.AUDIO],
            input_audio_transcription=types.AudioTranscriptionConfig(),
            output_audio_transcription=types.AudioTranscriptionConfig(),
            system_instruction=types.Content(
                parts=[types.Part.from_text(text=sys_prompt)]
            ),
            speech_config=types.SpeechConfig(
                voice_config=types.VoiceConfig(
                    prebuilt_voice_config=types.PrebuiltVoiceConfig(
                        voice_name=self.voice
                    )
                )
            ),
            tools=self._build_tools(),
        )

        try:
            async with client.aio.live.connect(model=self.live_model, config=config) as session:
                self.is_running = True
                await self.ws.send_json({
                    "type": "session_connected",
                    "mode": self.mode,
                    "model": self.live_model,
                })

                init_greeting = self._initial_greeting()
                recv_task = asyncio.create_task(self._client_to_gemini(session))
                send_task = asyncio.create_task(self._gemini_to_client(session))

                await session.send(
                    input=(
                        f"You are Learn Buddy. Warmly speak this short greeting to start the call, "
                        f"and wait for the student's question: '{init_greeting}'"
                    ),
                    end_of_turn=True,
                )

                _, pending = await asyncio.wait(
                    [recv_task, send_task],
                    return_when=asyncio.FIRST_COMPLETED,
                )
                for task in pending:
                    task.cancel()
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
                elif msg_type == "user_turn_end":
                    try:
                        await session.send(end_of_turn=True)
                    except Exception as err:
                        print(f"[GeminiLive] end_of_turn note: {err}")
                elif msg_type == "text_prompt":
                    text = (data.get("text") or "").strip()
                    if text:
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
        Immediately sends a reassuring spoken filler ("Main aapke liye behtar jankari juta raha hoon...")
        while Pinecone / LangGraph retrieves rich info, only if Gemini hasn't already spoken on this turn.
        """
        try:
            filler_text, filler_b64 = await get_cached_filler(self.language)
            await self.ws.send_json({
                "type": "fetching_info",
                "text": filler_text,
                "audio_base64": None if self.ai_spoke_this_turn else filler_b64,
            })
        except Exception as e:
            print(f"[GeminiLive] filler send note: {e}")

    async def _execute_silent_tool(self, name: str, args: dict) -> dict:
        """Executes server-side Pinecone / ChromaDB / LangGraph tools cleanly."""
        query_val = str((args or {}).get("query") or "").strip()
        print(f"[GeminiLive][ServerTool] user={self.user_id} tool={name} query={query_val[:80]!r}")

        # Immediately reassure the student while Pinecone / knowledge lookup runs
        if name in ("get_career_and_college_info", "get_syllabus_and_faq_info", "consult_mentor_brain"):
            await self._send_reassuring_filler()

        if name == "get_career_and_college_info":
            rag_ctx, _ = await asyncio.to_thread(
                _fetch_career_rag_context,
                query_val or "career and college options",
                self.student_class,
                self.stream,
            )
            return {"verified_career_and_college_info": rag_ctx}

        if name == "get_syllabus_and_faq_info":
            enriched_q = f"Class {self.student_class} {self.stream} {query_val}".strip()
            syl_ctx = await asyncio.to_thread(rag_service.search_syllabus_and_faqs, enriched_q)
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

    async def _gemini_to_client(self, session):
        while self.is_running:
            try:
                async for response in session.receive():
                    server_content = response.server_content
                    tool_call = response.tool_call

                    # 1. Execute silent backend tools (with instant reassuring filler!)
                    if tool_call is not None:
                        fn_responses = []
                        for call in tool_call.function_calls:
                            tool_result = await self._execute_silent_tool(
                                call.name,
                                dict(call.args or {}),
                            )
                            fn_responses.append(
                                types.FunctionResponse(
                                    name=call.name,
                                    id=call.id,
                                    response=tool_result,
                                )
                            )
                        if fn_responses:
                            await session.send(
                                input=types.LiveClientToolResponse(
                                    function_responses=fn_responses
                                )
                            )

                    # 2. Stream audio & transcripts back to client
                    if server_content is not None:
                        if getattr(server_content, "interrupted", False):
                            await self.ws.send_json({"type": "interrupted"})

                        in_trans = getattr(server_content, "input_transcription", None)
                        if in_trans and getattr(in_trans, "text", None):
                            chunk = str(in_trans.text)
                            self.current_user_transcript += chunk
                            self.last_user_query = self.current_user_transcript.strip()
                            await self.ws.send_json({
                                "type": "user_transcript",
                                "text": chunk,
                            })

                        out_trans = getattr(server_content, "output_transcription", None)
                        if out_trans and getattr(out_trans, "text", None):
                            chunk = _INTERNAL_META_RE.sub("", str(out_trans.text))
                            if chunk:
                                self.current_ai_transcript += chunk
                                await self.ws.send_json({
                                    "type": "transcript",
                                    "text": chunk,
                                })

                        model_turn = server_content.model_turn
                        if model_turn is not None:
                            for part in model_turn.parts:
                                if part.inline_data and part.inline_data.data:
                                    self.ai_spoke_this_turn = True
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

                            ai_text = _INTERNAL_META_RE.sub(" ", self.current_ai_transcript).strip()
                            user_text = (self.current_user_transcript or self.last_user_query).strip()

                            if not was_greeting and ai_text and user_text:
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

                            self.current_ai_transcript = ""
                            self.current_user_transcript = ""
                            self.last_user_query = ""
                            self.ai_spoke_this_turn = False

                            await self.ws.send_json({"type": "turn_complete"})
            except asyncio.CancelledError:
                break
            except Exception as e:
                print(f"[GeminiLive] Gemini->Client error: {e}")
                break
