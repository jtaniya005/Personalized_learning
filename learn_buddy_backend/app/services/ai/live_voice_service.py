import asyncio
import base64
import os
import json
from typing import Dict, Any, Optional
from fastapi import WebSocket, WebSocketDisconnect
from google import genai
from google.genai import types

from app.core.config import settings
from app.services.ai.gemini_service import get_gemini_client
from app.services.ai.rag_service import rag_service
from app.services.ai.prompt_manager import prompt_manager
from app.services.ai.chroma_service import chroma_journey_service

class UnifiedLiveAudioSession:
    """
    Gemini Live Audio Session for Learn Buddy Voice Mentor & Oral Viva ('Teach Buddy'):
    - Real-time bidirectional voice conversation
    - Pinecone Career Grounding tool access
    - Supports mode='mentor' and mode='viva' (with subject & topic)
    """
    def __init__(
        self,
        websocket: WebSocket,
        mode: str = "mentor",
        language: str = "hi",
        voice: str = "Puck",
        student_name: str = "Student",
        student_class: int = 10,
        stream: Optional[str] = None,
        category: str = "average",
        subject: Optional[str] = None,
        topic: Optional[str] = None,
    ):
        self.ws = websocket
        self.mode = mode
        self.language = language
        self.voice = voice
        self.student_name = student_name
        self.student_class = student_class
        self.stream = stream
        self.category = category
        self.subject = subject or "General Science"
        self.topic = topic or "Core Concepts"
        self.live_model = settings.GEMINI_LIVE_MODEL
        self.is_running = False
        self.last_user_query = ""
        self.current_ai_transcript = ""

    async def run(self):
        client = get_gemini_client()

        # Tool 1: Pinecone Career Guidance Tool
        career_tool = types.Tool(
            function_declarations=[
                types.FunctionDeclaration(
                    name="get_career_guidance",
                    description="Call this whenever the student asks about careers, future jobs, college options, entrance exams, or streams. Returns real grounded career options from Pinecone database.",
                    parameters=types.Schema(
                        type=types.Type.OBJECT,
                        properties={
                            "query": types.Schema(
                                type=types.Type.STRING,
                                description="The specific career topic, stream, or question asked by the student."
                            )
                        },
                        required=["query"]
                    )
                )
            ]
        )

        # Retrieve student's previous ChromaDB learning & doubt history
        past_interactions = chroma_journey_service.retrieve_past_context(
            user_id=self.student_name,
            current_query=f"{self.student_name} Class {self.student_class} doubts and career options",
            n_results=3
        )
        past_memory_str = ""
        if past_interactions:
            past_memory_str = "\n".join([
                f"- Past conversation: {r.get('interaction', '')}" for r in past_interactions
            ])

        if self.mode == "viva":
            sys_prompt = f"""{prompt_manager.get_viva_system_prompt(self.subject, self.topic, language=self.language)}

STUDENT PROFILE:
- Name: {self.student_name}
- Class: Class {self.student_class} ({self.stream or 'General'})
- Viva Subject: {self.subject}
- Viva Topic: {self.topic}
Keep spoken responses short (2-3 sentences), warm, and ask one crisp cross-question per turn!"""
        else:
            sys_prompt = f"""{prompt_manager.get_unified_mentor_prompt(language=self.language)}

STUDENT CONTEXT & PERSONAL PROFILE:
- Student Name: {self.student_name}
- Current Class: Class {self.student_class}
- Stream: {self.stream or 'General'}
- Performance Tier: {self.category}
{f"PAST CHAT & LEARNING MEMORY (Stored in ChromaDB):" + chr(10) + past_memory_str if past_memory_str else ""}

You are Midnight Skipper, the ultimate AI Career & Study Mentor created exclusively by Amit Singh (AI Engineer at freekey).
Your mission is to guide students with deep clarity on every aspect:
1. Stream & Career Options: Engineering (JEE/IITs/NITs), Medical (NEET/MBBS), Commerce (CA, CS, B.Com, IPMAT), Humanities (CLAT, UPSC, Design, NDA).
2. Entrance Exams & Roadmaps: Eligibility, exam patterns, top colleges, realistic cutoffs, syllabus tips.
3. Problem Solving: When students are confused, stressed, or scoring low, give clear step-by-step strategies and inspiring boosts.
4. Silence & Tool Grounding: Silently call 'get_career_guidance' whenever career queries come up. Never describe tool actions out loud.
5. Humor & Polite Re-asking: If the student speaks unclearly, muffled, or you could not hear them properly, reply politely with light comedy: "Sorry yaar, maine theek se suna nahi! Kya tum phir se repeat karoge? Kya karun yaar, main bhi thoda dhyan bhatak gaya tha! 😄". Keep them entertained and smiling!
Keep spoken responses warm, friendly, concise (2-3 sentences per turn), and encouraging!"""

        config = types.LiveConnectConfig(
            response_modalities=[types.Modality.AUDIO],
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
            tools=[career_tool]
        )

        try:
            async with client.aio.live.connect(model=self.live_model, config=config) as session:
                self.is_running = True
                await self.ws.send_json({
                    "type": "session_connected",
                    "mode": self.mode,
                    "model": self.live_model,
                })

                self.initial_greeting_done = False
                if self.mode == "viva":
                    if self.language == "hi":
                        init_greeting_prompt = f"नमस्ते {self.student_name}! आज Teach Buddy Oral Viva में आपका स्वागत है। आज का टॉपिक है {self.subject} से {self.topic}। चलिए, इसे मुझे अपने शब्दों में समझाइए!"
                    elif self.language == "hinglish":
                        init_greeting_prompt = f"Namaste {self.student_name}! Welcome to Teach Buddy Oral Viva! Aaj aap mujhe {self.subject} ka topic '{self.topic}' apne words me explain kijiye. Ready? Shuru karo!"
                    else:
                        init_greeting_prompt = f"Hello {self.student_name}! Welcome to Teach Buddy Oral Viva. Today you are the teacher for {self.topic} in {self.subject}. Go ahead and explain the core concept in your own words!"
                elif self.language == "hi":
                    init_greeting_prompt = f"नमस्ते {self.student_name}! मैं आपका पर्सनल मेंटर मिडनाइट स्किपर हूँ। Life is just like a race — जो कभी रुकते नहीं, वही इतिहास रचते हैं! तो चलिए शुरू करते हैं, आज हम कौन सा टॉपिक या करियर डिस्कस करें?"
                elif self.language == "hinglish":
                    init_greeting_prompt = f"Namaste {self.student_name}! Main hoon aapka personal mentor Midnight Skipper. Life is just like a race — champions never stop, they keep moving! To chaliye shuru karte hain, kya help chahiye aaj?"
                else:
                    init_greeting_prompt = f"Hello {self.student_name}! I am your personal mentor Midnight Skipper. Life is just like a race — those who keep moving forward create history! Let's get started, what would you like to explore today?"

                recv_task = asyncio.create_task(self._browser_to_gemini(session))
                send_task = asyncio.create_task(self._gemini_to_browser(session))

                # Immediately prompt Gemini to speak the first greeting exactly
                await session.send(input=f"You are Midnight Skipper. Say this exact greeting out loud to welcome the user, and do not introduce yourself with any other name: '{init_greeting_prompt}'", end_of_turn=True)

                done, pending = await asyncio.wait(
                    [recv_task, send_task],
                    return_when=asyncio.FIRST_COMPLETED
                )

                for task in pending:
                    task.cancel()

        except Exception as e:
            print(f"[GeminiLive] Connection error: {e}")
            await self.ws.send_json({"type": "error", "message": f"Gemini Live session error: {str(e)}"})
        finally:
            self.is_running = False

    async def _browser_to_gemini(self, session):
        while self.is_running:
            try:
                data = await self.ws.receive_json()
                msg_type = data.get("type")

                if msg_type == "audio_chunk":
                    if not getattr(self, "initial_greeting_done", False):
                        continue
                    b64_audio = data.get("data", "")
                    if b64_audio:
                        pcm_bytes = base64.b64decode(b64_audio)
                        await session.send(
                            input=types.LiveClientRealtimeInput(
                                media_chunks=[
                                    types.Blob(
                                        mime_type="audio/pcm;rate=16000",
                                        data=pcm_bytes
                                    )
                                ]
                            )
                        )
                elif msg_type == "user_turn_end":
                    # Instant turn detection: client detected user finished speaking (sub-second response)
                    try:
                        await session.send(end_of_turn=True)
                    except Exception as err:
                        print(f"[GeminiLive] end_of_turn error: {err}")
                elif msg_type == "text_prompt":
                    text = data.get("text", "")
                    if text:
                        self.last_user_query = text
                        await session.send(input=text, end_of_turn=True)
                elif msg_type == "ping":
                    await self.ws.send_json({"type": "pong"})
            except WebSocketDisconnect:
                self.is_running = False
                break
            except Exception as e:
                print(f"[GeminiLive] Error forwarding audio to Gemini: {e}")
                break

    async def _gemini_to_browser(self, session):
        while self.is_running:
            try:
                async for response in session.receive():
                    server_content = response.server_content
                    tool_call = response.tool_call

                    # 1. Execute Pinecone Career Guidance Tool call
                    if tool_call is not None:
                        for call in tool_call.function_calls:
                            if call.name == "get_career_guidance":
                                query_val = str(call.args.get("query", "engineering"))
                                print(f"[GeminiLive] Querying Pinecone for: {query_val}")
                                matches = rag_service.query_namespace(query_val, namespace="careers", top_k=3)
                                result_text = ""
                                if matches:
                                    items = []
                                    for m in matches:
                                        meta = m.get("metadata", {})
                                        title = meta.get("career_title", meta.get("title", ""))
                                        desc = meta.get("description", meta.get("text", ""))
                                        exams = meta.get("entrance_exams", "")
                                        items.append(f"{title}: {desc} (Exams: {exams})")
                                    result_text = "\n".join(items)
                                else:
                                    result_text = "Standard paths: B.Tech, MBBS, B.Com, BA, CA, NDA."

                                await self.ws.send_json({
                                    "type": "tool_executed",
                                    "tool": "get_career_guidance",
                                    "query": query_val,
                                })

                                # Send tool response back to Gemini
                                await session.send(
                                    input=types.LiveClientToolResponse(
                                        function_responses=[
                                            types.FunctionResponse(
                                                name=call.name,
                                                id=call.id,
                                                response={"careers": result_text}
                                            )
                                        ]
                                    )
                                )

                    # 2. Audio & Transcript streaming to frontend
                    if server_content is not None:
                        if getattr(server_content, "interrupted", False):
                            await self.ws.send_json({"type": "interrupted"})

                        model_turn = server_content.model_turn
                        if model_turn is not None:
                            for part in model_turn.parts:
                                if part.inline_data and part.inline_data.data:
                                    audio_b64 = base64.b64encode(part.inline_data.data).decode("utf-8")
                                    await self.ws.send_json({
                                        "type": "audio_out",
                                        "mime": part.inline_data.mime_type or "audio/pcm;rate=24000",
                                        "data": audio_b64
                                    })
                                if part.text:
                                    self.current_ai_transcript += part.text
                                    await self.ws.send_json({
                                        "type": "transcript",
                                        "text": part.text
                                    })

                        if getattr(server_content, "turn_complete", False):
                            self.initial_greeting_done = True
                            if self.current_ai_transcript.strip():
                                try:
                                    chroma_journey_service.log_interaction(
                                        user_id=self.student_name,
                                        query=self.last_user_query or "Voice question on studies & career",
                                        response=self.current_ai_transcript.strip(),
                                        subject="Voice AI Session",
                                        category=self.category
                                    )
                                except Exception as err:
                                    print(f"[ChromaLive] log error: {err}")
                                self.current_ai_transcript = ""
                                self.last_user_query = ""

                            await self.ws.send_json({
                                "type": "turn_complete",
                            })
            except asyncio.CancelledError:
                break
            except Exception as e:
                print(f"[GeminiLive] Error receiving from Gemini Live: {e}")
                break
