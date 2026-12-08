import os
import re
import uuid
from datetime import datetime
from typing import List, Dict, Any, Optional
import chromadb
from app.core.config import settings

_LEGACY_TOOL_LEAK_RE = re.compile(
    r"(?:calling\s+`?switch_intent`?\s+with\s+`?intent=['\"]?\w+['\"]?`?\s*|"
    r"\s*[\(\[]\s*(?:switched\s+to|intent|node|mode|routing|tool|background)[^\]\)]*[\)\]]\s*)",
    re.IGNORECASE,
)


def _clean_stored_text(text: str) -> str:
    return _LEGACY_TOOL_LEAK_RE.sub("", text or "").strip()


class ChromaJourneyService:
    """
    Persistent ChromaDB student memory store.
    Stores every chat, photo-doubt, and live voice interaction keyed by `user_id`
    so Learn Buddy understands the student's ongoing academic journey, recurring
    doubts, career interests, and progress across sessions.
    """
    _instance = None

    def __new__(cls, *args, **kwargs):
        if not cls._instance:
            cls._instance = super(ChromaJourneyService, cls).__new__(cls, *args, **kwargs)
            cls._instance._initialized = False
        return cls._instance

    def __init__(self):
        if self._initialized:
            return

        persist_dir = settings.CHROMA_PERSIST_DIR
        os.makedirs(persist_dir, exist_ok=True)
        print(f"[ChromaDB] Initializing persistent student journey store at {persist_dir}...")
        self.client = chromadb.PersistentClient(path=persist_dir)
        self.collection = self.client.get_or_create_collection(
            name="student_learning_journey",
            metadata={"description": "Stores student chats, voice sessions, doubts, and learning journey"},
        )
        self._initialized = True
        print(f"[ChromaDB] Ready with {self.collection.count()} stored learning interactions.")

    def log_interaction(
        self,
        user_id: str,
        query: str,
        response: str,
        subject: Optional[str] = None,
        category: Optional[str] = None,
        intent: Optional[str] = None,
        channel: str = "chat",
    ) -> str:
        """Stores a student-mentor interaction in ChromaDB."""
        uid = str(user_id or "guest_student").strip() or "guest_student"
        clean_q = _clean_stored_text(query)
        clean_r = _clean_stored_text(response)
        if not clean_q and not clean_r:
            return ""

        doc_id = f"{uid}_{int(datetime.utcnow().timestamp() * 1000)}_{uuid.uuid4().hex[:6]}"
        content = f"[{channel.upper()} | {subject or 'General'}] Student: {clean_q}\nBuddy: {clean_r}"
        metadata = {
            "user_id": uid,
            "subject": str(subject or "General"),
            "category": str(category or "average"),
            "intent": str(intent or "conversation"),
            "channel": str(channel or "chat"),
            "timestamp": datetime.utcnow().isoformat(),
            "query": clean_q[:600],
            "response": clean_r[:1400],
        }

        try:
            self.collection.add(
                documents=[content],
                metadatas=[metadata],
                ids=[doc_id],
            )
            return doc_id
        except Exception as e:
            print(f"[ChromaDB] log_interaction error: {e}")
            return ""

    def retrieve_past_context(
        self,
        user_id: str,
        current_query: str,
        n_results: int = 3,
    ) -> List[Dict[str, Any]]:
        """Semantically retrieves the most relevant past interactions for this student."""
        uid = str(user_id or "").strip()
        if not uid or not (current_query or "").strip():
            return []
        try:
            user_rows = self.collection.get(where={"user_id": uid}, include=[])
            user_count = len(user_rows.get("ids", [])) if user_rows else 0
            if user_count == 0:
                return []

            k = min(max(1, n_results), user_count)
            results = self.collection.query(
                query_texts=[current_query],
                n_results=k,
                where={"user_id": uid},
            )

            matches = []
            if results and results.get("documents") and results["documents"][0]:
                for idx, doc in enumerate(results["documents"][0]):
                    meta = results["metadatas"][0][idx] if results.get("metadatas") else {}
                    matches.append({
                        "id": results["ids"][0][idx],
                        "interaction": doc,
                        "metadata": meta,
                    })
            return matches
        except Exception as e:
            print(f"[ChromaDB] retrieve_past_context error: {e}")
            return []

    def get_recent_history(self, user_id: str, limit: int = 25) -> List[Dict[str, Any]]:
        """Retrieves the student's latest chronological conversation history."""
        uid = str(user_id or "").strip()
        if not uid:
            return []
        try:
            results = self.collection.get(
                where={"user_id": uid},
                include=["metadatas"],
            )
            chats = []
            if results and results.get("ids"):
                metadatas = results.get("metadatas") or []
                for idx, doc_id in enumerate(results["ids"]):
                    meta = metadatas[idx] if idx < len(metadatas) and metadatas[idx] else {}
                    chats.append({
                        "id": doc_id,
                        "query": _clean_stored_text(meta.get("query", "")),
                        "response": _clean_stored_text(meta.get("response", "")),
                        "timestamp": meta.get("timestamp", ""),
                        "subject": meta.get("subject", "General"),
                        "channel": meta.get("channel", "chat"),
                    })
            chats.sort(key=lambda x: x.get("timestamp", ""))
            return chats[-limit:] if limit and len(chats) > limit else chats
        except Exception as e:
            print(f"[ChromaDB] get_recent_history error: {e}")
            return []

    def get_journey_context(
        self,
        user_id: str,
        current_query: str,
        semantic_k: int = 3,
        recent_k: int = 5,
    ) -> Dict[str, Any]:
        """
        Builds a rich student journey bundle combining:
        - Semantically related past doubts/career discussions
        - Latest chronological turns for conversational continuity
        - Frequently discussed subjects
        """
        semantic = self.retrieve_past_context(user_id, current_query, n_results=semantic_k)
        recent = self.get_recent_history(user_id, limit=recent_k)

        subjects_seen: list[str] = []
        for item in recent:
            subj = (item.get("subject") or "").strip()
            if subj and subj.lower() != "general" and subj not in subjects_seen:
                subjects_seen.append(subj)

        lines: list[str] = []
        seen_ids: set[str] = set()
        if recent:
            lines.append("Recent conversation turns:")
            for r in recent[-4:]:
                seen_ids.add(r.get("id", ""))
                q = (r.get("query") or "")[:180]
                a = (r.get("response") or "")[:220]
                lines.append(f"- Student ({r.get('subject', 'General')}): {q} -> Buddy: {a}")

        extra_sem = [m for m in semantic if m.get("id") not in seen_ids]
        if extra_sem:
            lines.append("Relevant earlier doubts/topics from student's journey:")
            for m in extra_sem[:3]:
                meta = m.get("metadata", {})
                lines.append(
                    f"- [{meta.get('subject', 'General')}] Student asked: {(meta.get('query') or '')[:180]}"
                )

        return {
            "semantic_matches": semantic,
            "recent_history": recent,
            "subjects_discussed": subjects_seen,
            "summary_text": "\n".join(lines),
        }

    def clear_user_history(self, user_id: str) -> int:
        """Clears stored history for a specific user_id (used on explicit reset)."""
        uid = str(user_id or "").strip()
        if not uid:
            return 0
        try:
            existing = self.collection.get(where={"user_id": uid}, include=[])
            ids = existing.get("ids", []) if existing else []
            if ids:
                self.collection.delete(ids=ids)
            return len(ids)
        except Exception as e:
            print(f"[ChromaDB] clear_user_history error: {e}")
            return 0


chroma_journey_service = ChromaJourneyService()
