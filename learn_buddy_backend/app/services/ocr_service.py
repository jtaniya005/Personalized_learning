import re
import json
import difflib
import io
import warnings
warnings.filterwarnings("ignore", category=FutureWarning, module="fitz")
import pymupdf as fitz
import cv2
import numpy as np
import pytesseract
from PIL import Image
from fastapi import HTTPException
from google.genai import types

from app.core.config import settings
from app.services.ai.gemini_service import get_gemini_client, _extract_json_block

import os
from pathlib import Path

# Configure Tesseract path cleanly across Linux Docker and Windows
if settings.TESSERACT_CMD:
    pytesseract.pytesseract.tesseract_cmd = settings.TESSERACT_CMD
elif os.name == "nt":
    # Fallback to default Windows installation path
    pytesseract.pytesseract.tesseract_cmd = r"C:\Program Files\Tesseract-OCR\tesseract.exe"

# Only override TESSDATA_PREFIX when a local tessdata folder with eng.traineddata exists
# (keeps Linux Docker's /usr/share/tesseract-ocr/*/tessdata intact!)
_local_tessdata = Path(__file__).parent.parent.parent / "tessdata"
if (_local_tessdata / "eng.traineddata").is_file():
    os.environ["TESSDATA_PREFIX"] = str(_local_tessdata)

KNOWN_SUBJECTS = [
    "Mathematics", "Science", "Social Science", "English", "Hindi",
    "Computer Applications", "Computer Science", "Information Technology",
    "Physics", "Chemistry", "Biology",
    "Accountancy", "Business Studies", "Economics",
    "History", "Political Science", "Geography",
]

# Pattern to extract subject name followed by 2-3 numbers (marks columns).
# Allows parenthesized text in subject names like "English (Sample)".
# Captures up to three numeric columns so we can figure out which is obtained vs total.
_MARKS_ROW = re.compile(
    r"(?:^\s*(?:\d+[\.)\]]?\s*)?)"                        # optional serial no.
    r"(?P<subject>[A-Za-z][A-Za-z .()\-]{2,45}?)"         # subject name (allows parens)
    r"\s+(?P<n1>\d{1,3}(?:\.\d+)?)"                       # first number
    r"(?:\s+(?P<n2>\d{1,3}(?:\.\d+)?))?"                  # second number (optional)
    r"(?:\s+(?P<n3>(?:[A-Za-z]\d|[A-Za-z+\-]{1,3}|\d{1,3}(?:\.\d+)?)))?" # third col: grade (e.g. A1, B+) or number
    r"\s*$",
    re.IGNORECASE,
)

# Legacy pattern: "subject : obtained / total" (colon-separated style)
MARK_LINE = re.compile(
    r"(?:^\s*(?:\d+[\.)\]]?\s*)?)(?P<subject>[A-Za-z][A-Za-z .()\-]{2,45}?)\s*[:\-\|]\s+"
    r"(?P<obtained>\d{1,3}(?:\.\d+)?)(?:\s*(?:/|out of|\\|\|)\s*(?P<total>\d{1,3}(?:\.\d+)?))?",
    re.IGNORECASE
)
PERCENT_LINE = re.compile(
    r"(percentage|aggregate|overall)\D{0,15}(?P<value>\d{1,3}(?:\.\d+)?)\s*%?",
    re.IGNORECASE,
)
_NAME_LINE = re.compile(
    r"(?:student'?s?\s*name|candidate'?s?\s*name|name\s*of\s*(?:student|candidate)|learner'?s?\s*name|name)\s*(?:[:\-]|\s{2,})\s*([A-Za-z .]{3,40})",
    re.IGNORECASE,
)
_CLASS_LINE = re.compile(
    r"class\s*[:\-]?\s*(IX|X[IT]I|X[IT]|XII|XI|X|9|10|11|12)\b",
    re.IGNORECASE,
)

def pdf_to_images(pdf_bytes: bytes) -> list[np.ndarray]:
    """Convert a PDF byte stream into a list of OpenCV-compatible numpy arrays (BGR)."""
    doc = fitz.open(stream=pdf_bytes, filetype="pdf")
    images = []
    for page in doc:
        pix = page.get_pixmap(dpi=300)
        img_array = np.frombuffer(pix.samples, dtype=np.uint8).reshape(pix.height, pix.width, pix.n)
        if pix.n == 4:
            img_array = cv2.cvtColor(img_array, cv2.COLOR_RGBA2BGR)
        elif pix.n == 3:
            img_array = cv2.cvtColor(img_array, cv2.COLOR_RGB2BGR)
        elif pix.n == 1:
            img_array = cv2.cvtColor(img_array, cv2.COLOR_GRAY2BGR)
        images.append(img_array)
    return images

def preprocess_for_ocr(image: np.ndarray) -> np.ndarray:
    """Preprocess an image array for better Tesseract accuracy."""
    gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY) if image.ndim == 3 else image
    # Adaptive threshold handles uneven lighting/shadows better than a fixed threshold
    thresh = cv2.adaptiveThreshold(
        gray, 255, cv2.ADAPTIVE_THRESH_GAUSSIAN_C, cv2.THRESH_BINARY, 31, 11
    )
    # Denoise
    denoised = cv2.fastNlMeansDenoising(thresh, h=10)
    return denoised

def ocr_image_array(img_array: np.ndarray) -> str:
    """Run Tesseract OCR on a preprocessed numpy array image."""
    # Ensure it's passed as a PIL image for pytesseract
    pil_image = Image.fromarray(img_array)
    return pytesseract.image_to_string(pil_image, lang="eng")

def match_known_subject(raw: str) -> str | None:
    raw = raw.strip()
    if len(raw) < 3:
        return None
    matches = difflib.get_close_matches(raw, KNOWN_SUBJECTS, n=1, cutoff=0.6)
    if matches:
        return matches[0]
    stripped = re.sub(r"\s*\([^)]*\)\s*", " ", raw).strip()
    if stripped and stripped != raw and len(stripped) >= 3:
        matches = difflib.get_close_matches(stripped, KNOWN_SUBJECTS, n=1, cutoff=0.6)
        if matches:
            return matches[0]
    return None

def parse_ocr_text(text: str) -> dict:
    """Parse OCR text block into structured marks dictionary."""
    percentage = None
    detected_name = None
    detected_class = None
    marks = []
    seen = set()
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        print(f"LINE: {line!r}")

        # ── English-specific debug: print raw line before any matching ──
        if "english" in line.lower() or "eng" in line.lower():
            print(f"ENGLISH-LIKE LINE: {line!r}")

        # Check name
        if detected_name is None:
            name_m = _NAME_LINE.search(line)
            if name_m:
                detected_name = name_m.group(1).strip()
        
        # Check class
        if detected_class is None:
            class_m = _CLASS_LINE.search(line)
            if class_m:
                c_str = class_m.group(1).upper()
                if c_str in ("IX", "9"): detected_class = 9
                elif c_str in ("X", "10"): detected_class = 10
                elif c_str in ("XI", "11"): detected_class = 11
                elif c_str in ("XII", "12"): detected_class = 12

        if percentage is None:
            pct = PERCENT_LINE.search(line)
            if pct:
                percentage = float(pct.group("value"))
                print(f"  -> matched percentage: {percentage}")
                continue
        # --- Try the tabular row pattern first (e.g. "English (Sample) 100 78 B+") ---
        row = _MARKS_ROW.match(line)
        m = None
        if row:
            subj_raw = row.group("subject")
            n1 = row.group("n1")
            n2 = row.group("n2")
            subject = match_known_subject(subj_raw)
            if subject and subject not in seen and n1:
                if n2:
                    v1, v2 = float(n1), float(n2)
                    # Determine column order: if first number >= second, it's "total obtained"
                    if v1 >= v2:
                        total, obtained = v1, v2
                    else:
                        obtained, total = v1, v2
                else:
                    # Only one number — assume it's obtained out of 100
                    obtained, total = float(n1), 100.0
                marks.append({"subject": subject, "marks_obtained": obtained, "total_marks": total})
                seen.add(subject)
                print(f"  -> ROW matched | subject={subject!r} obtained={obtained} total={total}")
                continue
            elif subject and "english" in subject.lower():
                # Diagnostic: English subject fuzzy-matched but numbers missing
                print(f"  -> ENGLISH DIAG: subject={subject!r} n1={n1!r} n2={n2!r} raw_groups={row.groups()!r}")

        # --- Fallback: colon-separated pattern (e.g. "English: 78/100") ---
        m = MARK_LINE.match(line)
        if m:
            subject = match_known_subject(m.group("subject"))
            if subject and subject not in seen:
                obtained = float(m.group("obtained"))
                total = float(m.group("total")) if m.group("total") else 100.0
                marks.append({"subject": subject, "marks_obtained": obtained, "total_marks": total})
                seen.add(subject)
                print(f"  -> LEGACY matched | subject={subject!r} obtained={obtained} total={total}")
                continue

        print(f"  -> no match")

    # ── Fallback pass: join consecutive short lines and re-match ──
    # Tesseract sometimes splits a single row across two lines, e.g.:
    #   "English"  (line N)
    #   "78 100"   (line N+1)
    # This pass joins consecutive short lines and tries the regex again.
    lines = [l.strip() for l in text.splitlines() if l.strip()]
    for i in range(len(lines) - 1):
        if len(lines[i]) < 30 and len(lines[i + 1]) < 30:
            joined = lines[i] + " " + lines[i + 1]
            row = _MARKS_ROW.match(joined)
            if row:
                subj_raw = row.group("subject")
                n1 = row.group("n1")
                n2 = row.group("n2")
                subject = match_known_subject(subj_raw)
                if subject and subject not in seen and n1:
                    if n2:
                        v1, v2 = float(n1), float(n2)
                        if v1 >= v2:
                            total, obtained = v1, v2
                        else:
                            obtained, total = v1, v2
                    else:
                        obtained, total = float(n1), 100.0
                    marks.append({"subject": subject, "marks_obtained": obtained, "total_marks": total})
                    seen.add(subject)
                    print(f"  -> JOINED matched | subject={subject!r} obtained={obtained} total={total} from lines {i},{i+1}")
                    continue
            # Also try the colon-separated fallback on the joined line
            m = MARK_LINE.match(joined)
            if m:
                subject = match_known_subject(m.group("subject"))
                if subject and subject not in seen:
                    obtained = float(m.group("obtained"))
                    total = float(m.group("total")) if m.group("total") else 100.0
                    marks.append({"subject": subject, "marks_obtained": obtained, "total_marks": total})
                    seen.add(subject)
                    print(f"  -> JOINED LEGACY matched | subject={subject!r} obtained={obtained} total={total} from lines {i},{i+1}")

    print(f"DETECTED NAME: {detected_name!r}")
    print(f"DETECTED CLASS: {detected_class!r}")
    
    return {
        "previous_class_percentage": percentage,
        "detected_name": detected_name,
        "detected_class": detected_class,
        "marks": marks
    }

def _guess_image_mime(file_bytes: bytes, filename: str, content_type: str) -> str:
    ct = (content_type or "").lower()
    fn = (filename or "").lower()
    if "png" in ct or fn.endswith(".png") or file_bytes[:8].startswith(b"\x89PNG"):
        return "image/png"
    if "webp" in ct or fn.endswith(".webp"):
        return "image/webp"
    return "image/jpeg"


def _prepare_vision_parts(file_bytes: bytes, filename: str, content_type: str) -> list[types.Part]:
    """Converts uploaded PDF or image bytes into Gemini Vision Part(s)."""
    is_pdf = (content_type == "application/pdf") or (filename or "").lower().endswith(".pdf")
    parts: list[types.Part] = []
    if is_pdf:
        doc = fitz.open(stream=file_bytes, filetype="pdf")
        if len(doc) == 0:
            raise HTTPException(
                status_code=400,
                detail="The uploaded PDF is empty. Please upload a valid marksheet PDF or image.",
            )
        # Render up to first 2 pages at crisp 200 DPI PNG
        for page_idx in range(min(len(doc), 2)):
            pix = doc[page_idx].get_pixmap(dpi=200)
            png_bytes = pix.tobytes("png")
            parts.append(types.Part.from_bytes(data=png_bytes, mime_type="image/png"))
        return parts

    # Validate & normalize image bytes (handles JPEG, PNG, WEBP, BMP, etc.)
    try:
        pil_img = Image.open(io.BytesIO(file_bytes))
        pil_img.verify()
        # Re-open for optional format normalization if not standard PNG/JPEG/WEBP
        pil_img = Image.open(io.BytesIO(file_bytes))
        mime = _guess_image_mime(file_bytes, filename, content_type)
        if pil_img.format not in ("JPEG", "PNG", "WEBP"):
            buf = io.BytesIO()
            pil_img.convert("RGB").save(buf, format="JPEG", quality=92)
            file_bytes = buf.getvalue()
            mime = "image/jpeg"
        parts.append(types.Part.from_bytes(data=file_bytes, mime_type=mime))
        return parts
    except Exception:
        raise HTTPException(
            status_code=400,
            detail="Invalid image file. Please upload a clear JPG, PNG, or PDF of your marksheet.",
        )


def _normalize_subject_name(raw_name: str) -> str:
    clean = re.sub(r"\s+", " ", (raw_name or "").strip())
    clean = re.sub(r"^\d+[\.)\-\s]+", "", clean).strip()
    if not clean:
        return ""
    matched = match_known_subject(clean)
    return matched if matched else clean


def _extract_marksheet_with_gemini_vision(
    file_bytes: bytes, filename: str, content_type: str
) -> dict:
    """
    Primary marksheet extractor powered by Gemini 2.5 Flash Vision.
    Accurately validates document authenticity, extracts student name, class,
    overall percentage, and ALL subject-wise marks (including State Board subjects).
    """
    image_parts = _prepare_vision_parts(file_bytes, filename, content_type)
    client = get_gemini_client()

    prompt = """You are a strict academic marksheet verification and OCR engine for Indian school board marksheets (CBSE, ICSE, State Boards, Class 9/10/11/12).

Carefully inspect the attached document/image and return ONLY a valid JSON object matching this exact schema:
{
  "is_valid_marksheet": true or false,
  "rejection_reason": "Short English explanation if is_valid_marksheet is false, otherwise empty string",
  "detected_name": "Full student name as printed on the marksheet (Candidate Name / Student Name, NOT father's or mother's name), or null if unreadable",
  "detected_class": integer class number (e.g. 9, 10, 11, 12, or lower if printed) or null if not clearly shown,
  "previous_class_percentage": float overall percentage (0-100) if explicitly printed, else null,
  "marks": [
    {
      "subject": "Subject name in clean English (e.g. Mathematics, Science, English, Sanskrit, Physics)",
      "marks_obtained": number,
      "total_marks": number
    }
  ]
}

STRICT RULES:
1. If the image is NOT a real school/board academic marksheet, report card, or grade sheet (for example: a selfie, random photo, meme, ID card, Aadhaar card, admit card without marks, syllabus, timetable, blank page, or random screenshot), you MUST set "is_valid_marksheet": false and explain briefly in English in "rejection_reason".
2. Extract EVERY academic subject row with numeric marks (use the FINAL/TOTAL marks obtained per subject if Theory + Practical are listed separately, e.g., Theory 65 + Practical 28 = Total 93 out of 100 -> marks_obtained: 93, total_marks: 100).
3. Do NOT include summary rows like "Total", "Grand Total", "Aggregate", "Percentage", "CGPA", or "Result" inside the "marks" array.
4. Keep custom/regional State Board subjects too (e.g. Sanskrit, Marathi, Gujarati, Tamil, Punjabi, Physical Education, Drawing, Computer Science, Accountancy, Economics, etc.).
5. If total_marks is not explicitly printed for a subject row, assume 100 if marks_obtained <= 100.
6. Return ONLY raw JSON with no markdown fences or commentary."""

    res = client.models.generate_content(
        model=settings.GEMINI_MODEL,
        contents=[*image_parts, types.Part.from_text(text=prompt)],
        config=types.GenerateContentConfig(
            temperature=0.0,
            max_output_tokens=1400,
            response_mime_type="application/json",
            thinking_config=types.ThinkingConfig(thinking_budget=0),
        ),
    )

    parsed = _extract_json_block(res.text or "")
    if not isinstance(parsed, dict):
        raise ValueError("Gemini Vision returned non-JSON response")

    is_valid_doc = parsed.get("is_valid_marksheet", False)
    if not is_valid_doc:
        reason = str(parsed.get("rejection_reason") or "").strip()
        detail = (
            "Invalid marksheet: This image does not appear to be a valid academic marksheet. "
            "Please upload a clear photo or PDF of your own marksheet showing your full name and subject-wise marks."
        )
        if reason and len(reason) < 160:
            detail = (
                f"Invalid marksheet: {reason}. "
                "Please upload a clear photo or PDF of your own marksheet showing your full name and subject-wise marks."
            )
        raise HTTPException(status_code=400, detail=detail)

    raw_marks = parsed.get("marks") if isinstance(parsed.get("marks"), list) else []
    cleaned_marks = []
    seen_subjects = set()
    sum_obt = 0.0
    sum_tot = 0.0

    for row in raw_marks:
        if not isinstance(row, dict):
            continue
        subj = _normalize_subject_name(str(row.get("subject") or ""))
        if not subj:
            continue
        subj_lower = subj.lower()
        if subj_lower in ("total", "grand total", "aggregate", "percentage", "result", "cgpa", "grade"):
            continue
        if subj_lower in seen_subjects:
            continue
        try:
            obt = float(row.get("marks_obtained"))
            tot = float(row.get("total_marks") or 100.0)
        except (TypeError, ValueError):
            continue
        if tot <= 0 or obt < 0 or obt > tot:
            continue
        seen_subjects.add(subj_lower)
        cleaned_marks.append({
            "subject": subj,
            "marks_obtained": round(obt, 2),
            "total_marks": round(tot, 2),
        })
        sum_obt += obt
        sum_tot += tot

    detected_name = parsed.get("detected_name")
    if isinstance(detected_name, str):
        detected_name = re.sub(r"\s+", " ", detected_name).strip() or None
    else:
        detected_name = None

    detected_class = parsed.get("detected_class")
    try:
        detected_class = int(detected_class) if detected_class is not None else None
    except (TypeError, ValueError):
        detected_class = None

    pct = parsed.get("previous_class_percentage")
    try:
        pct = round(float(pct), 2) if pct is not None else None
    except (TypeError, ValueError):
        pct = None
    if pct is None and sum_tot > 0:
        pct = round((sum_obt / sum_tot) * 100.0, 2)

    return {
        "is_valid_marksheet": True,
        "previous_class_percentage": pct,
        "detected_name": detected_name,
        "detected_class": detected_class,
        "marks": cleaned_marks,
        "extractor": "gemini_vision",
    }


def _extract_with_tesseract(file_bytes: bytes, filename: str, content_type: str) -> dict:
    """Fallback Tesseract OCR pipeline used only if Gemini Vision is unavailable."""
    if content_type == "application/pdf" or filename.lower().endswith(".pdf"):
        images = pdf_to_images(file_bytes)
        if not images:
            raise HTTPException(status_code=400, detail="The uploaded PDF is empty.")
    else:
        np_arr = np.frombuffer(file_bytes, np.uint8)
        img_array = cv2.imdecode(np_arr, cv2.IMREAD_COLOR)
        if img_array is None:
            raise HTTPException(status_code=400, detail="Invalid image file. Please upload a clear JPG, PNG, or PDF.")
        images = [img_array]

    full_text = ""
    for img in images:
        preprocessed = preprocess_for_ocr(img)
        text = ocr_image_array(preprocessed)
        full_text += text + "\n"

    result = parse_ocr_text(full_text)
    result["extractor"] = "tesseract"
    return result


def extract_marksheet_data(file_bytes: bytes, filename: str, content_type: str) -> dict:
    """Main pipeline for marksheet extraction: Gemini Vision primary with Tesseract fallback."""
    try:
        result = _extract_marksheet_with_gemini_vision(file_bytes, filename, content_type)
        if result["marks"]:
            return result
        raise HTTPException(
            status_code=400,
            detail="Could not extract subject-wise marks from this file. Please upload a clearer photo or PDF of your marksheet.",
        )
    except HTTPException:
        raise
    except Exception as vision_err:
        print(f"[OCR] Gemini Vision unavailable ({vision_err}); falling back to Tesseract OCR.")
        try:
            result = _extract_with_tesseract(file_bytes, filename, content_type)
            if not result["marks"] and result["previous_class_percentage"] is None:
                raise HTTPException(
                    status_code=400,
                    detail="Could not extract subject-wise marks from this image. Please upload a clear photo or PDF of your valid marksheet.",
                )
            return result
        except pytesseract.TesseractNotFoundError:
            raise HTTPException(
                status_code=500,
                detail="Marksheet scanner service is temporarily unavailable. Please try again or enter your marks manually.",
            )
        except HTTPException:
            raise
        except Exception as e:
            raise HTTPException(
                status_code=500,
                detail=f"Failed to scan marksheet: {str(e)}",
            )
