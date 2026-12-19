# Acordeón Rápido de Comandos (Cheat Sheet de 1 Página para Alumnos)

> **Cómo usar esta hoja:** Tenla abierta a un lado de tu terminal durante clase y retos sin plantilla. Aquí están **solo los comandos de supervivencia** de `M0` hasta `S12` agrupados por tarea real.

---

## 1. Terminal Linux, WSL2 y Git (`M0`)
```bash
cd ~ && pwd                                    # Siempre trabaja en /home/<usuario>, NO en /mnt/c/...
ps -p 1 -o comm=                               # Debe mostrar systemd
bash practicas/00-entorno/verificar-entorno.sh # Verifica tus herramientas instaladas por bloque

git status -s                                  # SIEMPRE antes de git add (evita subir secret.yaml / .env)
git checkout -b mi-rama                        # Crea rama nueva
git add <archivo> && git commit -m "cambio"    # Guarda commit limpio
git revert HEAD --no-edit                      # Rollback auditable en GitOps (S11)
```

---

## 2. Docker (`S1–S3`)
```bash
# Ciclo de vida y pruebas
docker run -d --name api -p 18080:8000 demo-segura:v1   # -p HOST:CONTENEDOR (app escucha en 0.0.0.0:8000)
docker ps -a                                            # Ver contenedores vivos y detenidos
docker logs -f api                                      # Ver salida estándar en vivo
docker exec -it api sh                                  # Entrar a una shell dentro del contenedor
docker diff api                                         # Ver archivos modificados en capa escribible
docker rm -f api                                        # Detener y eliminar contenedor

# Build seguro y Compose
docker build -f Dockerfile.seguro -t demo-segura:v1 .   # ¡No olvides el punto "." al final!
docker inspect -f '{{.Config.User}}' demo-segura:v1     # Verificar USER 10001 (no-root)
trivy image --severity HIGH,CRITICAL --exit-code 1 demo-segura:v1
docker compose -f compose.endurecido.yaml up -d --build
docker compose -f compose.endurecido.yaml down          # Conserva volúmenes (¡NO agregues -v si quieres tus datos!)
```

---

## 3. Kubernetes Base y Diagnóstico en 3 Capas (`S4–S5`)
```bash
# Clúster y navegación
bash practicas/00-entorno/crear-cluster.sh mi-cluster   # Crea 3 nodos + metrics-server + ingress + metallb
kubectl get nodes -o wide                               # Ver los 3 nodos Ready
kubectl get deploy,rs,pod,svc -n demo-dev -o wide       # Capa 1: estado general

# Diagnóstico en 3 Capas (SIEMPRE en este orden)
kubectl get pods -n demo-dev                            # 1) Síntoma (Pending / ImagePullBackOff / CrashLoopBackOff)
kubectl describe pod <pod> -n demo-dev | tail -25       # 2) Causa en "Events:"
kubectl logs <pod> -n demo-dev --previous               # 3) Último error de la app antes de morir

# Generar YAML sin memorizar y verificar gobernanza
kubectl create deploy api --image=nginxinc/nginx-unprivileged:1.27-alpine --dry-run=client -o yaml > deploy.yaml
kubectl describe quota,limitrange -n demo-dev
kubectl describe rs -n demo-dev                         # Si ReplicaSet quedó en CURRENT: 0 tras PSS restricted
```

---

## 4. Configuración, Despliegues Sin Caídas y Persistencia (`S6–S7`)
```bash
# S6: Secretos (Base64 != cifrado), kubeseal y rotación
kubectl get secret demo-secreto -n demo-dev -o jsonpath='{.data.DB_PASS}' | base64 -d; echo
kubeseal --cert pub-cert.pem --format yaml < secret.yaml > sealed.yaml && rm secret.yaml
kubectl rollout restart deploy/demo-s6-app -n demo-dev  # Obligatorio al rotar Secret inyectado como envFrom

# S7: Rollback, Blue-Green, Canary, Ingress y PVC
kubectl rollout history deploy/demo-api -n demo-dev
kubectl rollout undo deploy/demo-api -n demo-dev
kubectl patch svc demo-bg -n demo-dev -p '{"spec":{"selector":{"color":"green"}}}'
kubectl get ingress,pvc,pv,sc -n demo-dev
```

---

## 5. Probes, Autoescalado y Observabilidad (`S8`)
```bash
# Dentro de Pods Alpine (usa "--" y wget; Alpine NO trae curl)
kubectl exec <pod> -n demo-dev -- wget -qO- http://localhost:8000/healthz

# Escalar con carga real contra el Service (port-forward solo golpea 1 Pod)
hey -z 60s -c 20 http://<IP-O-SERVICE>/api/unidades
kubectl get hpa,vpa,scaledobject -n demo-dev

# PromQL sin que curl rompa las llaves {}
curl -sgG 'http://localhost:9090/api/v1/query' --data-urlencode 'query=up{namespace="demo-dev"}'
# Error Budget mensual al 99.9%: 30 * 24 * 60 * 0.001 = 43.2 minutos/mes
```

---

## 6. Seguridad (`S9`), CI/CD (`S10`), Helm/Kustomize (`S11`) y Defensa (`S12`)
```bash
# S9: RBAC mínimo y prueba de admisión
kubectl auth can-i get configmaps --as=system:serviceaccount:demo-dev:demo-sa -n demo-dev      # yes
kubectl auth can-i delete deployments --as=system:serviceaccount:demo-dev:demo-sa -n demo-dev  # no
kubectl auth can-i get secrets --as=system:anonymous -n demo-dev                               # no
kubectl get clusterpolicy

# S10: Auditoría local pre-push (Trivy + SBOM Syft)
trivy config --severity HIGH,CRITICAL . --format table
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock anchore/syft docker:demo-segura:v1 -o cyclonedx-json > /tmp/sbom.cdx.json

# S11: Kustomize y Helm (previsualiza antes de aplicar!)
kubectl kustomize practicas/02-kubernetes/14-kustomize-base-overlays/overlays/dev
kubectl apply -k practicas/02-kubernetes/14-kustomize-base-overlays/overlays/dev
helm lint practicas/02-kubernetes/15-helm-demo-chart/
helm upgrade --install demo-app practicas/02-kubernetes/15-helm-demo-chart/ -n demo-dev --set replicas=2
helm history demo-app -n demo-dev && helm rollback demo-app 1 -n demo-dev
```
