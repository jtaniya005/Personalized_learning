import os
from functools import lru_cache

PROMPTS_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "prompts_data")

class PromptManager:
    """
    Manages modular prompt loading, caching, and intent-based dynamic assembly.
    Files stored in app/prompts_data/:
      - base_mentor.txt: Name, creator, core tone & empathy
      - doubt.txt: Academic & technical doubts solving rules
      - conversation.txt: Spurly onboarding & student details collection
      - motivation.txt: 20 motivational quotes & demotivation handling
      - demo.txt: Showcase & demo presentation rules
    """

    @staticmethod
    def load_prompt_file(filename: str) -> str:
        filepath = os.path.join(PROMPTS_DIR, filename)
        if not os.path.exists(filepath):
            return ""
        with open(filepath, "r", encoding="utf-8") as f:
            return f.read().strip()

    @classmethod
    def get_base_mentor(cls) -> str:
        return cls.load_prompt_file("base_mentor.txt")

    @classmethod
    def get_doubt_rules(cls) -> str:
        return cls.load_prompt_file("doubt.txt")

    @classmethod
    def get_conversation_rules(cls) -> str:
        return cls.load_prompt_file("conversation.txt")

    @classmethod
    def get_motivation_rules(cls) -> str:
        return cls.load_prompt_file("motivation.txt")

    @classmethod
    def get_demo_rules(cls) -> str:
        return cls.load_prompt_file("demo.txt")

    @classmethod
    def get_viva_rules(cls) -> str:
        return cls.load_prompt_file("viva.txt")

    @classmethod
    def get_viva_system_prompt(cls, subject: str, topic: str, language: str = "hi") -> str:
        parts = [
            cls.get_base_mentor(),
            cls.get_viva_rules(),
            f"CURRENT VIVA SUBJECT: {subject}\nCURRENT VIVA TOPIC / CHAPTER: {topic}",
            cls._get_language_instruction(language),
        ]
        return "\n\n".join(filter(None, parts))

    @classmethod
    def get_unified_mentor_prompt(cls, language: str = "hi") -> str:
        """
        Assembles a single, all-in-one AI Student Mentor at Spurly.
        Dynamically handles:
        - Welcoming & collecting Name, Class, Course
        - Solving academic & technical doubts
        - Boosting confidence with 20 motivational quotes
        - Adapting automatically based on user's intent
        """
        parts = [
            cls.get_base_mentor(),
            cls.get_conversation_rules(),
            cls.get_doubt_rules(),
            cls.get_motivation_rules(),
        ]
        lang_note = cls._get_language_instruction(language)
        if lang_note:
            parts.append(lang_note)
        return "\n\n".join(filter(None, parts))

    @classmethod
    def get_mentor_system_prompt(cls, language: str = "hi") -> str:
        return cls.get_unified_mentor_prompt(language)

    @classmethod
    def get_details_agent_prompt(cls, language: str = "hi") -> str:
        """
        Assembles Details Agent prompt for Spurly onboarding.
        """
        parts = [
            cls.get_base_mentor(),
            cls.get_conversation_rules(),
            cls.get_motivation_rules(),
        ]
        lang_note = cls._get_language_instruction(language)
        if lang_note:
            parts.append(lang_note)
        return "\n\n".join(filter(None, parts))

    @classmethod
    def get_prompt_by_intent(cls, intent: str, language: str = "hi") -> str:
        """
        Dynamic prompt assembly based on detected user intent:
        - 'doubt': academic/coding questions
        - 'conversation': onboarding / details collection
        - 'motivation': student feeling low, needs quote/boost
        - 'demo': presentation / evaluator mode
        """
        intent = intent.lower()
        if intent == "conversation" or intent == "onboarding":
            return cls.get_details_agent_prompt(language)
        elif intent == "demo":
            return "\n\n".join([cls.get_base_mentor(), cls.get_demo_rules(), cls._get_language_instruction(language)])
        elif intent == "motivation":
            return "\n\n".join([cls.get_base_mentor(), cls.get_motivation_rules(), cls._get_language_instruction(language)])
        else: # default doubt solving mentor
            return cls.get_mentor_system_prompt(language)

    @staticmethod
    def _get_language_instruction(language: str) -> str:
        if language == "hi":
            return "Please converse and reply in natural, polite Hindi."
        elif language == "hinglish":
            return "Please converse and reply in natural, conversational Hinglish (blend of Hindi and English)."
        else:
            return "Please converse and reply in natural, clear English."

prompt_manager = PromptManager()
