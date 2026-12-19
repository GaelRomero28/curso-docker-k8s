# Docker 04 — Kit Completo de Código y Plantillas (Comentadas Línea por Línea)

> **Para qué sirve este archivo:** Aquí tienes **todo el código autocontenido** para practicar y enseñar el Bloque 1 completo (`S1–S3` / Lecciones 0–8) sin depender de repositorios externos: la app Python (`app.py`), `.dockerignore`, los 3 `Dockerfile` (`antipatron`, `basico` y `seguro` multi-stage), y los 2 archivos de `Docker Compose` (`basico` y `endurecido`).

---

## Cómo preparar tu carpeta en 1 minuto

En tu terminal de Oracle Linux / Ubuntu:
```bash
mkdir -p ~/docker-practica && cd ~/docker-practica
```
Y guarda los archivos siguientes en esa misma carpeta.

---

## 1. La Aplicación de Ejemplo (`app.py`, `test_app.py` y `requirements.txt`)

Pequeña API HTTP en Python + Flask + Gunicorn que escucha en **`0.0.0.0:8000`** y te sirve de punta a punta en todo el curso (`S2 → S8 → S10 → S12`): expone `/healthz` (`liveness`), `/readyz` (`readiness`), `/api/unidades` y `/metrics` en formato Prometheus (sin librerías pesadas extra).

### `requirements.txt`
```text
flask==3.1.0
gunicorn==23.0.0
```

### `app.py`
```python
import os
import time
from flask import Flask, Response, jsonify

app = Flask(__name__)
START_TIME = time.time()
REQUEST_COUNT = 0

@app.route("/healthz")
def healthz():
    # Liveness probe / Docker HEALTHCHECK: proceso vivo
    return jsonify({"status": "ok", "env": os.getenv("APP_ENV", "local")}), 200

@app.route("/readyz")
def readyz():
    # Readiness probe (S8): controla si recibe trafico sin reiniciar el Pod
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
    # Formato texto de Prometheus para ServiceMonitor (S8) y Defensa (S12)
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
    # IMPORTANTE: 0.0.0.0 (no 127.0.0.1) para aceptar conexiones fuera del contenedor
    app.run(host="0.0.0.0", port=8000)
```

> **Pruebas unitarias (`test_app.py`):** Corre `python3 -m unittest discover -s practicas/01-docker -v` (o `pytest -q` en CI de S10) para validar `/healthz`, `/readyz` y `/metrics` automáticamente.

---

## 2. `.dockerignore` (Obligatorio antes de construir)

Evita que `docker build` empaquete historial Git, secretos locales o entornos virtuales dentro de la imagen.

```text
.git
.env
.venv/
__pycache__/
*.pyc
*.log
```

---

## 3. `Dockerfile.basico` (Lección 4 — 1 etapa limpia para aprender caché y puertos)

```dockerfile
# 1. Imagen base con versión fija (prohibido :latest)
FROM python:3.12-alpine

# 2. Carpeta de trabajo dentro del contenedor
WORKDIR /app

# 3. Primero dependencias (cambia poco -> aprovecha caché de capas)
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# 4. Luego tu código fuente (cambia seguido -> solo reconstruye de aquí abajo)
COPY app.py .

# 5. Documentación del puerto interno real
EXPOSE 8000

# 6. Usuario numérico sin privilegios (no-root)
USER 10001

# 7. Formato exec JSON (recibe SIGTERM y apaga al instante)
CMD ["python", "-m", "gunicorn", "-b", "0.0.0.0:8000", "app:app"]
```

---

## 4. `Dockerfile.antipatron` (Lección 5 — Qué NO hacer, para comparar tamaño y `trivy`)

```dockerfile
# ERROR 1: Usar :latest (rompe reproducibilidad) y base pesada completa
FROM python:latest
WORKDIR /app

# ERROR 2: Copiar todo antes de instalar (rompe la caché en cada cambio)
COPY . .
RUN pip install -r requirements.txt

# ERROR 3: Sin USER (corre como root uid=0) y sin HEALTHCHECK
# ERROR 4: Forma Shell en CMD (tarda 10s en apagar y mata con SIGKILL)
CMD python -m gunicorn -b 0.0.0.0:8000 app:app
```

---

## 5. `Dockerfile.seguro` (Lección 5 — Multi-stage con `wheels`, `USER 10001` y `HEALTHCHECK`)

Este corrige **los dos errores reales** que surgieron en la bitácora del curso (`--target builder` consistente y ejecutar `RUN pip install` desde `/tmp/wheels` antes de pasar a `USER 10001`).

```dockerfile
# ==================== ETAPA 1: BUILDER (con herramientas de compilación) ====================
FROM python:3.12-alpine AS builder
WORKDIR /build

# Instalar compiladores solo en esta etapa temporal
RUN apk add --no-cache gcc musl-dev

COPY requirements.txt .
# Compilar paquetes en archivos .whl locales dentro de /wheels
RUN pip wheel --no-cache-dir --wheel-dir /wheels -r requirements.txt

# ==================== ETAPA 2: FINAL (mínima, segura, sin compiladores) ====================
FROM python:3.12-alpine
WORKDIR /app

# Copiar únicamente las dependencias precompiladas desde builder
COPY --from=builder /wheels /tmp/wheels
COPY requirements.txt /tmp/requirements.txt

# Instalar sin red desde /tmp/wheels y borrar temporales en la MISMA capa
RUN pip install --no-cache-dir --no-index --find-links=/tmp/wheels -r /tmp/requirements.txt \
    && rm -rf /tmp/wheels /tmp/requirements.txt

# Copiar aplicación
COPY app.py .

# Crear usuario no-root numérico (10001) con carpeta propia
RUN addgroup -g 10001 -S appgroup && adduser -u 10001 -S appuser -G appgroup \
    && chown -R 10001:10001 /app

EXPOSE 8000

# Prueba de salud nativa usando Python (no depende de instalar curl ni wget)
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/healthz')" || exit 1

USER 10001
CMD ["python", "-m", "gunicorn", "-b", "0.0.0.0:8000", "app:app"]
```

---

## 6. `compose.basico.yaml` (Lección 8 — Sintaxis inicial clara)

```yaml
services:
  db:
    image: postgres:16-alpine
    environment:
      POSTGRES_USER: appuser
      POSTGRES_PASSWORD: ${DB_PASSWORD:-demo123}
      POSTGRES_DB: appdb
    volumes:
      - datos_db:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U appuser -d appdb"]
      interval: 5s
      timeout: 3s
      retries: 5

  api:
    build:
      context: .
      dockerfile: Dockerfile.seguro
    ports:
      - "18080:8000"
    depends_on:
      db:
        condition: service_healthy

volumes:
  datos_db:
```

---

## 7. `compose.endurecido.yaml` (Lección 8 — Redes aisladas, `read_only`, `tmpfs` y límites)

```yaml
services:
  db:
    image: postgres:16-alpine
    environment:
      POSTGRES_USER: appuser
      POSTGRES_PASSWORD: ${DB_PASSWORD:-demo123}
      POSTGRES_DB: appdb
    volumes:
      - datos_db:/var/lib/postgresql/data
    networks:
      - red-backend
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U appuser -d appdb"]
      interval: 5s
      timeout: 3s
      retries: 5
    deploy:
      resources:
        limits:
          memory: 256M
          cpus: "0.50"

  api:
    build:
      context: .
      dockerfile: Dockerfile.seguro
    user: "10001"
    read_only: true                # Sistema de archivos raíz inmutable
    tmpfs:
      - /tmp                       # Carpeta temporal en RAM para Gunicorn
    security_opt:
      - no-new-privileges:true
    environment:
      APP_ENV: "compose-endurecido"
    depends_on:
      db:
        condition: service_healthy
    ports:
      - "127.0.0.1:18080:8000"     # Solo escucha localmente en tu laptop
    networks:
      - red-frontend
      - red-backend
    deploy:
      resources:
        limits:
          memory: 128M
          cpus: "0.25"

networks:
  red-frontend:
    driver: bridge
  red-backend:
    driver: bridge

volumes:
  datos_db:
```
