import os
import smtplib
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart

EMAIL_HOST = os.getenv("EMAIL_HOST")
EMAIL_PORT = int(os.getenv("EMAIL_PORT", "587"))
EMAIL_USER = os.getenv("EMAIL_USER")
EMAIL_PASSWORD = os.getenv("EMAIL_PASSWORD")
EMAIL_FROM_NAME = os.getenv("EMAIL_FROM_NAME", "Fluentz")

print("SMTP HOST:", EMAIL_HOST)
print("SMTP PORT:", EMAIL_PORT)
print("SMTP USER:", EMAIL_USER)
print("SMTP PASS set?:", bool(EMAIL_PASSWORD))


def send_otp_email(to_email: str, otp: str):
    msg = MIMEMultipart("alternative")
    msg["From"] = f"{EMAIL_FROM_NAME} <{EMAIL_USER}>"
    msg["To"] = to_email
    msg["Subject"] = "Your Fluentz Verification Code"

    html = f"""
    <html>
      <body style="font-family: Arial, sans-serif;">
        <h2>Welcome to Fluentz 👋</h2>
        <p>Your verification code is:</p>
        <h1 style="letter-spacing: 4px;">{otp}</h1>
        <p>This code expires in <b>10 minutes</b>.</p>
        <br>
        <small>If you didn’t request this, please ignore this email.</small>
      </body>
    </html>
    """

    msg.attach(MIMEText(html, "html"))

    with smtplib.SMTP(EMAIL_HOST, EMAIL_PORT) as server:
        server.starttls()
        server.login(EMAIL_USER, EMAIL_PASSWORD)
        server.send_message(msg)