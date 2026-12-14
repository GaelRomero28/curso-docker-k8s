#!/usr/bin/env bash
set -euo pipefail

PROFILE="${1:-mi-cluster}"
MODE="${2:-}"

if [[ "$MODE" == "--borrar" ]]; then
  echo "=== Eliminando por completo el cluster $PROFILE ==="
  minikube delete -p "$PROFILE"
else
  echo "=== Deteniendo $PROFILE (conserva apps, addons y configuracion) ==="
  minikube stop -p "$PROFILE"
  echo "Para volver a encenderlo: minikube start -p $PROFILE"
  echo "Para destruirlo desde cero: bash detener-cluster.sh $PROFILE --borrar"
fi
