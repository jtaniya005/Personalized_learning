import os
import threading
from concurrent.futures import ThreadPoolExecutor
from typing import Any, Dict, List

# Workarounds for PyTorch DLL conflict and CPU only usage
os.environ["KMP_DUPLICATE_LIB_OK"] = "TRUE"
os.environ["CUDA_VISIBLE_DEVICES"] = ""

from pinecone import Pinecone
from app.core.config import settings


class RAGService:
    """
    Pinecone Multi-Namespace Vector RAG Service (`learn-buddy` index).
    Active namespaces:
      - `careers` (331+ vectors: roadmaps, skills, exams, AI impact, future scope)
      - `colleges` (56+ vectors: locations, type, courses, entrance exams)
      - `syllabus` (280+ vectors: Class 10 & 12 Science/Commerce/Arts chapters & topics)
      - `faqs` (5,760+ vectors: student FAQs & multilingual query patterns)
      - `conversations` (1,274+ vectors: Hindi/English/Hinglish student Q&A)
    """
    _instance = None

    def __new__(cls, *args, **kwargs):
        if not cls._instance:
            cls._instance = super(RAGService, cls).__new__(cls, *args, **kwargs)
            cls._instance._initialized = False
        return cls._instance

    def __init__(self):
        if self._initialized:
            return

        self.api_key = settings.PINECONE_API_KEY
        self.index_name = settings.PINECONE_INDEX_NAME or "learn-buddy"
        self.pc = None
        self.index = None
        self.model = None
        self._executor = ThreadPoolExecutor(max_workers=5)
        self._model_lock = threading.Lock()

        if self.api_key:
            try:
                print(f"[RAGService] Connecting to Pinecone index '{self.index_name}'...")
                self.pc = Pinecone(api_key=self.api_key)
                self.index = self.pc.Index(self.index_name)
                print(f"[RAGService] Connected to Pinecone index '{self.index_name}'!")
            except Exception as e:
                print(f"[warn] RAGService Pinecone init skipped/failed: {e}")
        else:
            print("[info] RAGService: PINECONE_API_KEY not configured; using curated fallback.")

        self._model_attempted = False
        self._initialized = True

    def _ensure_model(self, wait: bool = True):
        if self.model is not None:
            return self.model
        if not wait and self._model_lock.locked():
            return None
        acquired = self._model_lock.acquire(blocking=wait)
        if not acquired:
            return self.model
        try:
            if self.model is not None or self._model_attempted:
                return self.model
            try:
                from sentence_transformers import SentenceTransformer

                print("[RAGService] Loading SentenceTransformer embedding model (all-mpnet-base-v2)...")
                try:
                    # Fast local-cache load first (avoids 45s+ HF Hub network stalls)
                    self.model = SentenceTransformer("all-mpnet-base-v2", local_files_only=True)
                except Exception:
                    self.model = SentenceTransformer("all-mpnet-base-v2")
                print("[RAGService] Embedding model loaded and ready.")
            except Exception as e:
                print(f"[warn] RAGService SentenceTransformer loading skipped/failed: {e}")
            finally:
                self._model_attempted = True
            return self.model
        finally:
            self._model_lock.release()

    def warmup(self) -> bool:
        """Pre-loads the embedding model so the first live voice/chat query is fast."""
        if not self.index:
            return False
        return self._ensure_model() is not None

    def query_namespace(self, query: str, namespace: str, top_k: int = 3) -> List[Dict[str, Any]]:
        """Embeds query and searches a single Pinecone namespace."""
        if not self.index or not (query or "").strip():
            return []
        model = self._ensure_model(wait=False)
        if not model:
            return []
        try:
            query_vector = model.encode(query).tolist()
            results = self.index.query(
                namespace=namespace,
                vector=query_vector,
                top_k=top_k,
                include_metadata=True,
            )
            return [
                {
                    "id": match.id,
                    "score": float(match.score or 0.0),
                    "namespace": namespace,
                    "metadata": match.metadata or {},
                }
                for match in (results.matches or [])
            ]
        except Exception as e:
            print(f"[RAGService] Error querying namespace '{namespace}': {e}")
            return []

    def query_multiple_namespaces(
        self,
        query: str,
        namespaces: List[str],
        top_k_per_ns: int = 3,
        min_score: float = 0.28,
    ) -> Dict[str, List[Dict[str, Any]]]:
        """
        Encodes the query ONCE and queries multiple Pinecone namespaces in parallel
        for low-latency Voice AI & LangGraph retrieval.
        """
        if not self.index or not (query or "").strip():
            return {}
        model = self._ensure_model(wait=False)
        if not model:
            return {}

        try:
            query_vector = model.encode(query).tolist()
        except Exception as e:
            print(f"[RAGService] Encoding failed: {e}")
            return {}

        def _query_one(ns: str) -> tuple[str, List[Dict[str, Any]]]:
            try:
                res = self.index.query(
                    namespace=ns,
                    vector=query_vector,
                    top_k=top_k_per_ns,
                    include_metadata=True,
                )
                items = []
                for match in (res.matches or []):
                    sc = float(match.score or 0.0)
                    if sc >= min_score:
                        items.append({
                            "id": match.id,
                            "score": sc,
                            "namespace": ns,
                            "metadata": match.metadata or {},
                        })
                return ns, items
            except Exception as err:
                print(f"[RAGService] Parallel query error on '{ns}': {err}")
                return ns, []

        futures = [self._executor.submit(_query_one, ns) for ns in namespaces]
        grouped: Dict[str, List[Dict[str, Any]]] = {}
        for fut in futures:
            ns, items = fut.result()
            if items:
                grouped[ns] = items
        return grouped

    def search_career_and_colleges(self, query: str) -> str:
        """Searches `careers`, `colleges`, and `faqs` in Pinecone and formats grounded context."""
        grouped = self.query_multiple_namespaces(
            query=query,
            namespaces=["careers", "colleges", "faqs"],
            top_k_per_ns=3,
            min_score=0.25,
        )
        if not grouped:
            return ""

        sections: List[str] = []

        if grouped.get("careers"):
            blocks = []
            for m in grouped["careers"][:3]:
                meta = m["metadata"]
                title = meta.get("career_name") or meta.get("career_title") or meta.get("title", "Career")
                stream = meta.get("stream", "")
                qual = meta.get("min_qualification", "")
                demand = meta.get("future_demand", "")
                txt = str(meta.get("text", meta.get("description", "")))[:650]
                blocks.append(
                    f"• Career: {title} | Stream: {stream} | Qualification: {qual} | Demand: {demand}\n  {txt}"
                )
            sections.append("VERIFIED CAREERS DATA:\n" + "\n".join(blocks))

        if grouped.get("colleges"):
            blocks = []
            for m in grouped["colleges"][:3]:
                meta = m["metadata"]
                cname = meta.get("college_name") or meta.get("title", "College")
                loc = meta.get("location", "")
                ctype = meta.get("type", "")
                courses = meta.get("courses", "")
                exams = meta.get("exams", "")
                blocks.append(
                    f"• College: {cname} ({loc} | {ctype}) — Courses: {courses} | Entrance Exams: {exams}"
                )
            sections.append("VERIFIED COLLEGES DATA:\n" + "\n".join(blocks))

        if grouped.get("faqs"):
            blocks = []
            for m in grouped["faqs"][:2]:
                meta = m["metadata"]
                q = meta.get("question", "")
                a = meta.get("answer", "") or str(meta.get("text", ""))[:350]
                if q or a:
                    blocks.append(f"• Q: {q}\n  A: {a[:400]}")
            if blocks:
                sections.append("RELEVANT STUDENT FAQs:\n" + "\n".join(blocks))

        return "\n\n".join(sections)

    def search_syllabus_and_faqs(self, query: str) -> str:
        """Searches `syllabus`, `faqs`, and `conversations` in Pinecone for NCERT/study grounding."""
        grouped = self.query_multiple_namespaces(
            query=query,
            namespaces=["syllabus", "faqs", "conversations"],
            top_k_per_ns=2,
            min_score=0.26,
        )
        if not grouped:
            return ""

        sections: List[str] = []
        if grouped.get("syllabus"):
            blocks = []
            for m in grouped["syllabus"][:2]:
                meta = m["metadata"]
                cls_lvl = meta.get("class_level", "")
                subj = meta.get("subject", "")
                chap = meta.get("chapter_name", "")
                topics = meta.get("topics_covered", "")
                txt = str(meta.get("text", ""))[:450]
                blocks.append(f"• [{cls_lvl} | {subj}] {chap} — Topics: {topics}\n  {txt}")
            sections.append("VERIFIED NCERT SYLLABUS DATA:\n" + "\n".join(blocks))

        if grouped.get("faqs"):
            blocks = []
            for m in grouped["faqs"][:2]:
                meta = m["metadata"]
                q = meta.get("question", "")
                a = meta.get("answer", "")
                if q and a:
                    blocks.append(f"• Q: {q}\n  A: {a[:320]}")
            if blocks:
                sections.append("HELPFUL FAQ REFERENCE:\n" + "\n".join(blocks))

        if grouped.get("conversations"):
            blocks = []
            for m in grouped["conversations"][:2]:
                meta = m["metadata"]
                txt = str(meta.get("text", "") or meta.get("response", ""))[:320]
                if txt:
                    blocks.append(f"• {txt}")
            if blocks:
                sections.append("MENTOR Q&A REFERENCE:\n" + "\n".join(blocks))

        return "\n\n".join(sections)


rag_service = RAGService()
