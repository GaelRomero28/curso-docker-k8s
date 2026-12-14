#!/usr/bin/env bash
set -euo pipefail

echo "=== Verificacion transparente del entorno (Docker & Kubernetes) ==="
echo "[1/6] Directorio actual: $(pwd)"
echo "[2/6] Proceso PID 1 (debe ser systemd): $(ps -p 1 -o comm= || echo desconocido)"

for cmd in git python3 docker kubectl minikube trivy kompose; do
  if command -v "$cmd" >/dev/null 2>&1; then
    echo "[OK] $cmd -> $(command -v "$cmd")"
  else
    echo "[FALTA] $cmd no esta instalado en PATH"
  fi
done

echo "--- Docker Engine ---"
docker version --format 'Client: {{.Client.Version}} | Server: {{.Server.Version}}' || echo "[AVISO] dockerd no responde (revisa systemctl start docker o grupo docker)"
docker info 2>/dev/null | grep -iE "Storage Driver|Operating System" || true
