import os
import time
from flask import Flask, Response, jsonify

app = Flask(__name__)

START_TIME = time.time()
REQUEST_COUNT = 0


@app.route("/healthz")
def healthz():
    """Liveness probe: confirma que el proceso Flask sigue vivo (sin depender de BD)."""
    return jsonify({"status": "ok", "env": os.getenv("APP_ENV", "local")}), 200


@app.route("/readyz")
def readyz():
    """Readiness probe: confirma si la app puede recibir trafico (simula estado listo)."""
    if os.getenv("APP_READY", "true").lower() != "true":
        return jsonify({"ready": False, "reason": "APP_READY=false"}), 503
    return jsonify({"ready": True, "env": os.getenv("APP_ENV", "local")}), 200


@app.route("/api/unidades")
def unidades():
    global REQUEST_COUNT
    REQUEST_COUNT += 1
    return jsonify([
        {"id": 101, "nombre": "Unidad Norte", "estado": "activa"},
        {"id": 102, "nombre": "Unidad Centro", "estado": "en_ruta"},
    ]), 200


@app.route("/metrics")
def metrics():
    """Metricas reales en formato Prometheus (S8 ServiceMonitor / S12 Defensa)."""
    uptime = round(time.time() - START_TIME, 2)
    body = (
        "# HELP demo_api_requests_total Total de peticiones a /api/unidades\n"
        "# TYPE demo_api_requests_total counter\n"
        f"demo_api_requests_total {REQUEST_COUNT}\n"
        "# HELP demo_api_uptime_seconds Segundos desde el arranque del contenedor\n"
        "# TYPE demo_api_uptime_seconds gauge\n"
        f"demo_api_uptime_seconds {uptime}\n"
    )
    return Response(body, status=200, mimetype="text/plain; version=0.0.4")


if __name__ == "__main__":
    # IMPORTANTE: escuchar en 0.0.0.0 (no 127.0.0.1) para recibir trafico fuera del contenedor
    app.run(host="0.0.0.0", port=8000)
