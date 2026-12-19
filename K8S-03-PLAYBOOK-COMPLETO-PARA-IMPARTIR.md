# K8s 03 — Playbook Completo para Impartir Kubernetes (Lecciones 9 a 25 · `S4–S12`)

> **Cómo usar este documento cuando tú des el curso:** Está diseñado para que **nunca repitas el error de saltar conceptos sin contexto**. Cada lección sigue la misma receta:
> 1. **Idea clave en 15 segundos** (para abrir el tema).
> 2. **Qué explicar y qué dibujar en el pizarrón** (conectando siempre con Docker).
> 3. **Demo en vivo comentada con salida esperada** (100% compatible con `PSS restricted` y `ResourceQuota`).
> 4. **Preguntas difíciles de alumnos (y su respuesta exacta)** para que nunca te agarren en curva.

---

## Convención Unificada del Curso (Un solo estándar limpio)

Para evitar mezclar dos repositorios distintos (como pasó con `flota-*` vs `demo-*`), este Playbook unifica todo sobre estos nombres:
- **Clúster Minikube:** `mi-cluster` (3 nodos en Docker). *(Si estás en tu curso de oficina, equivale a `flota-lab`).*
- **Namespaces:** `demo-dev`, `demo-qa`, `demo-prod`. *(Equivale a `flota-dev`, `flota-qa`, `flota-prod`).*
- **Imagen de ejemplo universal:** `nginxinc/nginx-unprivileged:1.27-alpine` (puerto interno **`8080`**, corre como usuario no-root `101`, así que pasa `PSS restricted` sin fallar; si tus alumnos ya construyeron su propia imagen `demo-segura:v1` del Bloque 1 en puerto `8000`, pueden cargarla con `minikube image load demo-segura:v1 -p mi-cluster`).
- **Manifiestos listos:** Ejecutables directamente desde [`./practicas/02-kubernetes/`](./practicas/02-kubernetes/) y comentados línea por línea en [`K8S-04-PLANTILLAS-YAML-COMENTADAS.md`](./K8S-04-PLANTILLAS-YAML-COMENTADAS.md). Scripts del clúster en [`./practicas/00-entorno/`](./practicas/00-entorno/).
- **Pruebas vs Producción (On-Premise y Cloud):** Guía y calculadora de costos (`AWS EKS`, `Azure AKS`, `GKE` vs `kubeadm` vs `minikube`) en [`K8S-05-PRUEBAS-VS-ONPREMISE-VS-CLOUD.md`](./K8S-05-PRUEBAS-VS-ONPREMISE-VS-CLOUD.md).
- **Sesión 6 real (`ConfigMap`/`Secret`, `env` vs `0444`, `kubeseal`, rotación):** Guía pulida en [`K8S-06-GUIA-PREVIA-SESION-6.md`](./K8S-06-GUIA-PREVIA-SESION-6.md) + manifiesto `09-s6-env-y-volumen.yaml`.
- **Sesión 7 completa (`Rollbacks`, `Blue-Green`, `Canary`, `MetalLB`/`Ingress`/`TLS`, `Longhorn`, `NetworkPolicy`):** Ver [`K8S-07-GUIA-PREVIA-SESION-7.md`](./K8S-07-GUIA-PREVIA-SESION-7.md) + plantillas `10-blue-green.yaml` y `11-canary.yaml`.
- **Sesión 8 completa (`Probes`, `HPA`/`VPA`/`KEDA`, `Prometheus`/`Loki`/`Tempo`, `SLO`):** Ver [`K8S-08-GUIA-PREVIA-SESION-8.md`](./K8S-08-GUIA-PREVIA-SESION-8.md) + plantilla `12-probes-hpa.yaml`.
- **Sesión 9 (`RBAC`, Auditoría `audit.log`, `Kyverno`, `cosign`):** Ver [`K8S-09-GUIA-PREVIA-SESION-9.md`](./K8S-09-GUIA-PREVIA-SESION-9.md) + plantilla `13-rbac-kyverno-ejemplo.yaml`.
- **Sesión 10 (`CI/CD` Seguro, `Trivy`, `SBOM`, `cosign`):** Ver [`K8S-10-CICD-SEGURO-SBOM-FIRMA.md`](./K8S-10-CICD-SEGURO-SBOM-FIRMA.md) + `16-pipeline-ci-cd-ejemplo.yml`.
- **Sesión 11 (`Helm`, `Kustomize`, `GitOps`):** Ver [`K8S-11-HELM-KUSTOMIZE-GITOPS.md`](./K8S-11-HELM-KUSTOMIZE-GITOPS.md) + kits `14-kustomize-base-overlays/` y `15-helm-demo-chart/`.
- **Sesión 12 (`Proyecto Integrador`, Rúbrica y Defensa en Vivo):** Ver [`K8S-12-PROYECTO-INTEGRADOR-Y-DEFENSA.md`](./K8S-12-PROYECTO-INTEGRADOR-Y-DEFENSA.md) y cuadernillo [`S9-S12-KUBERNETES-PULIDO-ALUMNO.md`](./S9-S12-KUBERNETES-PULIDO-ALUMNO.md).

---

## Mapa Narrativo del Bloque 2 (Lecciones 9 a 25)

```mermaid
flowchart TD
    L9["9. ¿Por qué K8s?"] --> L10["10. Sandbox transparente"]
    L10 --> L11["11. App viva (Pod → Service)"]
    L11 --> L12["12. Control Plane y Workers"]
    L12 --> L13["13. kubectl + Debug 3 capas"]
    L13 --> L14["14. Namespaces y Cuotas"]
    L14 --> L15["15. PSS restricted y PDB"]
    L15 --> L16["16. Workloads (STS/DS/Job)"]
    L16 --> L17["17. ConfigMap y Secret"]
    L17 --> L18["18. ClusterIP/LB/Ingress"]
    L18 --> L19["19. Rollbacks, Blue-Green y Canary"]
    L19 --> L20["20. PV, PVC y StorageClass"]
    L20 --> L21["21. Probes, HPA/VPA/KEDA y Observabilidad"]
    L21 --> L22["22. Seguridad: RBAC, Audit, Kyverno y cosign (S9)"]
    L22 --> L23["23. CI/CD Seguro: Trivy Gate, SBOM y cosign (S10)"]
    L23 --> L24["24. Helm, Kustomize y GitOps con Git (S11)"]
    L24 --> L25["25. Proyecto Integrador y Defensa en Vivo (S12)"]
```

> **Decisión pedagógica clave:** En el curso original te mostraron primero las entrañas (`etcd`, borrar el `scheduler`, `Static Pods`) **antes** de enseñarte a desplegar una app. Aquí invertimos el orden: en la **Lección 11** el alumno logra levantar una app viva que se autorrepara, y recién en la **Lección 12** abrimos el cofre para ver qué pasó por dentro.

---

## Parte I — Fundamentos y Primera App Viva (Sesión S4 Reordenada)

### Lección 9 — ¿Qué problema resuelve Kubernetes? (Del Compose al Clúster)

#### 🎯 Idea clave en 15 segundos
> "Docker Compose coordina varios contenedores en **una sola máquina**. Kubernetes une **varios servidores** como si fueran uno solo para que si muere una máquina o crece el tráfico, tu aplicación siga viva."

#### 🗣️ Qué explicar y qué dibujar
- Dibuja una línea vertical en el pizarrón:
  - **Izquierda (`Docker Compose`):** 1 caja grande ("Servidor 1") con `proxy`, `api`, `db`. Pregunta al grupo: *"¿Qué pasa si este servidor se queda sin luz o sin RAM?"* → Todo muere.
  - **Derecha (`Kubernetes`):** 3 cajas ("Nodo 1", "Nodo 2", "Nodo 3") unidas por una nube arriba ("Cerebro K8s"). Si muere el Nodo 2, el cerebro mueve los contenedores al Nodo 3.
- Muestra la lámina [`./assets/03-puente-docker-a-kubernetes.jpg`](./assets/03-puente-docker-a-kubernetes.jpg) y recorre la tabla de equivalencias (`Contenedor → Pod`, `Compose service → Deployment`, `Red DNS → Service`, `Volumen → PVC`, `.env → ConfigMap/Secret`).

#### ❓ Pregunta típica de alumno
- ***"¿Entonces Kubernetes reemplaza a Docker?"*** → *"No, lo complementa. Sigues usando `Dockerfile` para construir imágenes; Kubernetes es el director de orquesta que decide en qué servidor corre cada contenedor y cuántos clones necesita."*

---

### Lección 10 — Tu Sandbox Transparente (`minikube`, `kubectl` y addons sin cajas negras)

#### 🎯 Idea clave en 15 segundos
> "Antes de correr scripts mágicos, armamos nuestro laboratorio viendo cada línea: **`minikube`** simula 3 servidores usando Docker, y **`kubectl`** es nuestro control remoto."

#### 🗣️ Qué explicar (Regla de las 3 cubetas)
- Explica explícitamente qué herramientas **sí importan hoy** (`minikube` + `kubectl`) y cuáles solo dejaremos encendidas para sesiones futuras (`metrics-server` = termómetro CPU/RAM, `ingress` = recepcionista web, `metallb` = balanceador local).
- **Aclaración clave:** Si en clase mencionan `floci`, diles: *"Es un emulador de AWS para futuras prácticas cloud; no es Kubernetes"*.

#### 💻 Demo en vivo (Construir y validar `mi-cluster`)
```bash
# 1. Crear clúster local de 3 nodos usando Docker
minikube start --nodes 3 --driver=docker --profile mi-cluster

# 2. Encender los 3 addons (explicando en voz alta para qué sirve cada uno)
minikube addons enable metrics-server --profile mi-cluster
minikube addons enable ingress --profile mi-cluster
minikube addons enable metallb --profile mi-cluster

# 3. Conectar kubectl a este clúster y crear el namespace base (idempotente)
kubectl config use-context mi-cluster
kubectl create namespace demo-dev --dry-run=client -o yaml | kubectl apply -f -

# 4. Comparar "desde afuera" (Docker) vs "desde adentro" (Kubernetes)
docker ps --format "table {{.Names}}\t{{.Status}}"
kubectl get nodes -o wide
```
- **Salida esperada:** `docker ps` muestra 3 contenedores (`mi-cluster`, `mi-cluster-m02`, `mi-cluster-m03`); `kubectl get nodes` muestra 3 nodos en estado `Ready`.

#### ❓ Pregunta típica de alumno
- ***"¿Por qué `docker ps` muestra contenedores si todavía no desplegué nada?"*** → *"Porque en este laboratorio cada 'servidor' de Kubernetes es en realidad un contenedor de Docker simulando una máquina completa."*

---

### Lección 11 — Tu Primera App Viva (`Pod` → `ReplicaSet` → `Deployment` → `Service`)

#### 🎯 Idea clave en 15 segundos
> "En Kubernetes nunca corres contenedores sueltos: los envuelves en un **Pod**, los cuida un **Deployment**, y la gente los encuentra por un **Service** gracias a las **etiquetas (`labels`)**."

#### 🗣️ Qué explicar y qué dibujar
1. **Pod:** Cápsula descartable con IP temporal. Si muere, renace con **otro nombre y otra IP**.
2. **ReplicaSet:** Cuenta copias (*"pediste 2, solo hay 1, creo otra"*).
3. **Deployment:** Lo que tú creas; actualiza sin caída.
4. **Service:** Teléfono fijo (IP y DNS estable).
5. **Pegamento invisible:** Dibuja una etiqueta de precio (`app: demo-api`) en el Pod y un imán (`selector: app=demo-api`) en el Service. *"Si escribes mal una letra, el YAML no falla, pero el Service apunta a 0 Pods."*

#### 💻 Demo en vivo (Levantar, acceder con `port-forward` y probar autorreparación)
```bash
# 1. Generar el Deployment sin memorizar YAML (2 réplicas de nginx no-root en puerto 8080)
kubectl create deployment demo-api \
  --image=nginxinc/nginx-unprivileged:1.27-alpine \
  --replicas=2 -n demo-dev

# 2. Crear el Service que apunta al Deployment por etiquetas
kubectl expose deployment demo-api --port=80 --target-port=8080 -n demo-dev

# 3. Ver la cadena completa: Deployment -> ReplicaSet -> 2 Pods -> Service
kubectl get deploy,rs,pod,svc -n demo-dev -o wide

# 4. Probar que responde abriendo un túnel temporal hacia el Service
kubectl port-forward -n demo-dev svc/demo-api 18080:80 &
sleep 2
curl -I http://localhost:18080       # Salida esperada: HTTP/1.1 200 OK
pkill -f "port-forward"

# 5. Magia en vivo: matar 1 Pod y ver que renace con otro nombre y otra IP
POD_VICTIMA=$(kubectl get pods -n demo-dev -l app=demo-api -o jsonpath='{.items[0].metadata.name}')
kubectl delete pod "$POD_VICTIMA" -n demo-dev
kubectl get pods -n demo-dev -o wide
```
- **Qué señalar en pantalla:** El nuevo Pod tiene distinto nombre e IP, pero `svc/demo-api` conserva su misma `CLUSTER-IP` y sigue funcionando.

---

### Lección 12 — La Película Por Dentro (`Control Plane` vs `Workers` y el Experimento del Scheduler)

#### 🎯 Idea clave en 15 segundos
> "Ahora que ya viste vivir un Pod, abramos el cofre: cuando escribiste `kubectl create`, hablaste con el **Control Plane** (el cerebro), que le mandó el trabajo a un **Worker** (el obrero)."

#### 🗣️ Qué explicar
Apóyate en la lámina [`./assets/02-pelicula-kubectl-apply.jpg`](./assets/02-pelicula-kubectl-apply.jpg) y narra paso a paso del 1 al 8:
- **Control Plane (`kube-system`):** `kube-apiserver` (ventanilla única `:6443`) → `etcd` (memoria oficial, quórum impar `N/2 + 1`) → `kube-controller-manager` (crea Pods `Pending`) → `kube-scheduler` (elige en qué Worker cabe).
- **Workers:** `kubelet` (recibe orden) → `containerd` (corre contenedor) → `kube-proxy` (red de Services).
- **Static Pods:** Explica que en `/etc/kubernetes/manifests/` viven los 4 archivos maestros que `kubelet` vigila para que el cerebro sea inmortal.

#### 💻 Demo en vivo (El experimento del `kube-scheduler`)
```bash
# 1. Ver los 4 componentes del cerebro vivos y su salud interna
kubectl get pods -n kube-system
kubectl get --raw='/readyz?verbose' | head -8

# 2. Ver dónde viven sus recetas (Static Pods)
minikube ssh -p mi-cluster -- 'ls -la /etc/kubernetes/manifests/'

# 3. Borrar el scheduler y lanzar un Pod nuevo
kubectl -n kube-system delete pod -l component=kube-scheduler
kubectl run experimento --image=nginxinc/nginx-unprivileged:1.27-alpine -n demo-dev
kubectl get pods -n demo-dev | grep experimento
# Salida esperada: experimento   0/1   Pending   (se guardó en etcd, pero nadie lo acomoda)

# 4. Esperar a que kubelet reviva al scheduler (~60-90s)
sleep 90
kubectl get pods -n kube-system | grep scheduler   # Ya está 1/1 Running
kubectl get pods -n demo-dev | grep experimento    # Ahora pasó a 1/1 Running

# 5. Limpiar
kubectl delete pod experimento -n demo-dev
```

#### ❓ Pregunta típica de alumno
- ***"Si borré `kube-scheduler` y tardó 90s en volver, ¿por qué mis apps existentes no se cayeron?"*** → *"Porque el `scheduler` solo decide dónde nacen Pods **nuevos**. Lo que ya está corriendo sigue vivo en cada Worker gracias a `kubelet` y `containerd`."*

---

### Lección 13 — Cómo Hablar con `kubectl`, `jsonpath` y Diagnóstico en 3 Capas

#### 🎯 Idea clave en 15 segundos
> "Nunca memorices YAML ni adivines errores: usa `--dry-run=client -o yaml` para generar plantillas y sigue la receta **`get → describe → logs`**."

#### 🗣️ Qué explicar
- Muestra las láminas [`./assets/19-anatomia-yaml-k8s-labels-pss.jpg`](./assets/19-anatomia-yaml-k8s-labels-pss.jpg) y [`./assets/04-workloads-y-diagnostico-k8s.jpg`](./assets/04-workloads-y-diagnostico-k8s.jpg).
- Explica las **4 llaves del YAML** (`apiVersion`, `kind`, `metadata`, `spec`).
- Desarma **`jsonpath`** en 1 minuto: `range .items[*]` recorre la lista de nodos, `{.metadata.name}` saca el nombre y `{end}` cierra el ciclo.
- Configura **alias seguros** (`k`, `kgp`, `kdp`, `kl`, `kaf`) explicando por qué **no** creamos alias para `delete`.

#### 💻 Demo en vivo (Romper un Pod a propósito y diagnosticarlo en 3 capas)
```bash
# 1. Generar un Pod con tag de imagen falso (compatible con PSS)
kubectl run pod-roto --image=nginxinc/nginx-unprivileged:noexiste -n demo-dev

# 2. Capa 1 (get): ver el síntoma
kubectl get pods -n demo-dev -o wide     # Ves ErrImagePull / ImagePullBackOff

# 3. Capa 2 (describe): leer la causa en Events
kubectl describe pod pod-roto -n demo-dev | tail -15

# 4. Capa 3 (logs): ver por qué no hay logs aún
kubectl logs pod-roto -n demo-dev        # Dice "waiting to start" (logs solo existen si arrancó)

# 5. Limpiar
kubectl delete pod pod-roto -n demo-dev
```

---

## Parte II — Gobierno, Seguridad y Workloads (Sesión S5 Reordenada)

### Lección 14 — Multi-entorno (`Namespaces`, `CoreDNS`, `ResourceQuota` y `LimitRange`)

#### 🎯 Idea clave en 15 segundos
> "Un `Namespace` separa carpetas lógicas (`dev`, `qa`, `prod`), pero sin `ResourceQuota` y `LimitRange` un error en desarrollo puede comerse toda la RAM del clúster."

#### 🗣️ Qué explicar
- **Unidades:** `1000m = 1 vCPU` (`50m` = 5% núcleo); `128Mi` ≈ 134 MB.
- **`requests` vs `limits`:** `requests` = mínimo garantizado para el `scheduler`; `limits` = techo máximo (si pasas CPU se frena/*throttling*; si pasas RAM muere con **`OOMKilled` / 137**).
- **`ResourceQuota` vs `LimitRange`:** Quota = presupuesto total acumulado del departamento (obliga a que todo Pod nuevo declare `requests`); LimitRange = regla individual por contenedor (pone defaults y topes `Max` por Pod).
- **Aclaración clave ("No retroactivo"):** Ni `ResourceQuota`, ni `LimitRange`, ni `PSS restricted` matan Pods viejos que ya existían antes (por eso `quota` puede marcar `pods: 2` con `requests: 0`). Si borras esos Pods viejos, el `ReplicaSet` intenta recrearlos bajo las reglas nuevas y se atora en `CURRENT: 0` (`FailedCreate` en `kubectl describe rs`) si le faltan los **4 campos obligatorios de `PSS restricted`**: `runAsNonRoot: true`, `seccompProfile: RuntimeDefault`, `allowPrivilegeEscalation: false` y `capabilities.drop: ["ALL"]`.
- **`CoreDNS`:** Mismo namespace → `http://demo-api`; otro namespace → `http://demo-api.demo-dev`. (Aclara que **Namespace NO bloquea tráfico de red**; para eso existe `NetworkPolicy`).

#### 💻 Demo en vivo (Usando `practicas/02-kubernetes/00-namespaces-cuotas.yaml`)
```bash
kubectl apply -f practicas/02-kubernetes/00-namespaces-cuotas.yaml
kubectl describe quota quota-dev -n demo-dev
kubectl describe limitrange limites-dev -n demo-dev
# Al desplegar demo-api verás cómo sube el campo "Used" en la cuota
```

---

### Lección 15 — Seguridad en la Puerta (`PSS restricted`) y Seguro de Vida (`PDB`)

#### 🎯 Idea clave en 15 segundos
> "**`PSS restricted`** rechaza contenedores peligrosos (`root`) antes de guardarlos en `etcd`; **`PDB`** impide que un mantenimiento apague todas tus réplicas al mismo tiempo."

#### 🗣️ Qué explicar
- Los 3 niveles de **Pod Security Standards**: `privileged`, `baseline` y **`restricted`**.
- **Advertencia crucial en clase:** Si activas `enforce=restricted` en un namespace, la imagen `nginx` normal **falla** (`Forbidden`) porque arranca como `root` (`UID 0`). Usa siempre `nginxinc/nginx-unprivileged:1.27-alpine` o tu imagen con `USER 10001` + `allowPrivilegeEscalation: false`.
- **PDB:** Si un Worker va a mantenimiento (`kubectl drain`), Kubernetes garantiza que al menos `minAvailable` réplicas sigan vivas antes de apagar otra.

#### 💻 Demo en vivo
```bash
# 1. Etiquetar demo-dev con PSS restricted
kubectl label ns demo-dev pod-security.kubernetes.io/enforce=restricted --overwrite

# 2. Intentar meter un Pod como root -> DEBE FALLAR EN LA PUERTA
cat <<'EOF' | kubectl apply -f - -n demo-dev
apiVersion: v1
kind: Pod
metadata:
  name: root-pod
spec:
  containers:
    - name: c
      image: nginx:1.27-alpine
      securityContext:
        runAsUser: 0
EOF
# Salida esperada: Error from server (Forbidden): ... violates PodSecurity "restricted:latest"

# 3. Aplicar y revisar PDB (usando practicas/02-kubernetes/02-pdb.yaml)
kubectl apply -f practicas/02-kubernetes/02-pdb.yaml
kubectl get pdb -n demo-dev
```

---

### Lección 16 — Elegir el Workload Correcto (`Deployment`, `StatefulSet`, `DaemonSet`, `Job/CronJob`)

#### 🎯 Idea clave en 15 segundos
> "No todo es un `Deployment`: elige el jefe según si tu app es clonable, guarda datos con nombre propio, corre 1 por servidor o es una tarea puntual."

#### 🗣️ Qué explicar
Usa la mitad superior de [`./assets/04-workloads-y-diagnostico-k8s.jpg`](./assets/04-workloads-y-diagnostico-k8s.jpg) y las 4 analogías:
- **`Deployment`:** Meseros clonables (APIs sin estado).
- **`StatefulSet`:** Escritorio numerado (`db-0`, `db-1` + su propio PVC).
- **`DaemonSet`:** Guardia por puerta (1 en cada Nodo).
- **`Job` / `CronJob`:** Mensajero por encargo (1 vez o por horario).

#### 💻 Demo en vivo (Usando `practicas/02-kubernetes/03-workloads.yaml`)
```bash
kubectl apply -f practicas/02-kubernetes/03-workloads.yaml
kubectl get sts,ds,cronjob,pods,pvc -n demo-dev -o wide

# Disparar un Job manual desde el CronJob sin esperar el reloj
kubectl create job --from=cronjob/demo-reporte prueba-manual -n demo-dev
kubectl logs -n demo-dev -l job-name=prueba-manual

# Limpiar (notando que los PVCs del StatefulSet sobreviven hasta borrarlos aparte)
kubectl delete job prueba-manual -n demo-dev
kubectl delete -f practicas/02-kubernetes/03-workloads.yaml
kubectl delete pvc -n demo-dev -l app=demo-db
```

---

## Parte III — Configuración Segura y Puente al Cierre de Bloque 2 (Lecciones 17 a 20 · `S6–S7`)

La **Lección 17** corresponde exactamente a tu **Sesión 6** (`ConfigMaps`, `Secrets`, `kubeseal` y rotación); las **Lecciones 18–20** cubren la **Sesión 7** (`Rollbacks`, `Ingress` y almacenamiento persistente).

### Lección 17 (S6) — `ConfigMap`, `Secret` (`Base64` ≠ Cifrado), `kubeseal` y Rotación

#### 🎯 Idea clave en 15 segundos
> "`ConfigMap` y `Secret` sacan la configuración fuera de la imagen; pero como **`Base64` no es cifrado**, necesitas **`kubeseal`** para Git, montaje como archivo (`0444`) para mayor higiene y **`rollout restart`** cuando rotes claves."

#### 🗣️ Qué explicar (y los 4 puntos que otros instructores omiten)
Apóyate en la lámina [`./assets/09-sesion-6-config-secrets-kubeseal.jpg`](./assets/09-sesion-6-config-secrets-kubeseal.jpg):
1. **`ConfigMap` vs `Secret`:** `ConfigMap` guarda texto en claro (`APP_ENV`, `LOG_LEVEL`, `DB_HOST`). `Secret` guarda credenciales en **Base64** (cualquiera con permiso de lectura corre `base64 -d` y la lee). La protección real viene de **RBAC** + cifrado en reposo de **`etcd`**.
2. **Inyección `env` vs Volumen (`0444` en `tmpfs`):**
   - `env` / `envFrom`: visible con `printenv` dentro del contenedor; **nunca se actualiza solo** si editas el Secret. *(Nota: `kubectl describe pod` oculta el valor del Secret, pero el proceso sí lo tiene en memoria/entorno).*
   - **Volumen montado (`/etc/secrets/`):** Kubernetes lo monta en **RAM (`tmpfs`)** con permisos **`0444`** (solo lectura), fuera de `printenv`, y `kubelet` sincroniza cambios tras ~60s (sin `subPath`).
3. **¿Cómo funciona `kubeseal` (`SealedSecrets`) sin magia?**
   - Un **Controlador** dentro del clúster guarda la **llave privada** y registra un **CRD (`SealedSecret`)**.
   - Tu CLI `kubeseal` usa la **llave pública** del controlador para cifrar el YAML en tu laptop. Ese `SealedSecret` cifrado **sí puede subirse a Git**; al aplicarlo en el clúster, el controlador lo descifra y crea el `Secret` real.
4. **Cuándo usar un Gestor Externo:** Secretos que rotan automáticamente cada pocas horas o exigen auditoría por lectura no viven ni en `Secret` simple ni en Git; van en **Vault / AWS Secrets Manager / Azure Key Vault** con External Secrets Operator.

#### 💻 Demo en vivo paso a paso (Usando `04-configmap-secret.yaml` + `09-s6-env-y-volumen.yaml`)
```bash
# 1. Crear ConfigMap y Secret
kubectl apply -f practicas/02-kubernetes/04-configmap-secret.yaml
kubectl describe configmap demo-config -n demo-dev

# 2. Demostrar con "ojos de atacante" que Base64 NO es cifrado
kubectl get secret demo-secreto -n demo-dev -o jsonpath='{.data.DB_PASS}' | base64 -d; echo

# 3. Desplegar app con ConfigMap en envFrom y Secret montado como archivo 0444
kubectl apply -f practicas/02-kubernetes/09-s6-env-y-volumen.yaml
kubectl exec deploy/demo-s6-app -n demo-dev -- printenv | grep -E 'APP_ENV|LOG_LEVEL|DB_PASS' || true
kubectl exec deploy/demo-s6-app -n demo-dev -- ls -la /etc/secrets/

# 4. Cifrar con kubeseal (si el controlador esta instalado en el cluster)
kubectl get secret demo-secreto -n demo-dev -o yaml | kubeseal --format yaml > /tmp/mi-sealedsecret.yaml

# 5. Rotar el secreto con EL MISMO nombre y reiniciar consumidores
kubectl create secret generic demo-secreto \
  --from-literal=DB_USER=appuser \
  --from-literal=DB_PASS=ClaveRotada2026 \
  -n demo-dev --dry-run=client -o yaml | kubectl apply -f -
kubectl rollout restart deploy/demo-s6-app -n demo-dev
kubectl exec deploy/demo-s6-app -n demo-dev -- cat /etc/secrets/DB_PASS; echo
```

#### ❓ Pregunta típica de alumno
- ***"¿Si cambio el `Secret` con `kubectl apply`, por qué mi API sigue fallando con la contraseña vieja?"*** → *"Porque si usas variables de entorno (`env`), Linux solo las entrega cuando nace el proceso. Rotar un secreto siempre es: **actualizar el Secret + `kubectl rollout restart`**."*

---

### Lección 18 — Cómo Entra Tráfico Real (`ClusterIP` vs `NodePort` vs `LoadBalancer/MetalLB` vs `Ingress`)

#### 🎯 Idea clave en 15 segundos
> "En la Lección 10 encendimos `metallb` e `ingress` y te preguntaste para qué eran. Aquí conectamos todo: cómo pasa un usuario real desde su navegador hasta tu Pod."

#### 🗣️ Qué explicar (Los 4 escalones de acceso)
1. **`ClusterIP` (default):** IP solo visible **dentro** del clúster (ej. para que tu API hable con Postgres; nadie entra desde internet).
2. **`NodePort`:** Abre un puerto alto (`30000–32767`) en todos los nodos. Útil para pruebas rápidas, feo para usuarios reales (`http://192.168.1.50:31200`).
3. **`LoadBalancer` (+ `MetalLB`):** En AWS/Azure te da una IP pública; en nuestro clúster local, **MetalLB** le regala una IP dedicada.
4. **`Ingress` (NGINX Ingress Controller):** Un único recepcionista HTTP/HTTPS que lee el dominio y ruta (`/api` → `svc-api`, `/` → `svc-web`) sin gastar una IP pública por cada microservicio.

#### 💻 Demo en vivo (Usando `practicas/02-kubernetes/05-ingress.yaml`)
```bash
kubectl apply -f practicas/02-kubernetes/05-ingress.yaml
kubectl get ingress -n demo-dev
# Probar simulando el dominio con header Host o dominio *.nip.io (TLS con Secret: kubectl create secret tls ...)
curl -H "Host: demo.local" http://$(minikube ip -p mi-cluster)/
# Con HTTPS de prueba autofirmado (-k ignora "certificate signed by unknown authority", esperado en lab):
# curl -vk https://demo.$(minikube ip -p mi-cluster).nip.io/ 2>&1 | grep -E 'SSL|subject|HTTP/'
```

---

### Lección 19 — Cero Caídas Reales (`Readiness` vs `Liveness` Probes + `Rollback`)

#### 🎯 Idea clave en 15 segundos
> "Que un contenedor diga `Running` no significa que tu app ya pueda responder usuarios. Las **Probes** son el equivalente evolucionado del `HEALTHCHECK` de Docker."

#### 🗣️ Qué explicar
- **`startupProbe`:** Para apps lentas que tardan 30s en arrancar; evita que Kubernetes las mate antes de tiempo.
- **`readinessProbe`:** *"¿Ya estás listo para recibir tráfico?"*. Si falla, el `Service` te saca de la rotación temporalmente **sin matar el Pod**.
- **`livenessProbe`:** *"¿Sigues vivo o te quedaste trabado?"*. Si falla, `kubelet` **reinicia el contenedor**.
- **3 estrategias de despliegue con reversibilidad:**
  - **`RollingUpdate` + `Rollback`:** Reemplazo gradual de Pods guardando el historial de `ReplicaSets`; si `v2` falla (`readinessProbe` no pasa), regresas con `kubectl rollout undo`.
  - **Blue-Green:** Dos Deployments completos al mismo tiempo (`blue` recibiendo tráfico, `green` en espera para probarlo por `port-forward`). Conmutas el 100% del tráfico en 1 segundo cambiando el `selector` del `Service` (`kubectl patch svc ... -p '{"spec":{"selector":{"color":"green"}}}'`).
  - **Canary (`90/10`):** Dos Deployments con la misma etiqueta padre en el `Service` (`stable` con 9 réplicas y `canary` con 1 réplica) para enviar ~10% del tráfico real a `v2` antes de escalar o revertir.

#### 💻 Demos en vivo (RollingUndo + Blue-Green + Canary)
Apóyate en la lámina [`./assets/10-sesion-7-rollbacks-ingress-storage.jpg`](./assets/10-sesion-7-rollbacks-ingress-storage.jpg):
```bash
# A. RollingUpdate + v2 rota + Rollout Undo (guarda 10 revisiones; si dice paused usa rollout resume)
kubectl rollout history deployment/demo-api -n demo-dev
kubectl set image deployment/demo-api nginx=nginxinc/nginx-unprivileged:v2-rota -n demo-dev
kubectl rollout undo deployment/demo-api -n demo-dev

# B. Blue-Green (10-blue-green.yaml): probar Green en privado y cambiar selector al 100%
kubectl apply -f practicas/02-kubernetes/10-blue-green.yaml
kubectl port-forward deploy/demo-bg-green 8082:8080 -n demo-dev &
curl -s http://localhost:8082/version    # green-v2 antes de mover usuarios
kubectl patch svc demo-bg -n demo-dev -p '{"spec":{"selector":{"color":"green"}}}'
# Revertir al instante si falla:
kubectl patch svc demo-bg -n demo-dev -p '{"spec":{"selector":{"color":"blue"}}}'

# C. Canary (11-canary.yaml): Service SIN "track" mezcla réplicas stable + canary
kubectl delete -f practicas/02-kubernetes/10-blue-green.yaml   # Libera cuota antes de escalar a 9+1
kubectl apply -f practicas/02-kubernetes/11-canary.yaml
kubectl port-forward svc/demo-canary 8083:80 -n demo-dev &
for i in $(seq 1 20); do curl -s http://localhost:8083/version; done | sort | uniq -c
```

#### ❓ Pregunta típica de alumno
- ***"¿Por qué no usamos Blue-Green para todo si revierte en 1 segundo?"*** → *"Porque mientras coexisten `Blue + Green` necesitas el **doble de CPU y RAM**, y si `v2` borró una columna en base de datos que `v1` leía, el rollback falla. Canary arriesga solo al 10%."*

---

### Lección 20 — Persistencia Real (`PV`, `PVC` y `StorageClass`)

#### 🎯 Idea clave en 15 segundos
> "Un **`PVC`** es el ticket con el que tu Pod pide un disco; **`StorageClass`** es la fábrica automática que crea ese disco (**`PV`**) sin que tengas que pedirlo a mano cada vez."

#### 🗣️ Qué explicar
- Conecta con Docker (`S3`): en Docker creabas `volumes: pgdata`. En Kubernetes:
  - **`PersistentVolume (PV)`:** El disco físico/virtual real disponible en la infraestructura.
  - **`PersistentVolumeClaim (PVC)`:** La solicitud del desarrollador (*"necesito 1Gi de disco ReadWriteOnce"*).
  - **`StorageClass`:** El aprovisionador automático (en `minikube` viene `standard` o `local-path` en 1 solo nodo — si el Pod renace en **otro** Worker pierde acceso a ese disco local; por eso en producción on-premise multi-nodo se usa **Longhorn**, Ceph o NFS).
- **Por qué en `StatefulSet` sobrevivieron los `PVC`:** Al borrar un `Deployment` o `StatefulSet`, Kubernetes protege tus datos dejando intacto el `PVC` hasta que tú lo borres conscientemente (`kubectl delete pvc`).

#### ❓ Pregunta típica de alumno
- ***"Si mi Pod con `PVC` muere y revive en otro Worker distinto, ¿por qué en `minikube` funcionó pero en varios servidores podría fallar?"*** → *"Porque `standard` o `local-path` guardan el disco en un solo servidor físico. En producción multi-nodo necesitas almacenamiento replicado/compartido como **Longhorn**, Ceph o discos administrados en la nube (EBS/Azure Disk)."*

---

### Lección 21 (S8) — Probes Sanos, Autoescalado (`HPA` / `VPA` / `KEDA`), 3 Señales y `SLO`

#### 🎯 Idea clave en 15 segundos
> "Un **`livenessProbe`** mal apuntado tumba apps sanas; **`HPA` escala réplicas, `VPA` recomienda `requests`, `KEDA` escala por eventos hasta 0**, y **Prometheus + Loki + Tempo** responden QUÉ pasó, DÓNDE y POR QUÉ."

#### 🗣️ Qué explicar (y en qué orden darlo para no confundir al grupo)
Apóyate en la lámina [`./assets/11-sesion-8-probes-autoescalado-observabilidad.jpg`](./assets/11-sesion-8-probes-autoescalado-observabilidad.jpg) y sigue este orden lógico: **1. Probes → 2. `Service` con `name: http` → 3. Observabilidad (Prometheus/Loki/Tempo) → 4. `HPA` → 5. `VPA Off` → 6. Quitar `HPA` y activar `KEDA`**.
1. **`startup` vs `liveness` vs `readiness`:** Si falla `liveness`, `kubelet` **reinicia** el contenedor (nunca lo apuntes a una BD ni a rutas `404`!). Si falla `readiness`, solo sale del `Service`.
2. **Regla de oro `HPA` vs `VPA` vs `KEDA`:** `HPA` necesita `resources.requests` para calcular `%` (y cargar vía `Service`, no `port-forward` que pega a 1 solo Pod; `p95 > 200ms` requiere `prometheus-adapter` aparte). Usa **`VPA` en modo `Off`** (`autoscaling.k8s.io/v1`) para obtener `requests` reales; **jamás combines `VPA-CPU Auto` con `HPA-CPU`**. **`KEDA`** (`ScaledObject`) crea un `HPA` por debajo: borra cualquier `HPA` previo antes de activarlo.
3. **Las 3 Señales + `SLO 99.9%`:** Métricas (`Prometheus` + `ServiceMonitor`, consulta con `curl -sgG --data-urlencode`), Logs (`Loki` + Promtail con PII masking), Trazas (`Tempo`). Al `99.9%`, en `30` días tienes **`43.2 min/mes`** de Error Budget para decidir si despliegas o estabilizas (y conecta con S9 vía `PSS`, `Admission` webhooks y `RBAC`).

#### 💻 Demo en vivo (Probes + HPA + Error Budget)
```bash
# 1. Aplicar Deployment con los 3 probes y HPA (50m cpu request obligatorio)
kubectl apply -f practicas/02-kubernetes/12-probes-hpa.yaml
kubectl get hpa -n demo-dev

# 2. Sabotaje didáctico: cambiar livenessProbe a /no-existe-404 para ver CrashLoopBackOff en app sana
# kubectl patch deploy demo-api-s8 -n demo-dev --type='json' -p='[{"op":"replace","path":"/spec/template/spec/containers/0/livenessProbe/httpGet/path","value":"/no-existe-404"}]'
kubectl describe pod -l app=demo-api-s8 -n demo-dev | grep -A4 Liveness

# 3. Calcular Error Budget mensual al 99.9% (43.2 min/mes):
python3 -c "print(30*24*60*0.001, 'minutos/mes')"
```

#### ❓ Pregunta típica de alumno
- ***"¿Por qué no puedo encender `HPA` y `VPA` en modo `Auto` al mismo tiempo para tener lo mejor de ambos mundos?"*** → *"Porque si sube la CPU, `HPA` agrega más Pods mientras `VPA Auto` mata y recrea los Pods más grandes: pelean por la misma métrica y desestabilizan el servicio. Usa **`VPA` en modo `Off`** solo como recomendador de `requests`."*

---

### Lección 22 (S9) — Seguridad: `RBAC`, Auditoría, `Kyverno` y `cosign`

#### 🎯 Idea clave en 15 segundos
> "**`RBAC`** decide quién puede tocar el edificio; **`audit.log`** graba quién entró a qué cuarto; **`Kyverno`** bloquea YAML inseguros (`:latest`, `root`, sin `limits`) antes de guardarlos en `etcd`, y **`cosign verifyImages`** solo deja correr imágenes firmadas por tu pipeline."

#### 🗣️ Qué explicar
Apóyate en la lámina [`./assets/14-sesion-9-seguridad-rbac-kyverno-cosign.jpg`](./assets/14-sesion-9-seguridad-rbac-kyverno-cosign.jpg):
1. **`RBAC` (`ServiceAccount` + `Role` + `RoleBinding`):** Nunca des `*` ni `cluster-admin`. Demuéstralo al instante con `kubectl auth can-i ... --as=...` (ej. un perfil de app de lectura vs un perfil `auditor`) y verifica que `system:anonymous` siempre responda `no`.
2. **Auditoría (`audit.log`):** Vive en el nodo Control Plane; en `minikube` nuevo requiere habilitar flags `--audit-log-path` en el arranque del `apiserver` (usa `sudo find /var/log -name "audit*"` si cambia ruta).
3. **`Kyverno` (`Validate`/`Mutate`, `Audit` vs `Enforce`) + `cosign verifyImages`:** Recuerda agregar primero el repo (`helm repo add kyverno ...`), esperar `1/1 Ready`, y si aplicas `Enforce` globalmente **excluir** `kube-system`, `kyverno`, `monitoreo`, `keda`, `metallb-system`. Si faltan archivos de test, prueba directo con `kubectl run --overrides='{"spec":{"securityContext":{"runAsUser":0}}}'`.

#### 💻 Demo en vivo (`13-rbac-kyverno-ejemplo.yaml`)
```bash
kubectl apply -f practicas/02-kubernetes/13-rbac-kyverno-ejemplo.yaml
kubectl auth can-i get configmaps --as=system:serviceaccount:demo-dev:demo-sa -n demo-dev      # yes
kubectl auth can-i delete deployments --as=system:serviceaccount:demo-dev:demo-sa -n demo-dev # no
kubectl auth can-i get secrets --as=system:anonymous -n demo-dev                              # no
```

#### ❓ Pregunta típica de alumno
- ***"Si ya tengo `PSS restricted` en el namespace, ¿para qué necesito también `Kyverno`?"*** → *"`PSS` solo cubre estándares base de seguridad de Pods (como no ser `root`). `Kyverno` te permite imponer reglas propias de negocio: prohibir `:latest`, exigir etiquetas de dueño/equipo, exigir `requests`/`limits` y bloquear imágenes que no vengan firmadas con `cosign`."*

---

### Lección 23 (S10) — CI/CD Seguro: Pipeline, Gate Duro `Trivy`, `SBOM` y `cosign`

#### 🎯 Idea clave en 15 segundos
> "Nadie sube imágenes compiladas a mano desde su laptop: el pipeline es la **cadena de custodia**. Compila, prueba, bloquea en rojo si hay vulnerabilidades remediables (`Trivy`) o secretos, entrega el inventario (**`SBOM` CycloneDX**) y **firma con `cosign`**."

#### 🗣️ Qué explicar
Apóyate en la lámina [`./assets/15-sesion-10-cicd-trivy-sbom-cosign.jpg`](./assets/15-sesion-10-cicd-trivy-sbom-cosign.jpg):
1. **Gate duro (`--exit-code 1`):** En `Trivy`, nunca relajes el filtro `HIGH,CRITICAL`: se actualiza la imagen base o librerías. Complementa con `trivy config` (`iac_scan`) sobre YAML y Dockerfiles.
2. **Por qué `secretos_scan` exige `dependencies: []`:** Si hereda `imagen.tar` o reportes JSON previos, detecta hashes `sha256` como si fueran contraseñas reales (falsos positivos). Y recuerda: limpia `secret.yaml` o `.pem` locales antes de `git add .`!
3. **`SBOM` (`sbom.cdx.json` con `Syft`) + `cosign`:** El SBOM responde en minutos qué servicios traen un CVE nuevo sin recompilar; la firma `cosign` cierra el círculo hacia Kyverno `verifyImages` (S9).

#### 💻 Demo en vivo (`16-pipeline-ci-cd-ejemplo.yml`)
```bash
git status -s
trivy config --severity HIGH,CRITICAL practicas/02-kubernetes/14-kustomize-base-overlays/base/
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock anchore/syft docker:demo-segura:v1 -o cyclonedx-json > /tmp/sbom.cdx.json
```

#### ❓ Pregunta típica de alumno
- ***"Si el gate de `Trivy` ya pasó en verde hoy, ¿de qué me sirve guardar el archivo `sbom.cdx.json`?"*** → *"Porque una vulnerabilidad crítica nueva (día cero) puede descubrirse la próxima semana. Con el `SBOM` archivado sabes en 10 segundos qué microservicios llevan la librería afectada sin tener que descargar ni reconstruir imágenes."*

---

### Lección 24 (S11) — Empaquetado y Despliegue Declarativo (`Helm`, `Kustomize` y `GitOps`)

#### 🎯 Idea clave en 15 segundos
> "Si copias 6 YAML para `dev`, `qa` y `prod`, al mes nadie sabe qué corre en producción. **Helm** empaqueta con plantillas y versiona releases; **Kustomize** parchea YAML puro desde `kubectl`, y **GitOps** dicta: lo que no está en Git no existe."

#### 🗣️ Qué explicar
Apóyate en la lámina [`./assets/16-sesion-11-helm-kustomize-gitops.jpg`](./assets/16-sesion-11-helm-kustomize-gitops.jpg):
1. **Helm vs Kustomize:** Helm usa `Chart.yaml` + `templates/` + `values.yaml` (si `templates/` falta, instala vacío; revisa nombres reales con `helm show values` ej. `replicas` vs `replicaCount`). Kustomize va integrado en `kubectl apply -k` / `kubectl diff -k`.
2. **La trampa del `selector` inmutable:** Si dos *overlays* (`dev` y `prod`) comparten el **mismo namespace** y usan `includeSelectors: true` con etiquetas distintas, `Deployment.spec.selector` choca por inmutabilidad. Solución: separar `namespace` por entorno (`demo-dev` vs `demo-prod`).
3. **GitOps puro:** Nunca corras `kubectl edit` en prod; todo pasa por commit / MR y volver atrás es **`git revert HEAD --no-edit`**.

#### 💻 Demo en vivo (`14-kustomize-base-overlays/` y `15-helm-demo-chart/`)
```bash
diff -u <(kubectl kustomize practicas/02-kubernetes/14-kustomize-base-overlays/overlays/dev) <(kubectl kustomize practicas/02-kubernetes/14-kustomize-base-overlays/overlays/prod) || true
helm lint practicas/02-kubernetes/15-helm-demo-chart/
helm template demo-app practicas/02-kubernetes/15-helm-demo-chart/ --values practicas/02-kubernetes/15-helm-demo-chart/values-prod.yaml | head -n 30
```

#### ❓ Pregunta típica de alumno
- ***"¿En una empresa real elijo `Helm` o `Kustomize`, o puedo usar ambos?"*** → *"Se usan ambos: **`Helm`** para instalar software empaquetado de terceros (Prometheus, Loki, Kyverno) o apps distribuibles versionadas, y **`Kustomize`** para ajustar YAML propios por entorno (`dev`/`qa`/`prod`) sin pelear con sintaxis de plantillas Go."*

---

### Lección 25 (S12) — Proyecto Integrador End-to-End y Defensa en Vivo (`40% + 60%`)

#### 🎯 Idea clave en 15 segundos
> "Un proyecto maduro no se defiende con diapositivas ni archivos sueltos: se demuestra en **un directorio homologado**, pasando los **9 criterios** (Imagen, CI/CD, Empaquetado, Config, Red/PVC, Probes/HPA, Observabilidad, Seguridad) y **4 pruebas reales de caída y recuperación**."

#### 🗣️ Qué explicar (Guion de 10–15 min + Homologación)
Apóyate en la lámina [`./assets/17-sesion-12-arquitectura-integradora-defensa.jpg`](./assets/17-sesion-12-arquitectura-integradora-defensa.jpg):
1. **Homologación antes del examen:** Un solo directorio limpio, namespaces consistentes (`demo-dev`/`qa`/`prod`), 4 candados `PSS restricted`, e indispensable **`name: http`** en los puertos del `Service`.
2. **Las 4 pruebas obligatorias en vivo:** (1) Matar un Pod y verlo recrearse, (2) Borrar un Pod con `PVC` y leer el archivo recuperado, (3) Subir cambio y revertir con `kubectl rollout undo`, (4) Generar carga con `hey` y mostrar métricas + `HPA` escalando.
3. **Cierre honesto:** Si algo quedó parcial, dilo con evidencia en tu plan de adopción a **30 días**; la honestidad técnica con métricas vale más que prometer código que no corre.

#### ❓ Pregunta típica de alumno
- ***"¿Qué pasa si durante la defensa en vivo falla algo pequeño?"*** → *"Se evalúa tu criterio de diagnóstico: usa inmediatamente **Diagnóstico en 3 Capas** (`get → describe → logs`), explica la causa raíz con evidencia real y no improvises comandos al azar."*

---

## Retos Sin Plantilla para Tus Alumnos (Bloque 2: `S4–S12`)

1. **Reto S4–S5 (Diagnóstico y PSS):** Crea un namespace `reto-ns` con `PSS enforce=restricted`, intenta desplegar `nginx:1.27-alpine`, explica por qué falla, y corrígelo usando `nginxinc/nginx-unprivileged:1.27-alpine` + los 4 campos obligatorios.
2. **Reto S6–S7 (Secreto y Corte 0 caída):** Demuestra `base64 -d` sobre un `Secret`, aplica `10-blue-green.yaml` y realiza el cambio de `blue` a `green` (y vuelta atrás) con `kubectl patch svc`.
3. **Reto S8 (Probe roto):** Cambia el `livenessProbe` de `12-probes-hpa.yaml` a `/404`, documenta el evento en `describe pod` y demuestra por qué el proceso sano cayó en `CrashLoopBackOff`.
4. **Reto S9–S12 (Blindaje + GitOps):** Verifica mínimo privilegio con `kubectl auth can-i`, compara `overlays/dev` vs `overlays/prod` con `kubectl kustomize` + `diff -u`, instala `15-helm-demo-chart` y demuestra `helm rollback` + las 4 pruebas de recuperación.

---

## Pacing Sugerido por Sesión de 3 Horas (Para Impartir)

| Tramo | Duración | Qué haces en clase |
| --- | --- | --- |
| **1. Gancho + Victoria rápida** | `25 min` | Idea en 15s + lámina visual + primera demo corta donde todo funciona. |
| **2. Concepto guiado** | `40 min` | Máximo 3 conceptos nuevos + diagrama en pizarrón + leer YAML comentado. |
| **3. Pausa** | `10 min` | Descanso para asentar conceptos. |
| **4. Lab guiado** | `55 min` | Comandos paso a paso explicando cada flag y mostrando la salida esperada antes de correrlo. |
| **5. Reto sin plantilla** | `30 min` | Reto práctico corto sin copiar/pegar (ej. encontrar una etiqueta rota o reparar un Pod). |
| **6. Cierre + Quiz** | `20 min` | 5 preguntas rápidas + anotar errores reales del día en el acordeón. |

---

## Acordeón de Emergencias en Clase (27 Errores Reales en Vivo)

| Qué dice la pantalla | Por qué pasó | Solución en 30 segundos |
| --- | --- | --- |
| `Permission denied` en `git clone` | WSL abrió en `/mnt/c/Windows/System32`. | `cd ~ && pwd` antes de clonar. |
| `HTTP Basic: Access denied` en GitLab | Metió contraseña web en lugar de token. | Usar **Personal Access Token (PAT)** o SSH. |
| `python: command not found` | OL9 solo trae `python3`. | `sudo ln -s /usr/bin/python3 /usr/local/bin/python`. |
| Cambié `Dockerfile` pero todo sigue igual | Usó imagen vieja cacheada. | `docker build -t ... .` o `docker compose up -d --build`. |
| `Bind for 0.0.0.0:5432 failed` | Puerto ocupado en Windows. | `netstat -ano \| findstr :5432`, cambiar puerto izquierdo. |
| `pods "kube-apiserver-minikube" not found` | El perfil se llama `mi-cluster` o `flota-lab`. | Usar label: `kubectl describe pod -n kube-system -l component=kube-apiserver`. |
| `No resources found in default namespace` | Olvidó el `-n <namespace>`. | Agregar `-n demo-dev` o `-A`. |
| `Forbidden: violates PodSecurity "restricted"` | Usó `nginx` estándar (corre como `root`). | Cambiar a `nginxinc/nginx-unprivileged:1.27-alpine` o agregar `securityContext` no-root. |
| `Forbidden: must specify cpu/memory` | El namespace tiene `ResourceQuota` sin `LimitRange`. | Declarar `resources.requests` o aplicar un `LimitRange`. |
| `Service` existe pero da timeout / 0 endpoints | `labels` del Pod no coinciden con `selector` del Service, o `targetPort` está mal. | Correr `kubectl get endpoints <svc> -n demo-dev` y revisar `labels`/`targetPort`. |
| Pod en `ImagePullBackOff` / `CrashLoopBackOff` | Tag malo, imagen local no cargada (`minikube`) o app tronó. | `get` → `describe` (`Events`) → `logs --previous`. Tras `minikube image load <img:tag>`, corre `rollout restart` para resetear el reloj exponencial (`300s`). |
| `ReplicaSet` en `CURRENT: 0` tras borrar Pods viejos | Tenías Pods previos a `PSS restricted` y los nuevos violan uno de los 4 campos de seguridad. | `kubectl describe rs <nombre> -n demo-dev` y agrega `runAsNonRoot`, `seccompProfile`, `allowPrivilegeEscalation: false`, `drop: ["ALL"]`. |
| `SealedSecret` dice `DATA: 0` o `unchanged` | Había un `Secret` ajeno previo o solo borraste el `Secret` y no el `SealedSecret`. | `kubectl delete sealedsecret <nombre>`, sella con `kubeseal ... && rm secret.yaml` y reaplica. |
| `dial tcp ...:10250: connect: connection refused` | Tras suspender WSL2, el `kubelet` de ese nodo Worker quedó en `NotReady`. | `minikube ssh -p mi-cluster -n <nodo> -- 'sudo systemctl restart kubelet'` y usa `deploy/<nombre>`. |
| `HPA` muestra `TARGETS: <unknown>` y no escala | Falta `resources.requests.cpu` en el contenedor o `metrics-server` está apagado. | Declarar `requests.cpu` y validar `kubectl top pods`. |
| `ServiceMonitor` no manda datos a Grafana (`DROPPED: 3`) | Faltan labels coincidentes, la etiqueta `release` de Prometheus o **`name: http`** en `spec.ports` del `Service`. | `kubectl get svc --show-labels`, nombra el puerto `name: http` y agrega `release`. |
| `kubectl exec` falla con `curl: executable file not found` | Faltó `--` antes del comando remoto y Alpine no trae `curl`. | `kubectl exec <pod> -- wget -qO- http://localhost:8000/healthz`. |
| `hey` sobre `port-forward` no dispara HPA y `p95` sale `<unknown>` | `port-forward` pega a 1 solo Pod (no al `Service`), o falta `prometheus-adapter` para métricas custom. | Cargar directo al `Service` (`NodePort` o Pod interno) y probar HPA CPU primero. |
| `KEDA ScaledObject` rechazado (`admission webhook denied`) | Ya existía otro `HPA` manual vivo en ese Deployment (KEDA crea el suyo). | `kubectl delete hpa <nombre>` antes de aplicar el `ScaledObject`. |
| `curl` a Prometheus devuelve vacío / Loki UI `unexpected IDENTIFIER` | `curl` sin `-sgG` interpreta `{...}` PromQL; Grafana nuevo choca con healthcheck viejo de Loki. | `curl -sgG ... --data-urlencode 'query=...'` y cargar Loki vía `ConfigMap` (`grafana_datasource: "1"`). |
| Nodo `NotReady` (`Too many open files`) o fallo `vpa-up.sh` (`1.8.1`) | Límites `inotify` de WSL2 agotados; `--depth 1` sin tags y `vpa-up.sh` fuera de ruta. | `sudo sysctl -w fs.inotify.max_user_watches=1048576 fs.inotify.max_user_instances=8192` + fetch tag y correr dentro de `vertical-pod-autoscaler`. |
| `audit.log: No such file` en `minikube ssh` | Entraste a un Worker o el clúster arrancó sin flags de auditoría en `apiserver`. | Entra al Control Plane (`minikube ssh`) o busca con `sudo find /var/log -name "audit*"`. |
| `Kyverno` bloquea con `webhook timeout` / rompe `kube-system` | Pods de `kyverno` no están `Ready`; o `Enforce` global afectó sistema sin `exclude`. | Esperar `1/1 Running`, agregar `helm repo add kyverno ...` previo y excluir `kube-system`/`monitoreo`/`kyverno`/`keda` en la política. |
| Promtail en Loki tira `lookup logs: i/o timeout` (logs vacíos) | `loki-stack` apunta por defecto a `http://logs:3100` en lugar del Service real `logs-loki:3100`. | Definir `clients: [{url: http://logs-loki:3100/loki/api/v1/push}]` en `values`, hacer `helm upgrade` y reiniciar `ds/logs-promtail`. |
| Gate secretos da falsos positivos o falla por `secret.yaml` local | Faltó `dependencies: []` en CI (escaneó `.tar`/reportes) o olvidó `secret.yaml`/`.pem` en `git add`. | Limpiar temporales con `git status -s` antes del commit y agregar `dependencies: []` en el job `secretos_scan`. |
| `helm install` crea 0 objetos o `--set replicaCount` no escala | Falta carpeta `templates/` en el Chart o `values.yaml` nombra la variable distinto (ej. `replicas`). | Revisar `templates/` con `helm lint` + `helm template` e inspeccionar claves reales con `helm show values`. |
| Kustomize falla (`Deployment.spec.selector: field is immutable`) | Dos *overlays* (`dev`/`prod`) comparten el mismo `namespace` usando `includeSelectors: true`. | Separar cada ambiente en su **propio `namespace`** (`demo-dev` vs `demo-prod`) o fijar `includeSelectors: false`. |
