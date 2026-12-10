from pydantic import BaseModel, EmailStr, Field
from typing import List, Optional, Dict, Any
from datetime import datetime


class UserRegister(BaseModel):
    name: str
    email: EmailStr
    password: str = Field(..., min_length=6)
    student_class: int = 10
    school: Optional[str] = None
    board: Optional[str] = None
    stream: Optional[str] = None
    subjects: Optional[List[str]] = []
    previous_class_percentage: Optional[float] = Field(default=None, ge=0.0, le=100.0)


class SendOTPRequest(BaseModel):
    email: EmailStr
    purpose: str = "register"


class RegisterWithOTPRequest(BaseModel):
    name: str
    email: EmailStr
    password: str = Field(..., min_length=6)
    otp: str
    student_class: int = 10
    school: Optional[str] = None
    board: Optional[str] = None
    stream: Optional[str] = None
    subjects: Optional[List[str]] = []
    previous_class_percentage: Optional[float] = Field(default=None, ge=0.0, le=100.0)


class UserLogin(BaseModel):
    email: EmailStr
    password: str


class GoogleAuthRequest(BaseModel):
    id_token: Optional[str] = None
    access_token: Optional[str] = None
    firebase_id_token: Optional[str] = None


class UserDetailsUpdate(BaseModel):
    name: Optional[str] = None
    student_class: Optional[int] = None
    school: Optional[str] = None
    board: Optional[str] = None
    stream: Optional[str] = None
    subjects: Optional[List[str]] = None
    previous_class_percentage: Optional[float] = Field(default=None, ge=0.0, le=100.0)
    avatar_index: Optional[int] = None
    profile_photo: Optional[str] = None
    daily_goal_minutes: Optional[int] = None
    exam_target_date: Optional[str] = None


class SubjectMark(BaseModel):
    subject: str
    marks_obtained: float
    total_marks: float = 100.0


class MarksheetSaveRequest(BaseModel):
    marks: List[SubjectMark]
    percentage: Optional[float] = None
    detected_class: Optional[int] = None
    detected_name: Optional[str] = None
    term_label: Optional[str] = None  # e.g., "Term 1", "Half-Yearly", "Pre-Board 1"


class UserOut(BaseModel):
    id: str
    name: str
    email: Optional[str] = None
    phone: Optional[str] = None
    student_class: int
    school: Optional[str] = None
    board: Optional[str] = None
    stream: Optional[str] = None
    subjects: List[str] = []
    previous_class_percentage: Optional[float] = None
    avatar_index: int = 0
    profile_photo: Optional[str] = None
    daily_goal_minutes: int = 30
    streak_days: int = 0
    xp_points: int = 0
    exam_target_date: Optional[str] = None

    # Categorization & AI data
    performance_category: Optional[str] = None
    weak_subjects: List[str] = []
    strong_subjects: List[str] = []
    marksheet_data: Optional[Dict[str, Any]] = {}
    marksheet_history: Optional[List[Dict[str, Any]]] = []
    study_plan: Optional[Dict[str, Any]] = {}
    career_recommendations: Optional[List[Dict[str, Any]]] = []

    # Settings
    dark_mode: bool = False
    language: str = "en"
    buddy_tone: str = "friendly"
    daily_reminder_on: bool = True
    reminder_time: str = "19:00"
    streak_alert_on: bool = True

    class Config:
        from_attributes = True


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut
    is_new_user: bool = False


class UserProfileUpdate(BaseModel):
    name: Optional[str] = None
    avatar_index: Optional[int] = None
    profile_photo: Optional[str] = None
    student_class: Optional[int] = None
    school: Optional[str] = None
    board: Optional[str] = None
    stream: Optional[str] = None
    subjects: Optional[List[str]] = None
    previous_class_percentage: Optional[float] = Field(default=None, ge=0.0, le=100.0)
    weak_subjects: Optional[List[str]] = None
    daily_goal_minutes: Optional[int] = None
    exam_target_date: Optional[str] = None


class UserSettingsUpdate(BaseModel):
    dark_mode: Optional[bool] = None
    language: Optional[str] = None
    buddy_tone: Optional[str] = None
    daily_goal_minutes: Optional[int] = None
    daily_reminder_on: Optional[bool] = None
    reminder_time: Optional[str] = None
    streak_alert_on: Optional[bool] = None
    exam_target_date: Optional[str] = None
