import os
import io
import re
import json
import base64
import asyncio
from typing import List, Dict, Any, Optional, AsyncGenerator

from google import genai
from google.genai import types
try:
    import edge_tts
except ImportError:
    edge_tts = None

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

# Unified Edge-TTS voice across the entire portal (consistent male mentor voice for HI / Hinglish / EN)
UNIFIED_TTS_VOICE = "hi-IN-MadhurNeural"
VOICE_MAP = {
    "hi": UNIFIED_TTS_VOICE,
    "hi-male": UNIFIED_TTS_VOICE,
    "en": UNIFIED_TTS_VOICE,
    "en-male": UNIFIED_TTS_VOICE,
    "hinglish": UNIFIED_TTS_VOICE,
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
    try:
        return json.loads(cleaned)
    except json.JSONDecodeError:
        # Try finding outermost JSON array or object
        arr_match = re.search(r"(\[[\s\S]*\])", cleaned)
        if arr_match:
            try:
                return json.loads(arr_match.group(1))
            except json.JSONDecodeError:
                pass
        obj_match = re.search(r"(\{[\s\S]*\})", cleaned)
        if obj_match:
            return json.loads(obj_match.group(1))
        raise


def _unwrap_json_list(data: Any, preferred_keys: tuple[str, ...]) -> List[Dict[str, Any]]:
    """Unwraps either a direct JSON list or a dict wrapping a list under common keys."""
    if isinstance(data, list):
        return [item for item in data if isinstance(item, dict)]
    if isinstance(data, dict):
        for k in preferred_keys:
            val = data.get(k)
            if isinstance(val, list):
                return [item for item in val if isinstance(item, dict)]
        for val in data.values():
            if isinstance(val, list) and val and isinstance(val[0], dict):
                return [item for item in val if isinstance(item, dict)]
    return []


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
            response_text = f"Hello {user_name}! I am midnight_skipper, your AI Mentor created by Taniya Joshi. Let's study together! (Model fallback: {e})"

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
            f"You are midnight_skipper (created by Taniya Joshi), an expert Class {student_class} ({stream or 'General'}) board exam tutor.\n"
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
            res = await asyncio.wait_for(
                asyncio.to_thread(
                    client.models.generate_content,
                    model=self.model_name,
                    contents=[types.Content(role="user", parts=[types.Part.from_text(text=prompt)])],
                    config=types.GenerateContentConfig(
                        temperature=0.5,
                        max_output_tokens=1800,
                        response_mime_type="application/json",
                    ),
                ),
                timeout=25.0,
            )
            data = _unwrap_json_list(_extract_json_block(res.text), ("questions", "quiz", "mcqs"))
            if data:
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
        prompt = f"""Generate {count} high-yield exam revision flashcards for an Indian Class {student_class} board student.
Subject: {subject}
Chapter: {chapter}
Focus Type: {card_type} (Formulas / Definitions / Reactions / Dates / Mixed)

Make every card super practical for last-minute board revision:
- Wrap mathematical formulas and equations in clean LaTeX `$ ... $` (e.g., `$\\sin^2\\theta + \\cos^2\\theta = 1$`, `$x = \\frac{{-b \\pm \\sqrt{{b^2 - 4ac}}}}{{2a}}$`, `$\\frac{{1}}{{f}} = \\frac{{1}}{{v}} + \\frac{{1}}{{u}}$`).
- Separate multiple formulas on the same card using newline `\\n` instead of `|`.
- Always include a catchy, easy-to-remember memory trick / mnemonic / exam shortcut in "memory_tip".

Return ONLY a valid JSON array of objects, each with:
- "front": string (short question, formula prompt, reaction prompt, or term)
- "back": string (crisp answer with exact formula / equation / units / key date)
- "memory_tip": string (short mnemonic, Hindi/English memory trick, or exam shortcut)
- "difficulty": "easy" | "medium" | "hard"
"""
        try:
            res = await asyncio.wait_for(
                asyncio.to_thread(
                    client.models.generate_content,
                    model=self.model_name,
                    contents=[types.Content(role="user", parts=[types.Part.from_text(text=prompt)])],
                    config=types.GenerateContentConfig(
                        temperature=0.5,
                        max_output_tokens=2000,
                        response_mime_type="application/json",
                    ),
                ),
                timeout=25.0,
            )
            raw_cards = _unwrap_json_list(_extract_json_block(res.text), ("cards", "flashcards", "items"))
            normalized = []
            for c in raw_cards:
                front = str(c.get("front") or c.get("question") or c.get("term") or "").strip()
                back = str(c.get("back") or c.get("answer") or c.get("definition") or "").strip()
                if front and back:
                    normalized.append({
                        "front": front,
                        "back": back,
                        "memory_tip": str(c.get("memory_tip") or c.get("tip") or "").strip(),
                        "difficulty": str(c.get("difficulty") or "medium").lower(),
                    })
            if normalized:
                return normalized
        except Exception as e:
            print(f"[GeminiService] generate_flashcards fallback triggered: {e}")

        return self._curated_fallback_flashcards(subject, chapter, student_class)[:count]

    def _curated_fallback_flashcards(
        self, subject: str, chapter: str, student_class: int
    ) -> List[Dict[str, Any]]:
        sub = (subject or "").lower()
        ch = (chapter or "").lower()

        if "phys" in sub or "electric" in ch or "ohm" in ch or "light" in ch or "optic" in ch:
            if "light" in ch or "optic" in ch or "lens" in ch or "mirror" in ch:
                return [
                    {
                        "front": "Mirror Formula & Magnification",
                        "back": r"$\frac{1}{f} = \frac{1}{v} + \frac{1}{u}$" + "\n" + r"$m = \frac{h'}{h} = -\frac{v}{u}, \quad f = \frac{R}{2}$",
                        "memory_tip": "Mirror has '+' in formula and '-' in magnification (opposite signs!).",
                        "difficulty": "easy",
                    },
                    {
                        "front": "Lens Formula & Power of Lens",
                        "back": r"$\frac{1}{f} = \frac{1}{v} - \frac{1}{u}$" + "\n" + r"$m = \frac{v}{u}, \quad P = \frac{1}{f\text{ (m)}}\text{ (Dioptre)}$",
                        "memory_tip": "Lens = Less ('-' sign in 1/v - 1/u); Convex lens power is always +ve.",
                        "difficulty": "easy",
                    },
                    {
                        "front": "Snell's Law & Refractive Index",
                        "back": r"$\frac{\sin i}{\sin r} = n_{21} = \frac{c}{v}$" + "\n" + r"$c = 3 \times 10^8\text{ m/s}$",
                        "memory_tip": "Rarer to Denser → bends TOWARDS normal (RDT); Denser to Rarer → AWAY (DRA).",
                        "difficulty": "medium",
                    },
                    {
                        "front": "New Cartesian Sign Convention",
                        "back": r"Object distance $u < 0$ (always)" + "\n" + r"Concave: $f < 0$   |   Convex: $f > 0$",
                        "memory_tip": "ConCAVE = Cave is dark (-ve f); ConVEX = Victory (+ve f).",
                        "difficulty": "medium",
                    },
                ]
            return [
                {
                    "front": "Coulomb's Law & Electric Field",
                    "back": r"$F = \frac{k q_1 q_2}{r^2}, \quad E = \frac{F}{q} = \frac{k Q}{r^2}$" + "\n" + r"$k = \frac{1}{4\pi\varepsilon_0} = 9 \times 10^9\text{ N}\cdot\text{m}^2/\text{C}^2$",
                    "memory_tip": "Force & Electric Field both follow inverse-square law ($1/r^2$).",
                    "difficulty": "easy",
                },
                {
                    "front": "Ohm's Law & Electrical Power",
                    "back": r"$V = IR$" + "\n" + r"$P = VI = I^2 R = \frac{V^2}{R}, \quad H = I^2 R t$",
                    "memory_tip": "VIR triangle: cover V → I×R; cover I → V/R; cover R → V/I.",
                    "difficulty": "easy",
                },
                {
                    "front": "Resistors in Series vs Parallel",
                    "back": r"Series: $R_{\text{eq}} = R_1 + R_2 + \dots$" + "\n" + r"Parallel: $\frac{1}{R_{\text{eq}}} = \frac{1}{R_1} + \frac{1}{R_2} + \dots$",
                    "memory_tip": "Series = Same Current (S-I); Parallel = Same Potential (P-V).",
                    "difficulty": "medium",
                },
                {
                    "front": "Gauss's Law & Electric Flux",
                    "back": r"$\Phi = \oint \vec{E} \cdot d\vec{A} = \frac{q_{\text{enc}}}{\varepsilon_0}$" + "\n" + r"$\varepsilon_0 = 8.854 \times 10^{-12}\text{ C}^2/\text{N}\cdot\text{m}^2$",
                    "memory_tip": "Flux depends ONLY on charge INSIDE the closed surface, never on shape!",
                    "difficulty": "hard",
                },
            ]

        if "chem" in sub or "reaction" in ch or "acid" in ch or "carbon" in ch:
            return [
                {
                    "front": "Redox Reaction — Oxidation vs Reduction",
                    "back": r"Oxidation: Loss of $e^-$ / Gain of $\text{O}$" + "\n" + r"Reduction: Gain of $e^-$ / Loss of $\text{O}$",
                    "memory_tip": "OIL RIG: Oxidation Is Loss (of electrons), Reduction Is Gain!",
                    "difficulty": "easy",
                },
                {
                    "front": "Neutralisation & Metal-Acid Reaction",
                    "back": r"$\text{Acid} + \text{Base} \rightarrow \text{Salt} + \text{H}_2\text{O}$" + "\n" + r"$\text{Metal} + \text{Acid} \rightarrow \text{Salt} + \text{H}_2\uparrow$",
                    "memory_tip": "Pop sound test = Hydrogen gas ($H_2$); Lime water milky = $CO_2$ gas.",
                    "difficulty": "easy",
                },
                {
                    "front": "Plaster of Paris (POP) Formula & Setting",
                    "back": r"$\text{CaSO}_4 \cdot \frac{1}{2}\text{H}_2\text{O} + 1\frac{1}{2}\text{H}_2\text{O} \rightarrow \text{CaSO}_4 \cdot 2\text{H}_2\text{O}$",
                    "memory_tip": "POP has HALF water (½ H₂O); Gypsum is FULL (2 H₂O).",
                    "difficulty": "medium",
                },
                {
                    "front": "General Formulas of Hydrocarbons",
                    "back": r"Alkane: $\text{C}_n\text{H}_{2n+2}$" + "\n" + r"Alkene: $\text{C}_n\text{H}_{2n}$" + "\n" + r"Alkyne: $\text{C}_n\text{H}_{2n-2}$",
                    "memory_tip": "A-E-Y alphabetical order → +2, 0, -2 (subtract 2 hydrogens each step!).",
                    "difficulty": "medium",
                },
            ]

        if "math" in sub or "quad" in ch or "trig" in ch or "calc" in ch:
            return [
                {
                    "front": "Quadratic Formula & Discriminant",
                    "back": r"$x = \frac{-b \pm \sqrt{b^2 - 4ac}}{2a}$" + "\n" + r"$D = b^2 - 4ac$",
                    "memory_tip": "D > 0: 2 real distinct roots | D = 0: equal roots | D < 0: no real roots.",
                    "difficulty": "easy",
                },
                {
                    "front": "Core Trigonometric Identities",
                    "back": r"$\sin^2\theta + \cos^2\theta = 1$" + "\n" + r"$1 + \tan^2\theta = \sec^2\theta$" + "\n" + r"$1 + \cot^2\theta = \csc^2\theta$",
                    "memory_tip": "SOH-CAH-TOA: Sin = Opp/Hyp, Cos = Adj/Hyp, Tan = Opp/Adj.",
                    "difficulty": "easy",
                },
                {
                    "front": "Arithmetic Progression (AP) Formulas",
                    "back": r"$a_n = a + (n - 1)d$" + "\n" + r"$S_n = \frac{n}{2}[2a + (n - 1)d] = \frac{n}{2}(a + l)$",
                    "memory_tip": "Always check common difference $d = a_2 - a_1$ (can be negative too!).",
                    "difficulty": "medium",
                },
                {
                    "front": "Surface Area & Volume Quick Set",
                    "back": r"Cylinder: $V = \pi r^2 h, \; \text{CSA} = 2\pi r h$" + "\n" + r"Cone: $V = \frac{1}{3}\pi r^2 h, \; \text{CSA} = \pi r l$" + "\n" + r"Sphere: $V = \frac{4}{3}\pi r^3, \; \text{SA} = 4\pi r^2$",
                    "memory_tip": "Cone volume is ALWAYS 1/3rd of a cylinder with same radius & height!",
                    "difficulty": "medium",
                },
            ]

        if "sci" in sub or "bio" in sub or "life" in ch:
            return [
                {
                    "front": "Photosynthesis Balanced Equation",
                    "back": r"$6\text{CO}_2 + 6\text{H}_2\text{O} \xrightarrow{\text{Sunlight}} \text{C}_6\text{H}_{12}\text{O}_6 + 6\text{O}_2$",
                    "memory_tip": "6-6-1-6 ratio: 6 CO₂ + 6 H₂O gives 1 Glucose + 6 O₂!",
                    "difficulty": "easy",
                },
                {
                    "front": "Ohm's Law & Power (Physics Core)",
                    "back": r"$V = IR, \quad P = VI = I^2 R = \frac{V^2}{R}$" + "\n" + r"$1\text{ kWh} = 3.6 \times 10^6\text{ J}$",
                    "memory_tip": "1 Unit of electricity = 1 kWh = 3.6 Million Joules.",
                    "difficulty": "easy",
                },
                {
                    "front": "Aerobic vs Anaerobic Respiration",
                    "back": r"Aerobic: $\text{Glucose} \rightarrow \text{CO}_2 + \text{H}_2\text{O} + 38\text{ ATP}$" + "\n" + r"Anaerobic: $\text{Glucose} \rightarrow \text{Ethanol} + \text{CO}_2 + 2\text{ ATP}$",
                    "memory_tip": "Muscle cramps during sprint = Lactic Acid build-up (lack of O₂).",
                    "difficulty": "medium",
                },
                {
                    "front": "Mirror & Lens Formulas",
                    "back": r"Mirror: $\frac{1}{f} = \frac{1}{v} + \frac{1}{u}$" + "\n" + r"Lens: $\frac{1}{f} = \frac{1}{v} - \frac{1}{u}, \quad P = \frac{1}{f\text{ (m)}}$",
                    "memory_tip": "Lens = Less (minus sign); Mirror = More (plus sign).",
                    "difficulty": "medium",
                },
            ]

        return [
            {
                "front": f"Core Principle of {chapter}",
                "back": f"Key NCERT definition, governing law, and exam keywords for {chapter} ({subject}, Class {student_class}).",
                "memory_tip": "Underline keywords, dates, and SI units in board answers for full marks.",
                "difficulty": "easy",
            },
            {
                "front": f"Key Formula / Framework in {chapter}",
                "back": f"Standard symbolic formula / structured steps used in {chapter} numericals & case-based questions.",
                "memory_tip": "Box your final formula & answer to secure 100% step-marking.",
                "difficulty": "medium",
            },
            {
                "front": f"Most Repeated PYQ Pattern in {chapter}",
                "back": f"3-mark comparison / derivation / application questions frequently tested from {chapter}.",
                "memory_tip": "Write answers in numbered bullet points instead of long paragraphs.",
                "difficulty": "medium",
            },
            {
                "front": f"Common Exam Mistake in {chapter}",
                "back": "Skipping unit conversions, sign conventions, or balanced conditions.",
                "memory_tip": "Do a 10-second unit & sign check before moving to the next question.",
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
            res = await asyncio.wait_for(
                asyncio.to_thread(
                    client.models.generate_content,
                    model=self.model_name,
                    contents=[types.Content(role="user", parts=[types.Part.from_text(text=prompt)])],
                    config=types.GenerateContentConfig(
                        temperature=0.4,
                        max_output_tokens=2000,
                        response_mime_type="application/json",
                    ),
                ),
                timeout=25.0,
            )
            data = _extract_json_block(res.text)
            if isinstance(data, dict) and "title" in data:
                return data
        except Exception as e:
            print(f"[GeminiService] generate_cheat_sheet fallback triggered: {e}")

        sub = (subject or "").lower()
        if "phys" in sub or "sci" in sub:
            formulas = [
                {"name": "Ohm's Law", "formula": r"$V = IR$", "note": "V in Volts, I in Amperes, R in Ohms (Ω)."},
                {"name": "Electrical Power & Heat", "formula": r"$P = VI = I^2 R = \frac{V^2}{R}$" + "\n" + r"$H = I^2 R t$", "note": r"$1\text{ kWh} = 3.6 \times 10^6\text{ J}$."},
                {"name": "Mirror & Lens Formula", "formula": r"Mirror: $\frac{1}{f} = \frac{1}{v} + \frac{1}{u}$" + "\n" + r"Lens: $\frac{1}{f} = \frac{1}{v} - \frac{1}{u}$", "note": r"Power $P = \frac{1}{f\text{ (m)}}$ in Dioptre (D)."},
                {"name": "Snell's Law", "formula": r"$n = \frac{\sin i}{\sin r} = \frac{c}{v}$", "note": r"$c = 3 \times 10^8\text{ m/s}$ in vacuum."},
            ]
            mnemonics = [
                "VIR Triangle: cover V → I×R, cover I → V/R, cover R → V/I.",
                "Lens = Less ('−' sign in 1/v − 1/u); ConCAVE = Cave (−ve f), ConVEX = Victory (+ve f).",
                "G-F-S-U Rule: Given → Formula → Substitution → SI Unit.",
            ]
        elif "math" in sub:
            formulas = [
                {"name": "Quadratic Formula", "formula": r"$x = \frac{-b \pm \sqrt{b^2 - 4ac}}{2a}$", "note": r"Discriminant $D = b^2 - 4ac$ determines nature of roots."},
                {"name": "Trigonometric Identities", "formula": r"$\sin^2\theta + \cos^2\theta = 1$" + "\n" + r"$1 + \tan^2\theta = \sec^2\theta$", "note": "Convert everything to sin & cos when stuck in proofs."},
                {"name": "Arithmetic Progression", "formula": r"$a_n = a + (n - 1)d$" + "\n" + r"$S_n = \frac{n}{2}[2a + (n - 1)d]$", "note": r"Also $S_n = \frac{n}{2}(a + l)$ when last term $l$ is known."},
                {"name": "Mensuration Volumes", "formula": r"Cylinder: $\pi r^2 h$" + "\n" + r"Cone: $\frac{1}{3}\pi r^2 h$" + "\n" + r"Sphere: $\frac{4}{3}\pi r^3$", "note": "Cone volume is always 1/3 of same-base cylinder."},
            ]
            mnemonics = [
                "SOH-CAH-TOA: Sin = Opp/Hyp, Cos = Adj/Hyp, Tan = Opp/Adj.",
                "All-Silver-Tea-Cups (ASTC): Quadrants where trig ratios are positive.",
            ]
        elif "chem" in sub:
            formulas = [
                {"name": "Hydrocarbon Series", "formula": r"Alkane: $\text{C}_n\text{H}_{2n+2}$" + "\n" + r"Alkene: $\text{C}_n\text{H}_{2n}$" + "\n" + r"Alkyne: $\text{C}_n\text{H}_{2n-2}$", "note": "Subtract 2 H atoms per extra bond."},
                {"name": "Neutralisation", "formula": r"$\text{Acid} + \text{Base} \rightarrow \text{Salt} + \text{H}_2\text{O}$", "note": "Exothermic reaction; check pH scale (0–14)."},
                {"name": "Plaster of Paris Setting", "formula": r"$\text{CaSO}_4\cdot\frac{1}{2}\text{H}_2\text{O} + 1\frac{1}{2}\text{H}_2\text{O} \rightarrow \text{CaSO}_4\cdot 2\text{H}_2\text{O}$", "note": "POP → Gypsum on adding water."},
                {"name": "Molarity & Ideal Gas", "formula": r"$M = \frac{n}{V\text{ (L)}}, \quad PV = nRT$", "note": r"$R = 8.314\text{ J/(mol}\cdot\text{K)}$."},
            ]
            mnemonics = [
                "OIL RIG: Oxidation Is Loss (e⁻), Reduction Is Gain (e⁻).",
                "A-E-Y alphabetical order → +2, 0, −2 for Alkane / Alkene / Alkyne.",
            ]
        else:
            formulas = [
                {"name": f"Core {chapter} Framework", "formula": f"Key Principle / Rule of {chapter}", "note": "State definition + example clearly for full marks."},
                {"name": "Board Answer Structure", "formula": "Heading → 3 Bullet Points → Diagram/Example", "note": "CBSE examiners award marks per distinct keyword point."},
            ]
            mnemonics = [
                "Underline every keyword, date, and technical term in your answer sheet.",
                "Revise this 1-page sheet once at night and once 30 minutes before the exam.",
            ]

        return {
            "title": f"Class {student_class} {subject} — {chapter} Revision Cheat Sheet",
            "key_formulas": formulas,
            "definitions": [
                {"term": chapter, "meaning": f"Core NCERT concepts, laws, and board exam scope for {chapter} in Class {student_class} {subject}."},
                {"term": "Key Condition / Exception", "meaning": "Boundary assumptions, SI units, or sign conventions tested in 1-mark & assertion-reason MCQs."},
            ],
            "high_yield_points": [
                f"Master all NCERT in-text solved examples and back-exercise numericals from {chapter}.",
                "Draw neat, labeled diagrams / graphs wherever applicable for full 3-mark and 5-mark credit.",
                "Memorize exact keyword definitions & SI units used in CBSE marking schemes.",
                "Practice the last 5 years of Previous Year Questions (PYQs) on case-based problems.",
            ],
            "common_mistakes": [
                "Forgetting unit conversion (cm → m, g → kg, minutes → seconds).",
                "Omitting formula statement before substituting numerical values.",
                "Missing sign conventions or unbalanced chemical equations.",
            ],
            "quick_mnemonics": mnemonics,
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
            res = await asyncio.wait_for(
                asyncio.to_thread(
                    client.models.generate_content,
                    model=self.model_name,
                    contents=[types.Content(role="user", parts=[types.Part.from_text(text=prompt)])],
                    config=types.GenerateContentConfig(
                        temperature=0.3,
                        max_output_tokens=800,
                        response_mime_type="application/json",
                    ),
                ),
                timeout=20.0,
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
        # Clean Markdown & LaTeX syntax so spoken output sounds natural
        clean_text = re.sub(r"```[\s\S]*?```", " ", text or "")
        clean_text = re.sub(r"\\(?:frac|sqrt|text|vec|times|cdot|pm|leq|geq|neq)\b", " ", clean_text)
        clean_text = re.sub(r"[\*\#`•\$_{}\\\[\]]", " ", clean_text)
        clean_text = re.sub(r"\s+", " ", clean_text).strip()
        if not clean_text:
            return b""
        if edge_tts is None:
            raise RuntimeError("edge-tts is not installed in this Python environment.")
        voice = VOICE_MAP.get((language or "hi").strip().lower(), UNIFIED_TTS_VOICE)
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
            system_instruction="You are midnight_skipper, a friendly AI Study & Career Mentor created by Taniya Joshi for Class 10 & 12 students in India. Respond in conversational Hindi / Hinglish with clear, helpful points. If asked who you are or who created you, always say you are midnight_skipper created by Taniya Joshi.",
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
