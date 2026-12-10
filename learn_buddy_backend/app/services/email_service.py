import asyncio
import logging
import smtplib
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
from email.utils import formataddr
from typing import Optional, Tuple

from app.core.config import settings

logger = logging.getLogger("uvicorn.error")


def _send_otp_email_sync(email_to: str, otp_code: str) -> Tuple[bool, Optional[str]]:
    """Sends a 6-digit verification OTP email over SMTP (STARTTLS on 587 or SSL on 465)."""
    if not settings.MAIL_USERNAME or not settings.MAIL_PASSWORD or not settings.MAIL_SERVER:
        return False, "SMTP email service is not configured on the server."

    from_addr = settings.MAIL_FROM or settings.MAIL_USERNAME
    from_name = settings.MAIL_FROM_NAME or "Learn Buddy"

    subject = f"{otp_code} is your Learn Buddy verification code"
    plain_text = (
        f"Welcome to Learn Buddy!\n\n"
        f"Your 6-digit email verification OTP is: {otp_code}\n\n"
        f"This OTP is valid for 10 minutes. Do not share this code with anyone.\n"
        f"If you did not request this OTP, please ignore this email."
    )
    html_content = f"""<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <style>
    body {{ font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #FFF9F5; margin: 0; padding: 24px; }}
    .card {{ max-width: 480px; margin: 0 auto; background: #ffffff; border-radius: 16px; padding: 32px; border: 1px solid #ECE4D9; box-shadow: 0 4px 14px rgba(72,63,114,0.08); }}
    .logo {{ font-size: 24px; font-weight: 700; color: #483F72; margin-bottom: 12px; text-align: center; }}
    .otp-box {{ background-color: #EDE7F6; border: 2px dashed #7B62B1; border-radius: 12px; padding: 18px; text-align: center; margin: 22px 0; }}
    .otp-code {{ font-size: 34px; font-weight: 800; letter-spacing: 8px; color: #483F72; }}
    .text {{ font-size: 14.5px; color: #2D2342; line-height: 1.6; text-align: center; }}
    .footer {{ font-size: 12px; color: #7C728E; text-align: center; margin-top: 22px; }}
  </style>
</head>
<body>
  <div class="card">
    <div class="logo">Learn Buddy</div>
    <p class="text">Use the 6-digit One-Time Password (OTP) below to verify your email address and create your student account:</p>
    <div class="otp-box">
      <span class="otp-code">{otp_code}</span>
    </div>
    <p class="text">This OTP is valid for <strong>10 minutes</strong>. Do not share this code with anyone.</p>
    <div class="footer">If you did not request this OTP, you can safely ignore this email.</div>
  </div>
</body>
</html>"""

    msg = MIMEMultipart("alternative")
    msg["Subject"] = subject
    msg["From"] = formataddr((from_name, from_addr))
    msg["To"] = email_to
    msg.attach(MIMEText(plain_text, "plain", "utf-8"))
    msg.attach(MIMEText(html_content, "html", "utf-8"))

    for attempt in range(2):
        try:
            if settings.MAIL_PORT == 465:
                with smtplib.SMTP_SSL(settings.MAIL_SERVER, settings.MAIL_PORT, timeout=15) as server:
                    server.login(settings.MAIL_USERNAME, settings.MAIL_PASSWORD)
                    server.sendmail(from_addr, [email_to], msg.as_string())
            else:
                with smtplib.SMTP(settings.MAIL_SERVER, settings.MAIL_PORT, timeout=15) as server:
                    server.ehlo()
                    server.starttls()
                    server.ehlo()
                    server.login(settings.MAIL_USERNAME, settings.MAIL_PASSWORD)
                    server.sendmail(from_addr, [email_to], msg.as_string())
            logger.info(f"[SMTP] Verification OTP email sent to {email_to}")
            return True, None
        except smtplib.SMTPRecipientsRefused:
            logger.warning(f"[SMTP] Recipient refused: {email_to}")
            return False, "This email address could not be reached. Please enter a valid email address."
        except smtplib.SMTPAuthenticationError as exc:
            logger.error(f"[SMTP] Authentication failed: {exc}")
            return False, "Email server authentication failed. Please check SMTP credentials."
        except smtplib.SMTPServerDisconnected as exc:
            logger.warning(f"[SMTP] Disconnected on attempt {attempt + 1}: {exc}")
            if attempt == 0:
                continue
            return False, "Could not connect to the email server right now. Please try again."
        except Exception as exc:
            logger.error(f"[SMTP] Failed to send OTP email to {email_to}: {exc}")
            return False, "Could not send OTP email right now. Please try again."
    return False, "Could not send OTP email right now. Please try again."


async def send_otp_email(email_to: str, otp_code: str) -> Tuple[bool, Optional[str]]:
    """Async wrapper around SMTP OTP email delivery."""
    return await asyncio.to_thread(_send_otp_email_sync, email_to, otp_code)
