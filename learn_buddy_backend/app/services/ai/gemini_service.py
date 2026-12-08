import os
import io
import re
import json
import base64
from typing import List, Dict, Any, Optional, AsyncGenerator

from google import genai
from google.genai import types
import edge_tts

from app.core.config import settings
from app.services.ai.rag_service import rag_service
from app.services.ai.categorization_service import CATEGORIES
from app.services.ai.prompt_manager import prompt_manager


def _resolve_sa_path() -> str:
    configured = settings.GCP_SERVICE_ACCOUNT_PATH
    if configured and os.path.exists(configured):
        return os.path.abspath(configured)
    backend_root = os.path.dirname(
        os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    )
    candidate = os.path.join(backend_root, os.path.basename(configured or "project-534aac59-9682-41a2-b0d-0ccc0840f05c.json"))
    return candidate


SA_PATH = _resolve_sa_path()
GCP_PROJECT_ID = settings.GCP_PROJECT_ID
GCP_LOCATION = settings.GCP_LOCATION
GEMINI_MODEL = settings.GEMINI_MODEL

# Edge-TTS voice mapping
VOICE_MAP = {
    "hi": "hi-IN-SwaraNeural",
    "hi-male": "hi-IN-MadhurNeural",
    "en": "en-US-JennyNeural",
    "en-male": "en-US-GuyNeural",
    "hinglish": "hi-IN-SwaraNeural",
}

TONE_INSTRUCTIONS = {
    "friendly": "Warm, supportive, approachable, like an elder sibling or friendly mentor who makes learning fun.",
    "strict": "Disciplined, exam-focused, structured, and rigorous — emphasize precision, board marking schemes, and time management.",
    "motivational": "High-energy, deeply inspiring, and confidence-boosting — celebrate effort, use uplifting metaphors, and push the student to aim high.",
}

_global_client = None


def get_gemini_client() -> genai.Client:
    """Returns singleton Google GenAI client authenticated via Vertex AI SA or API Key."""
    global _global_client
    if _global_client is None:
        sa_path = _resolve_sa_path()
        if os.path.exists(sa_path):
            os.environ["GOOGLE_APPLICATION_CREDENTIALS"] = sa_path
            _global_client = genai.Client(
                vertexai=True,
                project=settings.GCP_PROJECT_ID,
                location=settings.GCP_LOCATION,
            )
            print(f"[GeminiService] Initialized Vertex AI Client with SA: {sa_path}")
        else:
            api_key = settings.GEMINI_API_KEY or os.getenv("GEMINI_API_KEY", "")
            _global_client = genai.Client(api_key=api_key)
            print("[GeminiService] Initialized Gemini Client with API Key")
    return _global_client


def _extract_json_block(text: str) -> Any:
    """Safely extracts JSON object or array from an LLM response."""
    if not text:
        raise ValueError("Empty LLM response")
    cleaned = text.strip()
    fence_match = re.search(r"```(?:json)?\s*([\s\S]*?)```", cleaned, re.IGNORECASE)
    if fence_match:
        cleaned = fence_match.group(1).strip()
    return json.loads(cleaned)


class GeminiStudyMentorService:
    def __init__(self):
        self.model_name = settings.GEMINI_MODEL

    async def generate_response(
        self,
        query: str,
        user_name: str = "Student",
        student_class: int = 10,
        stream: Optional[str] = None,
        performance_category: str = "average",
        weak_subjects: Optional[List[str]] = None,
        past_interactions: Optional[List[Dict[str, Any]]] = None,
        language: str = "hi",
        buddy_tone: str = "friendly",
    ) -> Dict[str, Any]:
        """
        Generates personalized AI mentor response using Gemini 2.5 Flash,
        grounded in Pinecone vector career data, buddy_tone, and past ChromaDB memory.
        """
        client = get_gemini_client()
        cat_info = CATEGORIES.get(performance_category, CATEGORIES["average"])
        tone_guide = TONE_INSTRUCTIONS.get(buddy_tone or "friendly", TONE_INSTRUCTIONS["friendly"])
        q_lower = query.lower()

        # 1. Check for career query and retrieve Pinecone vector context
        pinecone_career_context = ""
        career_keywords = [
            "career", "future", "scope", "job", "college", "course", "stream",
            "kya banu", "options", "pcm", "pcb", "commerce", "arts", "engineering",
            "doctor", "medical", "btech", "ca", "upsc", "mba", "salary",
            "iit", "jee", "neet", "nda", "cuet", "entrance", "exam", "admission",
            "study plan", "padhai", "kaise karu", "kaise padhe", "guidance",
            "target", "score", "aim", "b.tech", "diploma", "pilot", "ias", "ips",
        ]
        is_career_query = any(k in q_lower for k in career_keywords)

        if is_career_query or "suggest" in q_lower:
            try:
                matches = rag_service.query_namespace(query, namespace="careers", top_k=4)
                if matches:
                    items = []
                    for m in matches:
                        meta = m.get("metadata", {})
                        title = meta.get("career_name") or meta.get("career_title") or meta.get("title", "")
                        stream_tag = meta.get("stream", "")
                        min_qual = meta.get("min_qualification", "")
                        exams = meta.get("entrance_exams", "")
                        overview = meta.get("text", meta.get("description", ""))
                        items.append(
                            f"★ Career: {title} (Stream: {stream_tag} | Min Qualification: {min_qual})\n"
                            f"  Entrance Exams: {exams}\n"
                            f"  Roadmap & Details:\n{overview[:600]}"
                        )
                    pinecone_career_context = "\n\n".join(items)
            except Exception as e:
                print(f"[warn] Pinecone career query failed: {e}")

        # 2. Build past interaction memory
        memory_summary = ""
        if past_interactions:
            past_texts = [p.get("metadata", {}).get("query", "") for p in past_interactions[:3]]
            memory_summary = f"Student's recent learning questions: {', '.join(filter(None, past_texts))}"

        # 3. Construct System Prompt tailored to student tier, tone & syllabus
        voice_ai_guidelines = prompt_manager.get_unified_mentor_prompt(language=language)

        system_prompt = f"""{voice_ai_guidelines}

STUDENT PROFILE (Personalized Learning Context):
- Name: {user_name}
- Current Class: Class {student_class}
- Stream: {stream or 'General'}
- Performance Category: {cat_info['title']} ({cat_info.get('title_hi', '')}) - {cat_info.get('description', '')}
- Preferred Mentor Tone ({buddy_tone}): {tone_guide}
- Focus Priority / Weaker Subjects: {', '.join(weak_subjects or ['None flagged'])}
{f"- Previous Doubts & Learning Journey: {memory_summary}" if memory_summary else ""}

PINECONE VERIFIED CAREER & EXAM GROUNDING DATA (Strictly use this real data for career advice):
{pinecone_career_context if pinecone_career_context else "Use standard CBSE/ICSE curriculum and verified Indian higher education paths (IIT-JEE, NEET, CUET, CA Foundation, CLAT, NDA)."}

IMPORTANT INSTRUCTIONS:
1. Address {user_name} warmly using the preferred mentor tone ({buddy_tone}).
2. Ground career advice in Pinecone data above.
3. For mathematical or scientific formulas, use clean Markdown and LaTeX notation ($...$ for inline, $$...$$ for display equations).
4. Keep explanations intuitive, structured with bold highlights and clean bullet points.
"""

        contents = [
            types.Content(role="user", parts=[types.Part.from_text(text=query)])
        ]
        config = types.GenerateContentConfig(
            system_instruction=system_prompt,
            temperature=0.7,
            max_output_tokens=1000,
        )

        response_text = ""
        try:
            res = client.models.generate_content(
                model=self.model_name,
                contents=contents,
                config=config,
            )
            response_text = res.text or "I'm here to help you study! What topic would you like to explore?"
        except Exception as e:
            print(f"[GeminiService] Error calling {self.model_name}: {e}")
            response_text = f"Hello {user_name}! I am your AI Mentor Buddy. Let's study together! (Model fallback: {e})"

        audio_base64 = None
        try:
            audio_bytes = await self.generate_speech_bytes(response_text[:350], language=language)
            if audio_bytes:
                audio_base64 = base64.b64encode(audio_bytes).decode("utf-8")
        except Exception as e:
            print(f"[GeminiService] Edge-TTS error: {e}")

        return {
            "reply": response_text,
            "audio_base64": audio_base64,
            "tts_provider": "edge_tts",
            "model_used": self.model_name,
            "career_grounded": bool(pinecone_career_context),
        }

    async def solve_image_doubt(
        self,
        image_bytes: bytes,
        mime_type: str = "image/jpeg",
        question: str = "Please solve this question step-by-step and explain the concept clearly.",
        user_name: str = "Student",
        student_class: int = 10,
        stream: Optional[str] = None,
        buddy_tone: str = "friendly",
        language: str = "en",
    ) -> Dict[str, Any]:
        """Multimodal Snap-a-Doubt solver using Gemini 2.5 Flash vision."""
        client = get_gemini_client()
        tone_guide = TONE_INSTRUCTIONS.get(buddy_tone or "friendly", TONE_INSTRUCTIONS["friendly"])
        lang_instruction = prompt_manager._get_language_instruction(language)

        system_prompt = (
            f"You are Learn Buddy, an expert Class {student_class} ({stream or 'General'}) board exam tutor.\n"
            f"Student Name: {user_name}. Tone: {tone_guide}\n"
            f"{lang_instruction}\n"
            "Inspect the uploaded question image carefully. Transcribe the problem briefly, then provide:\n"
            "1. **Concept & Formula Used** (use clean LaTeX math like $F = ma$ or $$x = \\frac{-b \\pm \\sqrt{b^2-4ac}}{2a}$$)\n"
            "2. **Step-by-Step Solution** (clear numbered steps)\n"
            "3. **Final Answer** & **Board Exam Tip** (common mistake to avoid)."
        )

        contents = [
            types.Content(
                role="user",
                parts=[
                    types.Part.from_bytes(data=image_bytes, mime_type=mime_type),
                    types.Part.from_text(text=question or "Solve this doubt step by step."),
                ],
            )
        ]
        config = types.GenerateContentConfig(
            system_instruction=system_prompt,
            temperature=0.4,
            max_output_tokens=1200,
        )

        try:
            res = client.models.generate_content(
                model=self.model_name,
                contents=contents,
                config=config,
            )
            reply = res.text or "Could not extract the question from the image. Please upload a clearer photo."
        except Exception as e:
            print(f"[GeminiService] Image doubt error: {e}")
            reply = (
                f"Hi {user_name}, I received your image doubt, but the vision model is currently unavailable ({e}). "
                "Please ensure the photo is clear and try again, or type the question directly!"
            )

        audio_base64 = None
        try:
            audio_bytes = await self.generate_speech_bytes(reply[:320], language=language)
            if audio_bytes:
                audio_base64 = base64.b64encode(audio_bytes).decode("utf-8")
        except Exception:
            pass

        return {
            "reply": reply,
            "audio_base64": audio_base64,
            "tts_provider": "edge_tts",
            "model_used": self.model_name,
        }

    async def transcribe_audio_query(self, audio_bytes: bytes, mime_type: str = "audio/wav") -> str:
        """Uses Gemini multimodal audio understanding to transcribe uploaded student voice audio."""
        client = get_gemini_client()
        try:
            contents = [
                types.Content(
                    role="user",
                    parts=[
                        types.Part.from_bytes(data=audio_bytes, mime_type=mime_type),
                        types.Part.from_text(
                            text="Transcribe exactly what the student said in this audio (keep Hindi/Hinglish/English as spoken). Return ONLY the transcript text."
                        ),
                    ],
                )
            ]
            res = client.models.generate_content(
                model=self.model_name,
                contents=contents,
                config=types.GenerateContentConfig(temperature=0.1, max_output_tokens=300),
            )
            transcript = (res.text or "").strip()
            if transcript:
                return transcript
        except Exception as e:
            print(f"[GeminiService] Audio transcription error: {e}")
        return ""

    async def generate_quiz(
        self,
        subject: str,
        chapter: str,
        student_class: int = 10,
        num_questions: int = 5,
        difficulty: str = "medium",
    ) -> List[Dict[str, Any]]:
        """Generates structured JSON MCQs aligned with CBSE/ICSE Class 10 & 12 board patterns."""
        client = get_gemini_client()
        prompt = f"""Generate {num_questions} multiple-choice questions (MCQs) for an Indian Class {student_class} board student.
Subject: {subject}
Chapter/Topic: {chapter}
Difficulty: {difficulty}

Return ONLY a valid JSON array (no markdown outside JSON) where each element has:
- "id": integer (1..{num_questions})
- "question": string (clear board-exam style question)
- "options": array of exactly 4 strings
- "correct_index": integer (0, 1, 2, or 3)
- "explanation": string (concise 1-2 sentence explanation of why the answer is correct)
- "difficulty": "easy" | "medium" | "hard"
"""
        try:
            res = client.models.generate_content(
                model=self.model_name,
                contents=[types.Content(role="user", parts=[types.Part.from_text(text=prompt)])],
                config=types.GenerateContentConfig(
                    temperature=0.5,
                    max_output_tokens=1800,
                    response_mime_type="application/json",
                ),
            )
            data = _extract_json_block(res.text)
            if isinstance(data, list) and len(data) > 0:
                return data
        except Exception as e:
            print(f"[GeminiService] generate_quiz fallback triggered: {e}")

        # Resilient structured fallback
        return [
            {
                "id": 1,
                "question": f"Which of the following best describes a core foundational principle of {chapter} in Class {student_class} {subject}?",
                "options": [
                    f"Direct NCERT conceptual law governing {chapter}",
                    "Unrelated historical theorem",
                    "Only applicable above 1000 Kelvin",
                    "None of the above",
                ],
                "correct_index": 0,
                "explanation": f"Board exam questions on {chapter} frequently test exact NCERT conceptual definitions and SI units.",
                "difficulty": "easy",
            },
            {
                "id": 2,
                "question": f"In board exam numericals for {chapter}, what is the most reliable first step to avoid losing marks?",
                "options": [
                    "Guess the final unit without calculation",
                    "Write given data, convert to SI units, and state the standard formula",
                    "Skip intermediate substitution steps",
                    "Memorize only one solved example",
                ],
                "correct_index": 1,
                "explanation": "CBSE/ICSE step-marking awards dedicated credit for writing Given Data, Formula, Substitution, and final SI Units.",
                "difficulty": "easy",
            },
            {
                "id": 3,
                "question": f"How should assertion-reason questions from {chapter} ({subject}) be verified?",
                "options": [
                    "Assume both statements are always true",
                    "Check each statement independently first, then test whether Reason directly explains Assertion",
                    "Pick option (a) whenever formulas appear",
                    "Ignore exceptions and boundary conditions",
                ],
                "correct_index": 1,
                "explanation": "Evaluating truth values independently prevents the most common Assertion-Reason mistake in Class 10/12 papers.",
                "difficulty": "medium",
            },
        ][:num_questions]

    async def generate_flashcards(
        self,
        subject: str,
        chapter: str,
        student_class: int = 10,
        card_type: str = "Mixed",
        count: int = 10,
    ) -> List[Dict[str, Any]]:
        """Generates concise flip flashcards for 5-minute revision."""
        client = get_gemini_client()
        prompt = f"""Generate {count} concise revision flashcards for an Indian Class {student_class} student.
Subject: {subject}
Chapter: {chapter}
Focus Type: {card_type} (Formulas / Definitions / Reactions / Dates / Mixed)

Return ONLY a valid JSON array of objects, each with:
- "front": string (short question, term, reaction prompt, or formula name)
- "back": string (crisp answer, exact formula, balanced reaction, or key date)
- "memory_tip": string (short mnemonic or 1-line board memory trick)
- "difficulty": "easy" | "medium" | "hard"
"""
        try:
            res = client.models.generate_content(
                model=self.model_name,
                contents=[types.Content(role="user", parts=[types.Part.from_text(text=prompt)])],
                config=types.GenerateContentConfig(
                    temperature=0.5,
                    max_output_tokens=2000,
                    response_mime_type="application/json",
                ),
            )
            data = _extract_json_block(res.text)
            if isinstance(data, list) and len(data) > 0:
                return data
        except Exception as e:
            print(f"[GeminiService] generate_flashcards fallback triggered: {e}")

        return [
            {
                "front": f"Key Concept 1: Core Definition of {chapter}",
                "back": f"Fundamental NCERT principle and governing relation for {chapter} ({subject}, Class {student_class}).",
                "memory_tip": "Underline keywords and SI units in board answers.",
                "difficulty": "easy",
            },
            {
                "front": f"Key Formula / Law in {chapter}",
                "back": "Always state the symbolic relation and define every variable clearly.",
                "memory_tip": "Write the formula in a box to secure step marks.",
                "difficulty": "medium",
            },
            {
                "front": f"High-Weightage Application of {chapter}",
                "back": f"Real-world and numerical applications frequently asked in 3-mark and 5-mark {subject} questions.",
                "memory_tip": "Practice at least 3 Previous Year Questions (PYQs) on this topic.",
                "difficulty": "medium",
            },
            {
                "front": f"Common Board Trap in {chapter}",
                "back": "Sign convention / unit conversion / missing conditions on boundary cases.",
                "memory_tip": "Double-check units before boxing the final answer.",
                "difficulty": "hard",
            },
        ]

    async def generate_cheat_sheet(
        self,
        subject: str,
        chapter: str,
        student_class: int = 10,
    ) -> Dict[str, Any]:
        """Generates a crisp 1-page exam revision cheat sheet JSON."""
        client = get_gemini_client()
        prompt = f"""Create a crisp 1-page board-exam Revision Cheat Sheet for an Indian Class {student_class} student.
Subject: {subject}
Chapter: {chapter}

Return ONLY a valid JSON object with exact keys:
- "title": string (e.g., "Class {student_class} {subject} — {chapter} Cheat Sheet")
- "key_formulas": array of objects [{{"name": string, "formula": string, "note": string}}] (4-6 entries)
- "definitions": array of objects [{{"term": string, "meaning": string}}] (4-5 entries)
- "high_yield_points": array of strings (5-6 bullet points frequently asked in board exams)
- "common_mistakes": array of strings (3-4 frequent student mistakes to avoid)
- "quick_mnemonics": array of strings (2-3 memory tricks or short shortcuts)
"""
        try:
            res = client.models.generate_content(
                model=self.model_name,
                contents=[types.Content(role="user", parts=[types.Part.from_text(text=prompt)])],
                config=types.GenerateContentConfig(
                    temperature=0.4,
                    max_output_tokens=2000,
                    response_mime_type="application/json",
                ),
            )
            data = _extract_json_block(res.text)
            if isinstance(data, dict) and "title" in data:
                return data
        except Exception as e:
            print(f"[GeminiService] generate_cheat_sheet fallback triggered: {e}")

        return {
            "title": f"Class {student_class} {subject} — {chapter} Revision Cheat Sheet",
            "key_formulas": [
                {"name": "Primary Governing Law", "formula": f"Core {chapter} Relation", "note": "Always write SI units and define each symbol."},
                {"name": "Derived Shortcut", "formula": "Standard Board Form", "note": "Useful for 1-mark MCQs and quick verification."},
            ],
            "definitions": [
                {"term": chapter, "meaning": f"Key NCERT conceptual scope for Class {student_class} {subject} board examination."},
                {"term": "Boundary Condition", "meaning": "Limiting assumptions under which standard laws hold true."},
            ],
            "high_yield_points": [
                f"Revise all NCERT in-text solved examples from {chapter}.",
                "Draw neat, labeled diagrams wherever applicable for full 3/5-mark credit.",
                "Memorize exact keyword definitions used in CBSE/ICSE marking schemes.",
                "Practice 5-year Previous Year Questions (PYQs) on assertion-reason and case studies.",
            ],
            "common_mistakes": [
                "Forgetting unit conversion (cm to m, g to kg, degrees to radians).",
                "Omitting formula statement before numerical substitution.",
                "Skipping directional signs or chemical state symbols.",
            ],
            "quick_mnemonics": [
                "G-F-S-U Rule for numericals: Given -> Formula -> Substitution -> Unit.",
                "Revise this 1-page sheet once at night and once 30 minutes before exam.",
            ],
        }

    async def evaluate_viva(
        self,
        subject: str,
        topic: str,
        transcript: str,
        student_class: int = 10,
    ) -> Dict[str, Any]:
        """Evaluates a 'Teach Buddy' oral viva transcript using the Feynman technique rubric."""
        client = get_gemini_client()
        prompt = f"""Evaluate this Class {student_class} student's Oral Viva ('Teach Buddy' Feynman Technique) transcript.
Subject: {subject}
Topic: {topic}

TRANSCRIPT:
{transcript}

Return ONLY a valid JSON object with exact keys:
- "score": number from 0 to 10 (1 decimal allowed, e.g. 7.5)
- "strengths": array of 2-3 short strings (what the student explained accurately)
- "gaps": array of 1-3 short strings (missing concepts, formulas, or misconceptions)
- "revision_tip": string (1 crisp actionable tip to score full marks in boards)
"""
        try:
            res = client.models.generate_content(
                model=self.model_name,
                contents=[types.Content(role="user", parts=[types.Part.from_text(text=prompt)])],
                config=types.GenerateContentConfig(
                    temperature=0.3,
                    max_output_tokens=800,
                    response_mime_type="application/json",
                ),
            )
            data = _extract_json_block(res.text)
            if isinstance(data, dict) and "score" in data:
                return data
        except Exception as e:
            print(f"[GeminiService] evaluate_viva fallback triggered: {e}")

        word_count = len((transcript or "").split())
        score = min(9.0, max(4.5, round(4.5 + word_count / 25.0, 1)))
        return {
            "score": score,
            "strengths": [
                f"Good initiative explaining {topic} in your own words.",
                "Clear attempt to connect core intuition with syllabus terms.",
            ],
            "gaps": [
                f"Include exact formula notation and SI units for {topic}.",
                "Add one real-world application or board-style numerical example.",
            ],
            "revision_tip": f"Re-read the NCERT summary of {topic} and try teaching it again in 60 seconds without notes!",
        }

    async def generate_speech_bytes(self, text: str, language: str = "hi") -> bytes:
        """Converts text to MP3 audio bytes using Microsoft Edge Neural TTS."""
        clean_text = (
            text.replace("*", "")
            .replace("#", "")
            .replace("`", "")
            .replace("•", "")
            .replace("$", "")
            .strip()
        )
        voice = VOICE_MAP.get(language, "hi-IN-SwaraNeural")
        communicate = edge_tts.Communicate(clean_text, voice)
        stream = io.BytesIO()
        async for chunk in communicate.stream():
            if chunk["type"] == "audio":
                stream.write(chunk["data"])
        return stream.getvalue()

    async def stream_response_tokens(
        self,
        messages: List[Dict[str, str]],
        language: str = "hi",
    ) -> AsyncGenerator[str, None]:
        """Streams text chunks from Gemini 2.5 Flash."""
        client = get_gemini_client()

        contents = []
        for m in messages:
            role = "user" if m.get("role") == "user" else "model"
            contents.append(
                types.Content(
                    role=role,
                    parts=[types.Part.from_text(text=m.get("content", ""))],
                )
            )

        config = types.GenerateContentConfig(
            system_instruction="You are Buddy, a friendly AI Study & Career Mentor for Class 10 & 12 students in India. Respond in conversational Hindi / Hinglish with clear, helpful points.",
            temperature=0.7,
            max_output_tokens=800,
        )

        try:
            response = client.models.generate_content_stream(
                model=self.model_name,
                contents=contents,
                config=config,
            )
            for chunk in response:
                if chunk.text:
                    yield chunk.text
        except Exception as e:
            yield f"Error: {e}"


gemini_mentor_service = GeminiStudyMentorService()
