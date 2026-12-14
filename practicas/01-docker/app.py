import os
from flask import Flask, jsonify

app = Flask(__name__)


@app.route("/healthz")
def healthz():
    return jsonify({"status": "ok", "env": os.getenv("APP_ENV", "local")}), 200


@app.route("/api/unidades")
def unidades():
    return jsonify([
        {"id": 101, "nombre": "Unidad Norte", "estado": "activa"},
        {"id": 102, "nombre": "Unidad Centro", "estado": "en_ruta"},
    ]), 200


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000)
