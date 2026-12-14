#!/usr/bin/env bash
set -euo pipefail

PROFILE="${1:-mi-cluster}"

echo "=== 1. Creando cluster local de 3 nodos ($PROFILE) en Docker ==="
minikube start --nodes 3 --driver=docker --profile "$PROFILE"

echo "=== 2. Activando addons base (metricas, ingress HTTP y LoadBalancer local) ==="
minikube addons enable metrics-server --profile "$PROFILE"
minikube addons enable ingress --profile "$PROFILE"
minikube addons enable metallb --profile "$PROFILE"

echo "=== 3. Apuntando kubectl y creando namespace demo-dev (idempotente) ==="
kubectl config use-context "$PROFILE"
kubectl create namespace demo-dev --dry-run=client -o yaml | kubectl apply -f -

echo "=== 4. Verificacion rapida ==="
kubectl get nodes -o wide
kubectl get pods -A
