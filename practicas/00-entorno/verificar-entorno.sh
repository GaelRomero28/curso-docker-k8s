#!/usr/bin/env bash
set -euo pipefail

echo "=== Verificacion transparente del entorno (Docker & Kubernetes S1-S12) ==="
echo "[1/4] Directorio actual: $(pwd)"
PID1=$(ps -p 1 -o comm= 2>/dev/null || echo desconocido)
echo "[2/4] Proceso PID 1 (ideal: systemd): $PID1"

check_group() {
  local title="$1"; shift
  echo ""
  echo "--- $title ---"
  for cmd in "$@"; do
    if command -v "$cmd" >/dev/null 2>&1; then
      echo "  [OK]    $cmd -> $(command -v "$cmd")"
    else
      echo "  [FALTA] $cmd (ver M0-INSTALACION-ENTORNO-DESDE-CERO.md)"
    fi
  done
}

check_group "Bloque 1 — Base Docker (S1-S3)" git python3 curl docker
check_group "Bloque 2 — K8s Core (S4-S7)" kubectl minikube
check_group "Bloque 2 — Escala, Seguridad y GitOps (S8-S12)" helm trivy kubeseal cosign hey kompose

echo ""
echo "[3/4] Docker Engine:"
docker version --format '  Client: {{.Client.Version}} | Server: {{.Server.Version}}' 2>/dev/null \
  || echo "  [AVISO] dockerd no responde (revisa 'sudo systemctl start docker' o grupo docker)"
docker info 2>/dev/null | grep -iE "Storage Driver|Operating System" | sed 's/^/  /' || true

echo ""
echo "[4/4] Enlace python -> python3 (util en Oracle Linux 9):"
if command -v python >/dev/null 2>&1; then
  echo "  [OK]    python -> $(command -v python)"
else
  echo "  [INFO]  Si un script llama 'python', crea el enlace: sudo ln -sf /usr/bin/python3 /usr/local/bin/python"
fi
