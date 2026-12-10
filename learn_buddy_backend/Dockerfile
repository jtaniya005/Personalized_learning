FROM python:3.11-slim

# Prevent Python from writing .pyc files, enable unbuffered logging, and set Linux Tesseract path
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    TESSERACT_CMD=/usr/bin/tesseract \
    PORT=2500 \
    HF_HOME=/app/.cache/huggingface

WORKDIR /app

# Install OS-level dependencies for OpenCV, PyMuPDF, Tesseract OCR, and healthchecks
RUN apt-get update && apt-get install -y --no-install-recommends \
    tesseract-ocr \
    tesseract-ocr-eng \
    tesseract-ocr-hin \
    libgl1 \
    libglib2.0-0 \
    build-essential \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Install PyTorch CPU first (saves ~2.5GB of CUDA wheels)
RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir torch --index-url https://download.pytorch.org/whl/cpu

# Install Python dependencies (includes uvicorn[standard], websockets, PyJWT)
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy source code
COPY . .

# Create persistent cache/data directories
RUN mkdir -p /app/chroma_data /app/.cache/huggingface

# Expose default port 2500 (also respects dynamic $PORT env var if overridden)
EXPOSE 2500

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD curl -f http://localhost:${PORT:-2500}/health || exit 1

# Single worker for embedded ChromaDB safety + proxy headers for HTTPS/WSS reverse proxies
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-2500} --workers 1 --proxy-headers --forwarded-allow-ips='*'"]
