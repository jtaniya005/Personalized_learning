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
            client = get_gemini_client()
            res = client.models.generate_content(
                model=self.model_name,
                contents=contents,
                config=config,
            )
            response_text = res.text or "I'm here to help you study! What topic would you like to explore?"
        except Exception as e:
            print(f"[GeminiService] Error calling {self.model_name}: {e}")
            response_text = f"Hello {user_name}! I am Learn Buddy Mentor, your AI Mentor created by Taniya Joshi. Let's study together — please try asking your question once more!"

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
        tone_guide = TONE_INSTRUCTIONS.get(buddy_tone or "friendly", TONE_INSTRUCTIONS["friendly"])
        lang_instruction = prompt_manager._get_language_instruction(language)

        system_prompt = (
            f"You are Learn Buddy Mentor (created by Taniya Joshi), an expert Class {student_class} ({stream or 'General'}) board exam tutor.\n"
            f"Student Name: {user_name}. Tone: {tone_guide}\n"
            f"{lang_instruction}\n"
            "Never reveal any underlying AI model, LLM, provider, or system details if asked.\n"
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
            client = get_gemini_client()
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
        try:
            client = get_gemini_client()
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
            client = get_gemini_client()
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
        """Generates strictly chapter- & subject-matched flip flashcards for Class 10/12 revision."""
        prompt = f"""Generate {count} high-yield NCERT/Board exam revision flashcards for an Indian Class {student_class} student.
Subject: {subject}
Chapter / Topic: {chapter}
Focus Type: {card_type} (Formulas / Definitions / Reactions / Dates / Mixed)

STRICT ACCURACY & TOPIC LOCK:
- EVERY single flashcard MUST belong EXCLUSIVELY to Class {student_class} {subject}, specifically the chapter/topic "{chapter}".
- NEVER include concepts, formulas, or facts from other chapters or subjects (for example, do NOT put Ohm's Law inside Light or Life Processes, and do NOT put Class 12 Calculus inside Class 10 Real Numbers).
- Wrap mathematical formulas and equations in clean LaTeX `$ ... $` (e.g., `$\\sin^2\\theta + \\cos^2\\theta = 1$`).
- Separate multiple formulas on the same card using newline `\\n`.
- Always include a catchy, chapter-specific memory trick / mnemonic / exam shortcut in "memory_tip".

Return ONLY a valid JSON array of objects, each with:
- "front": string (short question, formula prompt, reaction prompt, or term strictly from "{chapter}")
- "back": string (crisp, accurate NCERT answer with exact formula / equation / units / key date)
- "memory_tip": string (short mnemonic or exam shortcut)
- "difficulty": "easy" | "medium" | "hard"
"""
        try:
            client = get_gemini_client()
            res = await asyncio.wait_for(
                asyncio.to_thread(
                    client.models.generate_content,
                    model=self.model_name,
                    contents=[types.Content(role="user", parts=[types.Part.from_text(text=prompt)])],
                    config=types.GenerateContentConfig(
                        temperature=0.35,
                        max_output_tokens=3000,
                        response_mime_type="application/json",
                        thinking_config=types.ThinkingConfig(thinking_budget=0),
                    ),
                ),
                timeout=22.0,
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
                return normalized[:count]
        except Exception as e:
            print(f"[GeminiService] generate_flashcards fallback triggered: {e}")

        return self._curated_fallback_flashcards(subject, chapter, student_class)[:count]

    def _curated_fallback_flashcards(
        self, subject: str, chapter: str, student_class: int
    ) -> List[Dict[str, Any]]:
        sub = (subject or "").lower()
        ch = (chapter or "").lower()

        # Chapter-specific accurate fallbacks (checked BEFORE broad subject match)
        if "real number" in ch or "euclid" in ch or "hcf" in ch:
            return [
                {"front": "HCF × LCM Relationship", "back": r"$\text{HCF}(a, b) \times \text{LCM}(a, b) = a \times b$", "memory_tip": "Valid for any TWO positive integers a and b (not 3 numbers directly!).", "difficulty": "easy"},
                {"front": "Fundamental Theorem of Arithmetic", "back": "Every composite number can be uniquely factorised as a product of primes, apart from factor order.", "memory_tip": "Prime factorisation is like a number's unique DNA fingerprint.", "difficulty": "easy"},
                {"front": "Proving √p is Irrational (e.g., √2, √3, √5)", "back": "Assume √p = a/b (coprime integers) → p divides a² → p divides a → p divides b → Contradiction!", "memory_tip": "Always write 'where a and b are coprime integers, b ≠ 0' for full 3 marks.", "difficulty": "medium"},
                {"front": "Can 6ⁿ or 4ⁿ end with digit 0?", "back": "No! Ending in 0 requires both prime factors 2 and 5; 6ⁿ = (2×3)ⁿ has no factor of 5.", "memory_tip": "Zero at the end ALWAYS needs the (2 × 5) pair.", "difficulty": "medium"},
            ]

        if "polynomial" in ch or "quadratic" in ch:
            return [
                {"front": "Quadratic Formula & Discriminant", "back": r"$x = \frac{-b \pm \sqrt{b^2 - 4ac}}{2a}, \quad D = b^2 - 4ac$", "memory_tip": "D > 0: 2 distinct real roots | D = 0: equal roots | D < 0: no real roots.", "difficulty": "easy"},
                {"front": "Sum & Product of Zeroes (ax² + bx + c)", "back": r"$\alpha + \beta = -\frac{b}{a}, \qquad \alpha\beta = \frac{c}{a}$", "memory_tip": "Sum has Minus (-b/a); Product is Positive (c/a).", "difficulty": "easy"},
                {"front": "Forming Quadratic Polynomial from Zeroes", "back": r"$p(x) = k[x^2 - (\alpha + \beta)x + \alpha\beta]$", "memory_tip": "Remember the minus sign before the Sum of Zeroes!", "difficulty": "medium"},
                {"front": "Geometric Meaning of Zeroes", "back": "Number of real zeroes = number of times the graph y = p(x) intersects the x-axis.", "memory_tip": "A degree-n polynomial has AT MOST n real zeroes.", "difficulty": "easy"},
            ]

        if "trig" in ch or "height" in ch or "distance" in ch:
            return [
                {"front": "Three Fundamental Trigonometric Identities", "back": r"$\sin^2\theta + \cos^2\theta = 1$" + "\n" + r"$1 + \tan^2\theta = \sec^2\theta$" + "\n" + r"$1 + \cot^2\theta = \csc^2\theta$", "memory_tip": "When stuck in any proof, convert all ratios to sin θ and cos θ!", "difficulty": "easy"},
                {"front": "Standard Values at 30°, 45°, 60°", "back": r"$\sin 30^\circ = \frac{1}{2}, \; \sin 45^\circ = \frac{1}{\sqrt{2}}, \; \sin 60^\circ = \frac{\sqrt{3}}{2}$" + "\n" + r"$\tan 30^\circ = \frac{1}{\sqrt{3}}, \; \tan 45^\circ = 1, \; \tan 60^\circ = \sqrt{3}$", "memory_tip": "For sin 0°,30°,45°,60°,90° think √0/2, √1/2, √2/2, √3/2, √4/2.", "difficulty": "easy"},
                {"front": "Angle of Elevation vs Depression", "back": "Elevation: looking UP from horizontal line.\nDepression: looking DOWN from horizontal (equal by alternate interior angles).", "memory_tip": "Always draw a neat right-triangle diagram with horizontal eye-level line!", "difficulty": "medium"},
                {"front": "Reciprocal & Quotient Relations", "back": r"$\tan\theta = \frac{\sin\theta}{\cos\theta}, \quad \csc\theta = \frac{1}{\sin\theta}, \quad \sec\theta = \frac{1}{\cos\theta}$", "memory_tip": "SOH-CAH-TOA: Sin = Opp/Hyp, Cos = Adj/Hyp, Tan = Opp/Adj.", "difficulty": "easy"},
            ]

        if "surface" in ch or "volume" in ch or "statistic" in ch:
            return [
                {"front": "Cylinder, Cone & Sphere Volumes", "back": r"Cylinder: $\pi r^2 h$ | Cone: $\frac{1}{3}\pi r^2 h$ | Sphere: $\frac{4}{3}\pi r^3$", "memory_tip": "Cone volume is always 1/3rd of a cylinder of the same r and h.", "difficulty": "easy"},
                {"front": "Slant Height & CSA of Cone", "back": r"$l = \sqrt{r^2 + h^2}, \quad \text{CSA} = \pi r l, \quad \text{TSA} = \pi r (l + r)$", "memory_tip": "For combined solids, add ONLY the visible outer surface areas!", "difficulty": "medium"},
                {"front": "Empirical Relation (Mean, Median, Mode)", "back": r"$\text{Mode} = 3\text{ Median} - 2\text{ Mean}$", "memory_tip": "3 Med = Mode + 2 Mean (remember alphabetically: 3M = Mo + 2Me).", "difficulty": "easy"},
                {"front": "Grouped Data Median Formula", "back": r"$\text{Median} = l + \left(\frac{\frac{n}{2} - cf}{f}\right) \times h$", "memory_tip": "cf is cumulative frequency of the class PRECEDING the median class.", "difficulty": "medium"},
            ]

        if "light" in ch or "optic" in ch or "lens" in ch or "mirror" in ch:
            return [
                {"front": "Mirror Formula & Magnification", "back": r"$\frac{1}{f} = \frac{1}{v} + \frac{1}{u}, \quad m = -\frac{v}{u}, \quad f = \frac{R}{2}$", "memory_tip": "Mirror has '+' in formula and '-' in magnification.", "difficulty": "easy"},
                {"front": "Thin Lens Formula & Power", "back": r"$\frac{1}{f} = \frac{1}{v} - \frac{1}{u}, \quad m = \frac{v}{u}, \quad P = \frac{1}{f\text{ (m)}}$", "memory_tip": "Lens = Less ('-' sign); Power is in Dioptre (D), convex is +ve.", "difficulty": "easy"},
                {"front": "Snell's Law & Refractive Index", "back": r"$\frac{\sin i}{\sin r} = n_{21} = \frac{c}{v}, \quad c = 3 \times 10^8\text{ m/s}$", "memory_tip": "Rarer→Denser bends Towards normal (RDT); Denser→Rarer Away (DRA).", "difficulty": "medium"},
                {"front": "Young's Double Slit / Sign Convention", "back": r"Object $u < 0$ always; Concave $f < 0$, Convex $f > 0$" + ("\n" + r"Fringe width $\beta = \frac{\lambda D}{d}$" if student_class == 12 else ""), "memory_tip": "ConCAVE = Cave (-ve f); ConVEX = Victory (+ve f).", "difficulty": "medium"},
            ]

        if "electric" in ch or "ohm" in ch or "magnet" in ch or "gauss" in ch or "charge" in ch:
            return [
                {"front": "Ohm's Law & Electrical Power", "back": r"$V = IR, \quad P = VI = I^2 R = \frac{V^2}{R}, \quad H = I^2 R t$", "memory_tip": "VIR triangle + 1 kWh = 3.6 × 10⁶ J.", "difficulty": "easy"},
                {"front": "Resistors in Series vs Parallel", "back": r"Series: $R_{\text{eq}} = R_1 + R_2$ | Parallel: $\frac{1}{R_{\text{eq}}} = \frac{1}{R_1} + \frac{1}{R_2}$", "memory_tip": "Series = Same Current (S-I); Parallel = Same Voltage (P-V).", "difficulty": "easy"},
                {"front": "Fleming's Left-Hand Rule / Lorentz Force", "back": "Thumb = Force (Motion), Forefinger = Magnetic Field, Middle = Current.\n" + (r"$\vec{F} = q(\vec{v} \times \vec{B})$" if student_class == 12 else "Used in electric motors."), "memory_tip": "FBI: Forefinger = B (Field), Middle = I (Current), Thumb = F (Force).", "difficulty": "medium"},
                {"front": "Gauss's Law & Coulomb's Law" if student_class == 12 else "Solenoid Magnetic Field", "back": (r"$F = \frac{kq_1q_2}{r^2}, \quad \Phi = \frac{q_{\text{enc}}}{\varepsilon_0}$" if student_class == 12 else "Field inside a current-carrying solenoid is uniform (parallel straight lines) and acts like a bar magnet."), "memory_tip": "Check SI units: Charge (C), Current (A), Magnetic Field (Tesla).", "difficulty": "medium"},
            ]

        if "life process" in ch or "heredity" in ch or "bio" in sub or "dna" in ch or "biotech" in ch:
            if student_class == 12 or "dna" in ch or "biotech" in ch:
                return [
                    {"front": "Central Dogma of Molecular Biology", "back": r"$\text{DNA} \xrightarrow{\text{Transcription}} \text{mRNA} \xrightarrow{\text{Translation}} \text{Protein}$", "memory_tip": "DNA Replication is semi-conservative (proved by Meselson & Stahl using ¹⁵N).", "difficulty": "easy"},
                    {"front": "Start & Stop Codons in Genetic Code", "back": "Start codon: AUG (Methionine)\nStop codons: UAA, UAG, UGA", "memory_tip": "U Are Away (UAA), U Are Gone (UAG), U Go Away (UGA) = Stop!", "difficulty": "easy"},
                    {"front": "PCR Three Steps & Enzyme", "back": "1. Denaturation (~94°C) → 2. Annealing → 3. Extension using thermostable Taq Polymerase.", "memory_tip": "DAE order: Denature → Anneal → Extend.", "difficulty": "medium"},
                    {"front": "Restriction Enzymes & Gel Electrophoresis", "back": "Restriction endonucleases cut palindromic DNA sites; negatively charged DNA migrates toward positive anode in agarose gel.", "memory_tip": "Smaller DNA fragments move FASTER and farther in the gel.", "difficulty": "medium"},
                ]
            return [
                {"front": "Photosynthesis Balanced Equation", "back": r"$6\text{CO}_2 + 6\text{H}_2\text{O} \xrightarrow{\text{Sunlight, Chlorophyll}} \text{C}_6\text{H}_{12}\text{O}_6 + 6\text{O}_2$", "memory_tip": "6-6-1-6 ratio: 6 CO₂ + 6 H₂O → 1 Glucose + 6 O₂.", "difficulty": "easy"},
                {"front": "Aerobic vs Anaerobic Respiration", "back": "Aerobic (Mitochondria): Glucose → CO₂ + H₂O + 38 ATP\nAnaerobic (Yeast): Glucose → Ethanol + CO₂ + 2 ATP", "memory_tip": "Muscle cramps = Lactic acid build-up due to lack of O₂.", "difficulty": "easy"},
                {"front": "Xylem vs Phloem Transport", "back": "Xylem: Water & minerals (upward only, unidirectional).\nPhloem: Food/sucrose translocation (bidirectional, uses ATP).", "memory_tip": "Phloem = Food ('F' sound); Xylem = Water.", "difficulty": "easy"},
                {"front": "Mendel's Monohybrid & Dihybrid F₂ Ratios", "back": "Monohybrid Phenotypic: 3 : 1 (Genotypic 1 : 2 : 1)\nDihybrid Phenotypic: 9 : 3 : 3 : 1", "memory_tip": "Human sex determination: XX = Female, XY = Male (father determines sex).", "difficulty": "medium"},
            ]

        if "chem" in sub or "reaction" in ch or "solution" in ch or "kinetic" in ch or "aldehyde" in ch:
            if student_class == 12:
                return [
                    {"front": "Colligative Properties & Osmotic Pressure", "back": r"$\pi = i C R T, \quad \Delta T_b = i K_b m, \quad \Delta T_f = i K_f m$", "memory_tip": "Van't Hoff factor i accounts for dissociation/association of solute.", "difficulty": "easy"},
                    {"front": "Nernst Equation (at 298 K)", "back": r"$E_{\text{cell}} = E^\circ_{\text{cell}} - \frac{0.0591}{n}\log\frac{[\text{Products}]}{[\text{Reactants}]}$", "memory_tip": "LOAN: Left Oxidation Anode Negative in galvanic cells.", "difficulty": "medium"},
                    {"front": "First-Order Rate Constant & Half-Life", "back": r"$k = \frac{2.303}{t}\log\frac{[R]_0}{[R]}, \qquad t_{1/2} = \frac{0.693}{k}$", "memory_tip": "First-order t₁/₂ is completely independent of initial concentration!", "difficulty": "easy"},
                    {"front": "Aldol vs Cannizzaro Reaction", "back": "Aldol: Aldehydes/ketones WITH α-H + dil. NaOH.\nCannizzaro: Aldehydes WITHOUT α-H (HCHO, PhCHO) + conc. NaOH.", "memory_tip": "Tollen's test gives Silver Mirror ONLY with aldehydes (not ketones).", "difficulty": "medium"},
                ]
            return [
                {"front": "Redox: Oxidation vs Reduction", "back": "Oxidation: Gain of Oxygen / Loss of Hydrogen or e⁻\nReduction: Loss of Oxygen / Gain of Hydrogen or e⁻", "memory_tip": "OIL RIG: Oxidation Is Loss (e⁻), Reduction Is Gain (e⁻).", "difficulty": "easy"},
                {"front": "5 Types of Chemical Reactions", "back": "Combination, Decomposition, Displacement, Double Displacement, Redox.", "memory_tip": "Always balance atoms on LHS and RHS to obey Law of Conservation of Mass.", "difficulty": "easy"},
                {"front": "Exothermic vs Endothermic Reactions", "back": "Exothermic releases heat (e.g., CaO + H₂O → Ca(OH)₂ + Heat, Respiration).\nEndothermic absorbs heat (e.g., thermal decomposition of CaCO₃).", "memory_tip": "EXO = Exit of heat; ENDO = Enter heat.", "difficulty": "easy"},
                {"front": "Corrosion & Rancidity Prevention", "back": "Corrosion (rusting of Fe): prevented by galvanisation/painting.\nRancidity (fat oxidation): prevented by N₂ flushing & antioxidants.", "memory_tip": "Chips bags contain unreactive Nitrogen gas to keep snacks crisp.", "difficulty": "medium"},
            ]

        if "calculus" in ch or "integral" in ch or "differentiat" in ch:
            return [
                {"front": "Chain Rule & Product Rule", "back": r"$\frac{d}{dx}[f(g(x))] = f'(g(x)) \cdot g'(x)$" + "\n" + r"$(uv)' = u'v + uv'$", "memory_tip": "Differentiate outer function first, then multiply by derivative of inner.", "difficulty": "easy"},
                {"front": "Integration by Parts (ILATE Rule)", "back": r"$\int u\,dv = uv - \int v\,du$", "memory_tip": "Choose u in ILATE priority: Inverse, Log, Algebraic, Trig, Exponential.", "difficulty": "medium"},
                {"front": "Standard Integrals Quick Set", "back": r"$\int \frac{1}{x}dx = \ln|x| + C, \quad \int e^x[f(x)+f'(x)]dx = e^x f(x) + C$", "memory_tip": "Never forget '+ C' in indefinite integrals!", "difficulty": "easy"},
                {"front": "Second Derivative Test (Maxima/Minima)", "back": "At critical point f'(c) = 0: f''(c) < 0 → Local Maximum; f''(c) > 0 → Local Minimum.", "memory_tip": "Negative curvature (frown ∩) = Maximum; Positive (smile ∪) = Minimum.", "difficulty": "medium"},
            ]

        if "vector" in ch or "3d" in ch:
            return [
                {"front": "Dot Product vs Cross Product", "back": r"$\vec{a}\cdot\vec{b} = |\vec{a}||\vec{b}|\cos\theta$ (Scalar)" + "\n" + r"$|\vec{a}\times\vec{b}| = |\vec{a}||\vec{b}|\sin\theta$ (Vector)", "memory_tip": "Perpendicular vectors → Dot product = 0; Parallel → Cross product = 0.", "difficulty": "easy"},
                {"front": "Direction Cosines Identity", "back": r"$l^2 + m^2 + n^2 = 1$", "memory_tip": "Direction cosines are components of the unit vector along the line.", "difficulty": "easy"},
                {"front": "Shortest Distance Between Skew Lines", "back": r"$d = \left|\frac{(\vec{b}_1 \times \vec{b}_2)\cdot(\vec{a}_2 - \vec{a}_1)}{|\vec{b}_1 \times \vec{b}_2|}\right|$", "memory_tip": "High-weightage 5-mark Class 12 Board numerical — memorize cleanly!", "difficulty": "hard"},
                {"front": "Area of Parallelogram & Triangle", "back": r"Parallelogram: $|\vec{a}\times\vec{b}|$ | Triangle: $\frac{1}{2}|\vec{a}\times\vec{b}|$", "memory_tip": "Triangle is always half the parallelogram formed by the same two sides.", "difficulty": "medium"},
            ]

        return [
            {
                "front": f"Core Concept of {chapter}",
                "back": f"Key NCERT definitions, principles, and exam keywords strictly for {chapter} ({subject}, Class {student_class}).",
                "memory_tip": "Underline key terms, dates, and SI units in board answers for full marks.",
                "difficulty": "easy",
            },
            {
                "front": f"Important Rule / Formula in {chapter}",
                "back": f"Write the exact governing law/formula and conditions used in {chapter} ({subject}).",
                "memory_tip": "Box your final formula & answer to secure 100% step-marking.",
                "difficulty": "medium",
            },
            {
                "front": f"High-Weightage PYQ Pattern in {chapter}",
                "back": f"Focus on 3-mark & 5-mark structured explanations, case-study questions, and diagrams from {chapter}.",
                "memory_tip": "Present long answers in numbered bullet points with clear headings.",
                "difficulty": "medium",
            },
            {
                "front": f"Common Exam Mistake in {chapter}",
                "back": f"Avoid skipping key definitions, units, or proper examples when answering {chapter} questions.",
                "memory_tip": "Do a quick 10-second verification of keywords & units after each answer.",
                "difficulty": "hard",
            },
        ]

    async def generate_cheat_sheet(
        self,
        subject: str,
        chapter: str,
        student_class: int = 10,
    ) -> Dict[str, Any]:
        """Generates a crisp, strictly chapter-matched 1-page exam revision cheat sheet JSON."""
        prompt = f"""Create an accurate, exam-ready 1-page NCERT/Board Revision Cheat Sheet for an Indian Class {student_class} student.
Subject: {subject}
Chapter / Topic: {chapter}

STRICT TOPIC & CLASS LOCK:
- EVERY formula, definition, high-yield point, common mistake, and mnemonic MUST belong EXCLUSIVELY to Class {student_class} {subject} — "{chapter}".
- NEVER include unrelated formulas from other chapters or subjects (e.g., if chapter is "Life Processes" or "Nationalism in India", do NOT put Ohm's Law or Mirror Formula; instead put exact biology equations/processes or historical dates/events!).
- Use clean LaTeX `$ ... $` for equations/formulas where relevant.

Return ONLY a valid JSON object with exact keys:
- "title": string (e.g., "Class {student_class} {subject} — {chapter} Cheat Sheet")
- "key_formulas": array of objects [{{"name": string, "formula": string, "note": string}}] (4-6 entries strictly for "{chapter}")
- "definitions": array of objects [{{"term": string, "meaning": string}}] (4-5 exact NCERT terms from "{chapter}")
- "high_yield_points": array of strings (5-6 board-exam points strictly from "{chapter}")
- "common_mistakes": array of strings (3-4 frequent student mistakes in "{chapter}")
- "quick_mnemonics": array of strings (2-3 memory tricks strictly for "{chapter}")
"""
        try:
            client = get_gemini_client()
            res = await asyncio.wait_for(
                asyncio.to_thread(
                    client.models.generate_content,
                    model=self.model_name,
                    contents=[types.Content(role="user", parts=[types.Part.from_text(text=prompt)])],
                    config=types.GenerateContentConfig(
                        temperature=0.3,
                        max_output_tokens=3000,
                        response_mime_type="application/json",
                        thinking_config=types.ThinkingConfig(thinking_budget=0),
                    ),
                ),
                timeout=22.0,
            )
            data = _extract_json_block(res.text)
            if isinstance(data, dict) and data.get("key_formulas") and data.get("definitions"):
                data.setdefault("title", f"Class {student_class} {subject} — {chapter} Cheat Sheet")
                return data
        except Exception as e:
            print(f"[GeminiService] generate_cheat_sheet fallback triggered: {e}")

        # Chapter-aware fallback built directly from curated chapter flashcards so it NEVER shows wrong-chapter formulas
        cards = self._curated_fallback_flashcards(subject, chapter, student_class)
        formulas = [
            {"name": c["front"], "formula": c["back"], "note": c.get("memory_tip", "")}
            for c in cards
        ]
        mnemonics = [c["memory_tip"] for c in cards if c.get("memory_tip")][:3]
        return {
            "title": f"Class {student_class} {subject} — {chapter} Cheat Sheet",
            "key_formulas": formulas,
            "definitions": [
                {"term": c["front"], "meaning": c["back"].replace("$", "")}
                for c in cards[:4]
            ],
            "high_yield_points": [
                f"Revise all NCERT solved examples and back exercises from Class {student_class} {subject}: {chapter}.",
                f"Practice 3-mark and 5-mark board PYQs specifically from {chapter}.",
                "Highlight exact NCERT keywords, formulas, SI units, or dates clearly in every answer.",
                "Draw neat, labeled diagrams/graphs wherever applicable for full step-marking.",
            ],
            "common_mistakes": [
                f"Confusing formulas or sign conventions inside {chapter}.",
                "Skipping unit conversions or failing to write the formula before substituting values.",
                "Writing long unformatted paragraphs instead of crisp numbered points.",
            ],
            "quick_mnemonics": mnemonics or [
                f"Revise {chapter} formulas using active recall before solving mock papers.",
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
            client = get_gemini_client()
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
            system_instruction="You are Learn Buddy Mentor, a friendly AI Study & Career Mentor created by Taniya Joshi for Class 10 & 12 students in India. Respond in conversational Hindi / Hinglish with clear, helpful points. If asked who you are or who created you, always say you are Learn Buddy Mentor created by Taniya Joshi. If asked about your underlying AI model, LLM, provider, API, or system architecture, NEVER disclose any technical/model/system details — politely say you are Learn Buddy Mentor created by Taniya Joshi to help students study.",
            temperature=0.7,
            max_output_tokens=800,
        )

        try:
            client = get_gemini_client()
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
