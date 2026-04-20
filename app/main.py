from flask import Flask, jsonify
import os

app = Flask(__name__)

VERSION = os.getenv("APP_VERSION", "1.0.0")

@app.route("/")
def home():
    return jsonify({"status": "ok", "version": VERSION, "message": "CI/CD GCP Demo App"}), 200

@app.route("/health")
def health():
    return jsonify({"healthy": True}), 200

@app.route("/info")
def info():
    return jsonify({
        "app": "cicd-gcp-demo",
        "version": VERSION,
        "environment": os.getenv("ENV", "dev")
    }), 200

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080, debug=False)
