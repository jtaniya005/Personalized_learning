# Learn Buddy — Personalized Learning Ecosystem

This workspace contains two **completely self-contained, independently deployable** projects — each with its own `.gitignore`, `.env.example`, dependencies, and documentation:

| Project | Folder | Stack | Standalone Files |
|---|---|---|---|
| **Frontend App** | [`learn_buddy/`](./learn_buddy/README.md) | Flutter 3.19+ / Dart, Material 3, Firebase Auth, `fl_chart`, `flutter_markdown`, `flutter_math_fork`, `pdf`/`printing` | `.gitignore`, `.env.example`, `pubspec.yaml`, `firebase.json`, `README.md` |
| **Backend API** | [`learn_buddy_backend/`](./learn_buddy_backend/README.md) | Python FastAPI, SQLAlchemy (Postgres/SQLite), Gemini 2.5 Flash & Live WebSocket, Pinecone RAG, ChromaDB, Tesseract/OpenCV OCR, Edge-TTS | `.gitignore`, `.env`, `.env.example`, `Dockerfile`, `docker-compose.yml`, `.dockerignore`, `requirements.txt`, `chroma_data/`, `sql_app.db`, `README.md` |

---

## Quick Start

### 1. Run Backend (`learn_buddy_backend/`)
```bash
cd learn_buddy_backend
cp .env.example .env          # Fill in your keys (or edit existing .env)
.\venv\Scripts\activate       # Windows (macOS/Linux: source venv/bin/activate)
pip install -r requirements.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```
Or run with Docker directly inside `learn_buddy_backend/`:
```bash
cd learn_buddy_backend
docker compose up --build
```

### 2. Run Frontend (`learn_buddy/`)
```bash
cd learn_buddy
flutter pub get
flutter run
```
