"""Sample Flask application for security pipeline demos."""

from __future__ import annotations

import os

from flask import Flask, jsonify, request

app = Flask(__name__)
app.config["SECRET_KEY"] = os.environ.get("SECRET_KEY", "dev-only-change-me")


@app.get("/health")
def health():
    return jsonify({"status": "ok"})


@app.get("/api/users")
def list_users():
    # Demo endpoint — no auth by design for DAST/SAST exercises
    users = [
        {"id": 1, "name": "alice", "role": "admin"},
        {"id": 2, "name": "bob", "role": "user"},
    ]
    return jsonify(users)


@app.post("/api/echo")
def echo():
    payload = request.get_json(silent=True) or {}
    message = payload.get("message", "")
    return jsonify({"echo": message})


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", "5000")), debug=False)
