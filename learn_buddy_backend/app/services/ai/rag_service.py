import os

# Workarounds for PyTorch DLL conflict and CPU only usage
os.environ["KMP_DUPLICATE_LIB_OK"] = "TRUE"
os.environ["CUDA_VISIBLE_DEVICES"] = ""

from pinecone import Pinecone
from app.core.config import settings


class RAGService:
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

        if self.api_key:
            try:
                print("RAGService: Connecting to Pinecone...")
                self.pc = Pinecone(api_key=self.api_key)
                self.index = self.pc.Index(self.index_name)
            except Exception as e:
                print(f"[warn] RAGService Pinecone init skipped/failed: {e}")
        else:
            print("[info] RAGService: PINECONE_API_KEY not configured; using curated fallback.")

        self._model_attempted = False
        self._initialized = True
        print("RAGService: Ready (lazy embedding model loading enabled)!")

    def _ensure_model(self):
        if self.model is not None or self._model_attempted:
            return self.model
        self._model_attempted = True
        try:
            from sentence_transformers import SentenceTransformer
            print("RAGService: Loading local SentenceTransformer model (all-mpnet-base-v2)...")
            self.model = SentenceTransformer("all-mpnet-base-v2")
        except Exception as e:
            print(f"[warn] RAGService SentenceTransformer loading skipped/failed: {e}")
        return self.model

    def query_namespace(self, query: str, namespace: str, top_k: int = 3) -> list[dict]:
        """
        Embeds the query and searches inside the specified Pinecone namespace.
        Available namespaces: 'careers', 'colleges', 'syllabus', 'faqs', 'conversations'
        """
        if not self.index:
            return []
        model = self._ensure_model()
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
            matches = []
            for match in results.matches:
                matches.append({
                    "id": match.id,
                    "score": match.score,
                    "metadata": match.metadata,
                })
            return matches
        except Exception as e:
            print(f"RAGService Error querying namespace '{namespace}': {e}")
            return []


rag_service = RAGService()
