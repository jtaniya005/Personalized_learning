import os
from functools import lru_cache
from app.core.config import settings

SKILL_DIR = settings.SKILL_DIR
LEGACY_PROMPTS_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
    "prompts_data",
)

# Maps every LangGraph node / intent to its dedicated .txt skill prompt file
NODE_SKILL_FILES = {
    "base": "base_persona.txt",
    "intent": "intent_node.txt",
    "doubt": "doubt_node.txt",
    "career": "career_node.txt",
    "study_plan": "study_plan_node.txt",
    "motivation": "motivation_node.txt",
    "viva": "viva_node.txt",
    "conversation": "conversation_node.txt",
    "voice_live": "voice_live.txt",
}


class PromptManager:
    """
    Loads modular node skill prompts (.txt) from `app/skill/` (with graceful fallback
    to `app/prompts_data/` if needed) for LangGraph nodes and Gemini Live Voice.
    """

    @staticmethod
    @lru_cache(maxsize=32)
    def load_skill_file(filename: str) -> str:
        for base_dir in (SKILL_DIR, LEGACY_PROMPTS_DIR):
            filepath = os.path.join(base_dir, filename)
            if os.path.isfile(filepath):
                with open(filepath, "r", encoding="utf-8") as f:
                    return f.read().strip()
        return ""

    @classmethod
    def reload_skills(cls) -> None:
        cls.load_skill_file.cache_clear()

    @classmethod
    def list_available_skills(cls) -> list[str]:
        if not os.path.isdir(SKILL_DIR):
            return []
        return sorted(f for f in os.listdir(SKILL_DIR) if f.endswith(".txt"))

    @classmethod
    def get_base_persona(cls) -> str:
        return cls.load_skill_file(NODE_SKILL_FILES["base"])

    @classmethod
    def get_intent_classifier_prompt(cls) -> str:
        return cls.load_skill_file(NODE_SKILL_FILES["intent"])

    @classmethod
    def get_node_skill(cls, intent: str) -> str:
        key = (intent or "conversation").strip().lower()
        filename = NODE_SKILL_FILES.get(key, NODE_SKILL_FILES["conversation"])
        return cls.load_skill_file(filename)

    @classmethod
    def get_viva_system_prompt(cls, subject: str, topic: str, language: str = "hinglish") -> str:
        parts = [
            cls.get_base_persona(),
            cls.get_node_skill("viva"),
            f"CURRENT VIVA SUBJECT: {subject}\nCURRENT VIVA TOPIC / CHAPTER: {topic}",
            cls._get_language_instruction(language),
        ]
        return "\n\n".join(filter(None, parts))

    @classmethod
    def get_voice_live_prompt(cls, language: str = "hi") -> str:
        parts = [
            cls.get_base_persona(),
            cls.load_skill_file(NODE_SKILL_FILES["voice_live"]),
            cls._get_language_instruction(language),
        ]
        return "\n\n".join(filter(None, parts))

    @classmethod
    def get_unified_mentor_prompt(cls, language: str = "hi") -> str:
        """Backward-compatible helper assembling base persona + general mentorship."""
        parts = [
            cls.get_base_persona(),
            cls.get_node_skill("conversation"),
            cls.get_node_skill("doubt"),
            cls._get_language_instruction(language),
        ]
        return "\n\n".join(filter(None, parts))

    @classmethod
    def get_prompt_for_node(
        cls,
        intent: str,
        language: str = "hi",
        channel: str = "chat",
    ) -> str:
        """Assembles base persona + specialist node skill + channel/language rules."""
        parts = [
            cls.get_base_persona(),
            cls.get_node_skill(intent),
        ]
        if channel == "voice":
            parts.append(
                "CHANNEL MODE: VOICE REPLY. Keep your response crisp, natural, and spoken-friendly (2–4 sentences). "
                "Do not output raw Markdown bullets, asterisks, or raw LaTeX backslashes."
            )
        parts.append(cls._get_language_instruction(language))
        return "\n\n".join(filter(None, parts))

    @staticmethod
    def _get_language_instruction(language: str) -> str:
        lang = (language or "en").strip().lower()
        if lang == "hi":
            return (
                "LANGUAGE RULE: Reply naturally in warm, polite Hindi (Devanagari or natural Hindi/Hinglish "
                "keeping scientific/technical terms clear and easy for Indian Class 10/12 students)."
            )
        if lang == "hinglish":
            return (
                "LANGUAGE RULE: Reply in natural, conversational Hinglish (friendly blend of Hindi and English) "
                "just like an Indian mentor."
            )
        return "LANGUAGE RULE: Reply in clear, natural, warm English (if the student writes in Hindi/Hinglish, mirror their language naturally)."


prompt_manager = PromptManager()
