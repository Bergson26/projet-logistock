import json
import logging
import os
import smtplib
from email.mime.text import MIMEText

import requests
from flask import Flask, jsonify, request

app = Flask(__name__)
logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")

# Variables d'environnement - aucune valeur en dur dans le code
GROQ_API_KEY = os.environ.get("GROQ_API_KEY", "")
GROQ_URL = "https://api.groq.com/openai/v1/chat/completions"
GROQ_MODEL = "llama-3.1-8b-instant"

SMTP_HOST = os.environ.get("SMTP_HOST", "smtp.gmail.com")
SMTP_PORT = int(os.environ.get("SMTP_PORT", "587"))
SMTP_USER = os.environ.get("SMTP_USER", "")
SMTP_PASS = os.environ.get("SMTP_PASSWORD", "")
ALERT_EMAIL = os.environ.get("ALERT_EMAIL", "")

SLACK_WEBHOOK = os.environ.get("SLACK_WEBHOOK_URL", "")

# Seules valeurs acceptees en sortie de Groq - evite les hallucinations
VALID_LEVELS = {"HIGH", "MEDIUM", "LOW"}


def classify(alert_name, summary, severity):
    prompt = (
        f"Alerte monitoring recue:\n"
        f"- Nom: {alert_name}\n"
        f"- Severite Prometheus: {severity}\n"
        f"- Description: {summary}\n\n"
        f"Reponds uniquement avec un objet JSON valide, sans texte autour:\n"
        f'{{ "level": "HIGH" | "MEDIUM" | "LOW", "reason": "explication courte" }}\n'
        f"HIGH = impact production immediat. MEDIUM = degradation. LOW = informatif."
    )
    headers = {
        "Authorization": f"Bearer {GROQ_API_KEY}",
        "Content-Type": "application/json",
    }
    body = {
        "model": GROQ_MODEL,
        "messages": [{"role": "user", "content": prompt}],
        "temperature": 0,
        "max_tokens": 100,
    }
    try:
        resp = requests.post(GROQ_URL, headers=headers, json=body, timeout=10)
        resp.raise_for_status()
        content = resp.json()["choices"][0]["message"]["content"].strip()
        # Extraire le JSON meme si le modele ajoute du texte autour
        start = content.find("{")
        end = content.rfind("}") + 1
        parsed = json.loads(content[start:end])
        level = parsed.get("level", "").upper()
        reason = parsed.get("reason", "")
        if level not in VALID_LEVELS:
            raise ValueError(f"Niveau invalide recu : {level}")
        return level, reason
    except Exception as exc:
        # Si Groq est indisponible, on reste conservateur : HIGH par defaut
        logging.error("Groq classify error: %s", exc)
        return "HIGH", "Classification Groq indisponible - HIGH par defaut"


def send_email(subject, body):
    if not SMTP_USER or not ALERT_EMAIL:
        logging.warning("SMTP non configure - email non envoye")
        return
    try:
        msg = MIMEText(body, "plain", "utf-8")
        msg["Subject"] = subject
        msg["From"] = SMTP_USER
        msg["To"] = ALERT_EMAIL
        with smtplib.SMTP(SMTP_HOST, SMTP_PORT) as server:
            server.starttls()
            server.login(SMTP_USER, SMTP_PASS)
            server.sendmail(SMTP_USER, [ALERT_EMAIL], msg.as_string())
        logging.info("Email envoye a %s", ALERT_EMAIL)
    except Exception as exc:
        logging.error("Email error: %s", exc)


def send_slack(message):
    if not SLACK_WEBHOOK:
        logging.warning("SLACK_WEBHOOK_URL non configure - Slack non envoye")
        return
    try:
        requests.post(SLACK_WEBHOOK, json={"text": message}, timeout=5)
        logging.info("Slack envoye")
    except Exception as exc:
        logging.error("Slack error: %s", exc)


@app.route("/webhook", methods=["POST"])
def webhook():
    data = request.get_json(force=True, silent=True) or {}

    # Extraction du payload Grafana
    alerts = data.get("alerts", [{}])
    alert = alerts[0] if alerts else {}
    labels = alert.get("labels", {})
    annotations = alert.get("annotations", {})

    alert_name = labels.get("alertname", data.get("title", "Alerte inconnue"))
    severity = labels.get("severity", "unknown")
    summary = annotations.get("summary", annotations.get("description", "Aucune description"))
    status = data.get("status", alert.get("status", "firing"))

    logging.info("Alerte recue : %s | severity=%s | status=%s", alert_name, severity, status)

    if status == "resolved":
        logging.info("Alerte resolue - aucune action")
        return jsonify({"status": "resolved", "action": "none"}), 200

    level, reason = classify(alert_name, summary, severity)
    logging.info("Classification : %s | %s", level, reason)

    message = (
        f"[{level}] {alert_name}\n"
        f"Severite Prometheus : {severity}\n"
        f"Description : {summary}\n"
        f"Analyse IA : {reason}"
    )

    # Routage selon criticite : HIGH -> email + Slack, MEDIUM -> Slack, LOW -> log
    if level == "HIGH":
        send_slack(f":red_circle: ALERTE HIGH\n{message}")
        send_email(f"[LOGISTOCK HIGH] {alert_name}", message)
        logging.info("Action : Slack + Email")
    elif level == "MEDIUM":
        send_slack(f":large_yellow_circle: ALERTE MEDIUM\n{message}")
        logging.info("Action : Slack uniquement")
    else:
        logging.info("Action : log uniquement (LOW)")

    return jsonify({"status": "ok", "level": level, "reason": reason}), 200


@app.route("/health", methods=["GET"])
def health():
    return jsonify({"status": "ok"}), 200


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5001)
