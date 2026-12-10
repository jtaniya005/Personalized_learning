import asyncio
import logging
import smtplib
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
from email.utils import formataddr, formatdate, make_msgid
from typing import Optional, Tuple

from app.core.config import settings

logger = logging.getLogger("uvicorn.error")


def _send_otp_email_sync(email_to: str, otp_code: str) -> Tuple[bool, Optional[str]]:
    """Sends a 6-digit verification OTP email over SMTP with RFC-5322 inbox-friendly headers."""
    if not settings.MAIL_USERNAME or not settings.MAIL_PASSWORD or not settings.MAIL_SERVER:
        return False, "SMTP email service is not configured on the server."

    from_addr = settings.MAIL_FROM or settings.MAIL_USERNAME
    from_name = settings.MAIL_FROM_NAME or "Learn Buddy"
    from_domain = from_addr.split("@")[-1] if "@" in from_addr else "gmail.com"

    subject = f"Your Learn Buddy login code: {otp_code}"
    plain_text = (
        f"Hi,\n\n"
        f"Thank you for signing up on Learn Buddy.\n"
        f"Your 6-digit email verification code is: {otp_code}\n\n"
        f"This code stays valid for 10 minutes.\n"
        f"If you did not request this, you can safely ignore this message.\n\n"
        f"Regards,\n"
        f"Learn Buddy Team"
    )
    html_content = f"""<!DOCTYPE html>
<html lang="en">
<body style="font-family: Arial, Helvetica, sans-serif; color: #222222; line-height: 1.6; margin: 0; padding: 20px; background-color: #ffffff;">
  <div style="max-width: 520px; margin: 0 auto;">
    <p style="margin: 0 0 12px 0;">Hi,</p>
    <p style="margin: 0 0 16px 0;">Thank you for signing up on <strong>Learn Buddy</strong>. Please enter the 6-digit code below to confirm your email address:</p>
    <p style="font-size: 28px; font-weight: 700; letter-spacing: 6px; color: #3D2E7C; margin: 16px 0;">{otp_code}</p>
    <p style="margin: 0 0 12px 0; font-size: 14px; color: #444444;">This code is valid for 10 minutes. If you did not request this sign-up, you can safely ignore this email.</p>
    <p style="margin: 20px 0 0 0; font-size: 14px; color: #555555;">Regards,<br>Learn Buddy Team</p>
  </div>
</body>
</html>"""

    msg = MIMEMultipart("alternative")
    msg["Subject"] = subject
    msg["From"] = formataddr((from_name, from_addr))
    msg["To"] = email_to
    msg["Reply-To"] = from_addr
    msg["Date"] = formatdate(localtime=True)
    msg["Message-ID"] = make_msgid(domain=from_domain)
    msg.attach(MIMEText(plain_text, "plain", "utf-8"))
    msg.attach(MIMEText(html_content, "html", "utf-8"))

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
