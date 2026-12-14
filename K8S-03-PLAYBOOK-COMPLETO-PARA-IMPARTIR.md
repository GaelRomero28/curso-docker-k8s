# K8s 03 — Playbook Completo para Impartir Kubernetes (Lecciones 9 a 20)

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
- **Resumen previo de Sesión 6 (`ConfigMap`/`Secret`/`kubeseal`, `Rollbacks`, `Ingress`/`TLS`, `Longhorn`, `NetworkPolicy`):** Ver [`K8S-06-GUIA-PREVIA-SESION-6.md`](./K8S-06-GUIA-PREVIA-SESION-6.md) y manifiestos `07`–`08` en [`./practicas/02-kubernetes/`](./practicas/02-kubernetes/).

---

## Mapa Narrativo del Bloque 2 (Lecciones 9 a 20)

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
    L18 --> L19["19. Probes y Rollbacks"]
    L19 --> L20["20. PV, PVC y StorageClass"]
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
- Muestra la lámina [`./assets/04-workloads-y-diagnostico-k8s.jpg`](./assets/04-workloads-y-diagnostico-k8s.jpg).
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
- **`requests` vs `limits`:** `requests` = mínimo garantizado para el `scheduler`; `limits` = techo máximo (si pasas CPU se frena; si pasas RAM muere con **`OOMKilled` / 137**).
- **`ResourceQuota` vs `LimitRange`:** Quota = presupuesto total del departamento (y obliga a que todo Pod declare `requests`); LimitRange = regla automática por Pod que pone defaults si olvidaste declarar recursos.
- **`CoreDNS`:** Mismo namespace → `http://demo-api`; otro namespace → `http://demo-api.demo-dev`. (Aclara que **Namespace NO bloquea tráfico de red**; para eso existe `NetworkPolicy`).

#### 💻 Demo en vivo (Usando `00-namespaces-cuotas.yaml`)
```bash
kubectl apply -f 00-namespaces-cuotas.yaml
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

# 3. Aplicar y revisar PDB (usando 02-pdb.yaml)
kubectl apply -f 02-pdb.yaml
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

#### 💻 Demo en vivo (Usando `03-workloads.yaml`)
```bash
kubectl apply -f 03-workloads.yaml
kubectl get sts,ds,cronjob,pods,pvc -n demo-dev -o wide

# Disparar un Job manual desde el CronJob sin esperar el reloj
kubectl create job --from=cronjob/demo-reporte prueba-manual -n demo-dev
kubectl logs -n demo-dev -l job-name=prueba-manual

# Limpiar (notando que los PVCs del StatefulSet sobreviven hasta borrarlos aparte)
kubectl delete job prueba-manual -n demo-dev
kubectl delete -f 03-workloads.yaml
kubectl delete pvc -n demo-dev -l app=demo-db
```

---

## Parte III — Puente al Siguiente Bloque del Curso (Lecciones 17 a 20 · `S6–S8`)

Estas 4 lecciones completan los huecos que quedaron abiertos en `S4` y `S5` (donde ya usaban `ingress`, `metallb`, `.env` y `PVC` sin haberlos visto a fondo).

### Lección 17 — `ConfigMap` y `Secret` (Adiós datos fijos en el código o YAML)

#### 🎯 Idea clave en 15 segundos
> "`ConfigMap` y `Secret` reemplazan al archivo `.env` de Docker Compose para no meter URLs ni contraseñas dentro de tu imagen."

#### 🗣️ Qué explicar
- **Diferencia:** `ConfigMap` = configuración normal (`APP_ENV=prod`, `DB_HOST=db`). `Secret` = credenciales/tokens (`DB_PASSWORD`).
- **Mito peligroso:** *"El `Secret` de Kubernetes está cifrado"* → **FALSO.** Por defecto solo viene codificado en **Base64** (cualquiera corre `base64 -d` y lo lee). Por eso en Git jamás subes un `Secret` plano; ahí entra **`kubeseal` (`SealedSecret`)** en el Bloque 3.

#### 💻 Demo en vivo (Usando `04-configmap-secret.yaml`)
```bash
kubectl apply -f 04-configmap-secret.yaml
kubectl get cm,secret -n demo-dev
# Mostrar cómo cualquiera decodifica un Secret normal:
kubectl get secret demo-secreto -n demo-dev -o jsonpath='{.data.DB_PASS}' | base64 -d; echo
```

---

### Lección 18 — Cómo Entra Tráfico Real (`ClusterIP` vs `NodePort` vs `LoadBalancer/MetalLB` vs `Ingress`)

#### 🎯 Idea clave en 15 segundos
> "En la Lección 10 encendimos `metallb` e `ingress` y te preguntaste para qué eran. Aquí conectamos todo: cómo pasa un usuario real desde su navegador hasta tu Pod."

#### 🗣️ Qué explicar (Los 4 escalones de acceso)
1. **`ClusterIP` (default):** IP solo visible **dentro** del clúster (ej. para que tu API hable con Postgres; nadie entra desde internet).
2. **`NodePort`:** Abre un puerto alto (`30000–32767`) en todos los nodos. Útil para pruebas rápidas, feo para usuarios reales (`http://192.168.1.50:31200`).
3. **`LoadBalancer` (+ `MetalLB`):** En AWS/Azure te da una IP pública; en nuestro clúster local, **MetalLB** le regala una IP dedicada.
4. **`Ingress` (NGINX Ingress Controller):** Un único recepcionista HTTP/HTTPS que lee el dominio y ruta (`/api` → `svc-api`, `/` → `svc-web`) sin gastar una IP pública por cada microservicio.

#### 💻 Demo en vivo (Usando `05-ingress.yaml`)
```bash
kubectl apply -f 05-ingress.yaml
kubectl get ingress -n demo-dev
# Probar simulando el dominio con header Host hacia la IP de minikube
curl -H "Host: demo.local" http://$(minikube ip -p mi-cluster)/
```

---

### Lección 19 — Cero Caídas Reales (`Readiness` vs `Liveness` Probes + `Rollback`)

#### 🎯 Idea clave en 15 segundos
> "Que un contenedor diga `Running` no significa que tu app ya pueda responder usuarios. Las **Probes** son el equivalente evolucionado del `HEALTHCHECK` de Docker."

#### 🗣️ Qué explicar
- **`startupProbe`:** Para apps lentas que tardan 30s en arrancar; evita que Kubernetes las mate antes de tiempo.
- **`readinessProbe`:** *"¿Ya estás listo para recibir tráfico?"*. Si falla, el `Service` te saca de la rotación temporalmente **sin matar el Pod**.
- **`livenessProbe`:** *"¿Sigues vivo o te quedaste trabado?"*. Si falla, `kubelet` **reinicia el contenedor**.
- **Actualización y marcha atrás (`RollingUpdate` + `Rollback`):** Si despliegas `v2` rota, `readinessProbe` detiene el despliegue antes de tumbar toda tu app, y regresas en 1 comando con `kubectl rollout undo`.

#### 💻 Demo en vivo
```bash
kubectl rollout status deployment/demo-api -n demo-dev
kubectl rollout history deployment/demo-api -n demo-dev
# Simular actualización de imagen y rollback:
kubectl set image deployment/demo-api nginx=nginxinc/nginx-unprivileged:1.27.3-alpine -n demo-dev
kubectl rollout undo deployment/demo-api -n demo-dev
```

---

### Lección 20 — Persistencia Real (`PV`, `PVC` y `StorageClass`)

#### 🎯 Idea clave en 15 segundos
> "Un **`PVC`** es el ticket con el que tu Pod pide un disco; **`StorageClass`** es la fábrica automática que crea ese disco (**`PV`**) sin que tengas que pedirlo a mano cada vez."

#### 🗣️ Qué explicar
- Conecta con Docker (`S3`): en Docker creabas `volumes: pgdata`. En Kubernetes:
  - **`PersistentVolume (PV)`:** El disco físico/virtual real disponible en la infraestructura.
  - **`PersistentVolumeClaim (PVC)`:** La solicitud del desarrollador (*"necesito 1Gi de disco ReadWriteOnce"*).
  - **`StorageClass`:** El aprovisionador automático (en `minikube` viene `standard`, en on-premise real suele ser **Longhorn** o NFS).
- **Por qué en `StatefulSet` sobrevivieron los `PVC`:** Al borrar un `Deployment` o `StatefulSet`, Kubernetes protege tus datos dejando intacto el `PVC` hasta que tú lo borres conscientemente (`kubectl delete pvc`).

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

## Acordeón de Emergencias en Clase (11 Errores Reales en Vivo)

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
| Pod en `ImagePullBackOff` / `CrashLoopBackOff` | Tag malo, imagen local no cargada o app tronó. | `get` → `describe` (`Events`) → `logs --previous` (o `minikube image load <img:tag> -p mi-cluster`). |
