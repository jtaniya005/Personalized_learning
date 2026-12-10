import asyncio
import logging
import smtplib
from email.mime.text import MIMEText
from email.utils import formatdate
from typing import Optional, Tuple

from app.core.config import settings

logger = logging.getLogger("uvicorn.error")


def _send_otp_email_sync(email_to: str, otp_code: str) -> Tuple[bool, Optional[str]]:
    """
    Sends a clean plain-text 6-digit verification OTP email over SMTP.
    - Leaves Message-ID unset so Gmail's own SMTP server generates an authentic
      DKIM-signed <...@mail.gmail.com> Message-ID (forging @gmail.com Message-IDs triggers Spam).
    - Uses plain text and the account's real From address to avoid freemail brand-impersonation filters.
    """
    if not settings.MAIL_USERNAME or not settings.MAIL_PASSWORD or not settings.MAIL_SERVER:
        return False, "SMTP email service is not configured on the server."

    from_addr = (settings.MAIL_FROM or settings.MAIL_USERNAME).strip()
    is_gmail_sender = from_addr.lower().endswith("@gmail.com")

    subject = "Learn Buddy - Email Verification"
    plain_text = (
        f"Hello,\n\n"
        f"Your 6-digit verification OTP for Learn Buddy is: {otp_code}\n\n"
        f"Please enter this code in the app within 10 minutes to complete your registration.\n"
        f"If you did not request this, you can safely ignore this message.\n\n"
        f"Thanks,\n"
        f"Taniya Joshi (Learn Buddy)"
    )

    msg = MIMEText(plain_text, "plain", "utf-8")
    msg["Subject"] = subject
    # Avoid brand-name spoofing on personal @gmail.com accounts (major Gmail spam trigger)
    msg["From"] = from_addr if is_gmail_sender else f"{settings.MAIL_FROM_NAME or 'Learn Buddy'} <{from_addr}>"
    msg["To"] = email_to
    msg["Date"] = formatdate(localtime=True)

    # Try configured port first, then automatically fall back between 587 (STARTTLS) and 465 (SSL)
    ports_to_try = [int(settings.MAIL_PORT or 587)]
    if 465 not in ports_to_try:
        ports_to_try.append(465)
    elif 587 not in ports_to_try:
        ports_to_try.append(587)

    last_error_msg = "Could not send OTP email right now. Please try again."
    for port in ports_to_try:
        for attempt in range(2):
            try:
                if port == 465:
                    with smtplib.SMTP_SSL(settings.MAIL_SERVER, port, timeout=15) as server:
                        server.login(settings.MAIL_USERNAME, settings.MAIL_PASSWORD)
                        server.sendmail(from_addr, [email_to], msg.as_string())
                else:
                    with smtplib.SMTP(settings.MAIL_SERVER, port, timeout=15) as server:
                        server.ehlo()
                        server.starttls()
                        server.ehlo()
                        server.login(settings.MAIL_USERNAME, settings.MAIL_PASSWORD)
                        server.sendmail(from_addr, [email_to], msg.as_string())
                logger.info(f"[SMTP] Verification OTP email sent to {email_to} via port {port}")
                return True, None
            except smtplib.SMTPRecipientsRefused:
                logger.warning(f"[SMTP] Recipient refused: {email_to}")
                return False, "This email address could not be reached. Please enter a valid email address."
            except smtplib.SMTPAuthenticationError as exc:
                logger.error(f"[SMTP] Authentication failed: {exc}")
                return False, "Email server authentication failed. Please check SMTP credentials."
            except smtplib.SMTPServerDisconnected as exc:
                logger.warning(f"[SMTP] Disconnected on port {port} attempt {attempt + 1}: {exc}")
                last_error_msg = "Could not connect to the email server right now. Please try again."
                if attempt == 0:
                    continue
            except Exception as exc:
                logger.error(f"[SMTP] Failed on port {port} for {email_to}: {exc}")
                last_error_msg = "Could not send OTP email right now. Please try again."
                break
    return False, last_error_msg


async def send_otp_email(email_to: str, otp_code: str) -> Tuple[bool, Optional[str]]:
    """Async wrapper around SMTP OTP email delivery."""
    return await asyncio.to_thread(_send_otp_email_sync, email_to, otp_code)
