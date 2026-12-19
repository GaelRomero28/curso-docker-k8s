# Glosario Vivo: Docker y Kubernetes desde Cero

> **Cómo usar este archivo:** Consúltalo cada vez que aparezca una palabra en inglés o una sigla rara en clase. Está agrupado por bloque y explicado en español simple.

---

## Bloque 1 — Contenedores y Docker

| Término | Qué significa en español simple | Ejemplo / Dónde aparece |
| --- | --- | --- |
| **Contenedor** | Proceso normal de Linux aislado (cree tener su propio disco, red y usuarios), mucho más ligero que una Máquina Virtual. | `docker run alpine` |
| **Imagen** | Plantilla congelada de solo lectura con todo lo necesario para arrancar una app (sistema mínimo + librerías + tu código). | `python:3.12-alpine`, `demo-segura:v1` |
| **Capa (Layer)** | Cada instrucción (`FROM`, `RUN`, `COPY`) agrega una capa de solo lectura apilada. Se cachean para acelerar builds. | `docker history demo-segura:v1` |
| **Copy-on-Write (CoW)** | Al arrancar un contenedor, Docker pone 1 sola capa escribible arriba de las capas congeladas. Si borras el contenedor (`rm`), solo se borra esa capa. | `docker diff <contenedor>` |
| **Namespaces (Linux)** | Lentes de aislamiento: controlan **qué puede ver** un contenedor (`pid` procesos, `net` red, `mnt` archivos, `uts` hostname, `user` usuarios). | `docker top` |
| **Cgroups (Linux)** | Presupuesto de recursos: limitan **cuánta RAM, CPU y disco puede gastar** un contenedor. | `--memory="64m" --cpus="0.5"` |
| **OOMKilled (Exit 137)** | *Out Of Memory Killed*: el kernel mató tu contenedor porque rebasó su límite máximo de RAM. | `limits.memory` |
| **Daemon (`dockerd`)** | Programa que corre en segundo plano atendiendo peticiones. | `sudo systemctl status docker` |
| **`containerd` y `shim`** | Motor estándar que gestiona el ciclo de vida del contenedor; el `shim` cuida logs/exit code por cada contenedor. | `ps -ef \| grep containerd` |
| **`runC` (OCI)** | Herramienta relámpago que crea los `namespaces`/`cgroups`, arranca el proceso y sale al instante. | Estándar OCI |
| **Dockerfile** | Receta paso a paso en texto plano para construir **una** imagen (`docker build`). | `app/Dockerfile` |
| **`.dockerignore`** | Lista de archivos que NO quieres enviar al build (`.git`, `.env`, `.venv`) para acelerar y evitar filtrar secretos. | Junto al `Dockerfile` |
| **Multi-stage Build** | `Dockerfile` con 2+ `FROM`: la primera etapa compila con herramientas pesadas y la última copia solo el resultado final limpio. | `FROM ... AS builder` |
| **Registry** | Almacén remoto de imágenes (como GitHub pero para imágenes Docker: Docker Hub, Harbor, GitLab Registry o AWS ECR). | `docker push ...` |
| **Tag** | Etiqueta de versión de una imagen (`:v1`, `:3.20`). Evita `:latest` en producción porque cambia sin avisar. | `demo-segura:v1` |
| **UID / GID** | Número identificador de usuario y grupo en Linux. `0` es `root` (administrador); `10001` es un usuario sin privilegios. | `USER 10001` |
| **CVE** | Código oficial de una vulnerabilidad pública conocida en un software. | `CVE-2024-...` |
| **Gate de seguridad** | Candado automático: si falla (`--exit-code 1`), bloquea que una imagen vulnerable o con secretos avance a producción. | `trivy image --exit-code 1` |
| **Healthcheck** | Prueba automática que verifica si tu app realmente responde (ej. `/healthz`), no solo si el proceso sigue vivo. | `STATUS: (healthy)` |
| **Volume (Named Volume)** | Carpeta persistente administrada por Docker fuera del contenedor: sobrevive si borras el contenedor. | `-v pgdata:/var/lib/...` |
| **Bind Mount** | Conecta una carpeta real de tu PC dentro del contenedor (útil en desarrollo, no en producción). | `-v ./src:/app` |
| **Docker Compose** | Herramienta para levantar y conectar **varios** contenedores juntos desde un solo YAML (`compose.yaml`). | `docker compose up -d` |
| **`Floci`** *(opcional)* | Emulador local de servicios cloud (AWS/Azure/GCP/OCI) usado en algunos laboratorios para practicar registros/servicios sin nube real (no es parte de Docker ni K8s). | `floci aws start` |
| **`Kompose`** | Traductor que convierte un `compose.yaml` en YAML iniciales de Kubernetes (útil como punto de partida educativo). | `kompose convert` |

---

## Bloque 2 — Kubernetes (K8s)

| Término | Qué significa en español simple | Ejemplo / Dónde aparece |
| --- | --- | --- |
| **Clúster** | Conjunto de servidores (**Nodos**) trabajando coordinados como un solo sistema. | `minikube start --nodes 3` |
| **Control Plane** | Los componentes "cerebro" del clúster que deciden, guardan estado y vigilan. | `kube-system` |
| **Worker Node** | Los servidores "obreros" donde corren realmente tus aplicaciones (Pods). | `kubectl get nodes` |
| **`kube-apiserver`** | Única puerta de entrada de Kubernetes (puerto `6443`). Todo pasa por aquí. | `kubectl` habla con él |
| **`etcd`** | Base de datos clave-valor donde vive toda la memoria oficial del clúster. | `Static Pod` en Control Plane |
| **Quórum (Raft)** | Mayoría mínima (`N/2 + 1`) que necesita `etcd` para seguir tomando decisiones sin dividirse. Exige número impar de nodos (`3`, `5`). | `3` nodos toleran `1` caída |
| **`kube-scheduler`** | El "acomodador": busca Pods en `Pending` y decide en qué Worker tienen espacio (CPU/RAM). | Si muere, Pods nuevos quedan `Pending` |
| **`kube-controller-manager`** | El supervisor en bucle infinito: compara *"lo que pediste"* vs *"lo que hay"* y corrige diferencias. | Recrea Pods borrados |
| **`kubelet`** | Agente instalado en cada nodo que obedece al `apiserver` y vigila sus Pods locales. | Corre en cada nodo |
| **`kube-proxy`** | Configura las reglas de red de cada nodo para que los `Services` encuentren a los Pods. | Enrutamiento interno |
| **CNI (`Calico` / `Cilium` / `Flannel`)** | Plugin de red (corre como `DaemonSet` en cada nodo) que asigna IPs a los Pods y crea túneles (VXLAN/BGP) para que Pods en servidores distintos hablen entre sí. | `kubectl get pods -n kube-system` |
| **VIP (`HAProxy + Keepalived` / `kube-vip`)** | IP virtual flotante delante de los 3 Control Planes (`:6443`): si cae un servidor maestro, la IP salta automáticamente a otro sano. | `--control-plane-endpoint` |
| **Pod** | Unidad mínima de K8s: cápsula con IP temporal que envuelve a 1 (o más) contenedores. Es desechable. | `kubectl get pods` |
| **ReplicaSet** | Vigila que siempre existan exactamente `N` copias iguales de un Pod vivas. | Creado por el `Deployment` |
| **Deployment** | Objeto estándar para apps sin estado (APIs): maneja versiones, *rolling updates* y *rollbacks*. | `kind: Deployment` |
| **StatefulSet** | Como `Deployment`, pero para apps con estado (bases de datos): nombres fijos (`db-0`, `db-1`) y un disco (`PVC`) propio por réplica. | `kind: StatefulSet` |
| **DaemonSet** | Pone automáticamente **1 Pod en cada nodo** del clúster (agentes de monitoreo, logs o red). | `kind: DaemonSet` |
| **Job / CronJob** | `Job` corre una tarea hasta terminar (`Completed`); `CronJob` la programa por horario. | `kind: CronJob` |
| **Service** | Da **IP y nombre DNS fijos** delante de un grupo de Pods cuyas IPs cambian al recrearse. | `http://api:8000` |
| **Labels y Selector** | Etiquetas (`app: mi-api`) en los Pods y filtros (`matchLabels`) en `Deployment`/`Service` para emparejarlos. | Pegamento de K8s |
| **Namespace** | División lógica del clúster por área o entorno (`dev`, `qa`, `prod`). Por sí solo no bloquea tráfico de red. | `-n demo-dev` |
| **PVC (`PersistentVolumeClaim`)** | Solicitud de disco persistente en Kubernetes (equivalente al volumen de Docker). | `kind: PersistentVolumeClaim` |
| **`requests` vs `limits`** | `requests` = mínimo garantizado para agendar el Pod; `limits` = techo máximo antes de frenar CPU o matar RAM (`OOMKilled`). | `cpu: 50m`, `memory: 64Mi` |
| **`ResourceQuota`** | Presupuesto máximo total de CPU, RAM y cantidad de objetos permitido dentro de un Namespace. | `kubectl describe quota` |
| **`LimitRange`** | Valores por defecto y topes individuales por cada Pod/Contenedor dentro de un Namespace. | `kubectl describe limitrange` |
| **PSS (`Pod Security Standards`)** | Reglas de seguridad aplicadas en la puerta del Namespace (`privileged`, `baseline`, **`restricted`** que prohíbe `root`). | `enforce=restricted` |
| **PDB (`PodDisruptionBudget`)** | Garantiza un mínimo de réplicas vivas durante mantenimientos planeados (`kubectl drain`). | `minAvailable: 1` |
| **Idempotente** | Operación que puedes ejecutar 1 o 10 veces seguidas y deja el mismo resultado sin fallar. | `kubectl apply -f` |
| **`ImagePullBackOff`** | K8s no pudo descargar la imagen del contenedor (nombre mal escrito, tag inexistente o falta login). | `kubectl describe pod` |
| **`CrashLoopBackOff`** | El contenedor arrancó, falló y salió con error; K8s lo reinicia esperando cada vez más tiempo. | `kubectl logs <pod> --previous` |
| **`Pending`** | El Pod fue aceptado pero ningún nodo lo puede correr aún (falta CPU/RAM o falta `scheduler`). | `kubectl describe pod` |
| **Probes (`startup` / `liveness` / `readiness`)** | Controles de salud: `startup` da margen al arranque; `liveness` reinicia el Pod si falla; `readiness` solo lo saca temporalmente del `Service`. | `kubectl describe pod` |
| **`HPA` / `VPA` / `KEDA`** | Autoescalado: `HPA` cambia **réplicas** por CPU o p95; `VPA` recomienda/ajusta **`requests`/`limits`**; `KEDA` escala por **eventos** (incluso a `0`). | `kubectl get hpa,vpa,scaledobject` |
| **Las 3 Señales (`Prometheus` / `Loki` / `Tempo`)** | Observabilidad completa: **Métricas** (QUÉ/cuándo), **Logs** (POR QUÉ) y **Trazas** (DÓNDE se atoró la petición). | Grafana `:3000` |
| **`ServiceMonitor`** | Objeto de Prometheus Operator que descubre qué Pods raspar en `/metrics`; exige `labels` coincidentes y puerto nombrado (`name: http`) en el `Service`. | `ACTIVE` vs `DROPPED` |
| **`Promtail` (+ PII masking)** | Agente que lee logs de los nodos y puede enmascarar datos sensibles (tarjetas, correos, CURP) antes de mandarlos a Loki. | `loki-stack` |
| **`Sidecar` (`grafana_datasource` / `dashboard`)** | `ConfigMap` con etiqueta especial que Grafana detecta automático al arrancar sin tener que configurar datasources/dashboards a mano. | `grafana_datasource: "1"` |
| **`Admission Webhook`** | Guardia que valida o bloquea un `kubectl apply` antes de entrar a `etcd` (ej. KEDA rechazando doble HPA; anticipo de S9). | `denied the request` |
| **`RBAC` (`ServiceAccount`, `Role`, `RoleBinding`)** | Control de acceso por mínimo privilegio: `ServiceAccount` = quién eres, `Role` = qué verbos/recursos puedes usar en un Namespace (`ClusterRole` en todo el clúster), `RoleBinding` = unión de ambos. | `kubectl auth can-i` |
| **Auditoría (`audit.log`)** | Bitácora JSON del `kube-apiserver` que registra quién hizo qué, sobre qué recurso y si pasó o falló. | `/var/log/kubernetes/audit/` |
| **`Kyverno` (`Audit` vs `Enforce`)** | Motor de políticas declarativas de admission en YAML: `Validate` rechaza (`Enforce`) o reporta (`Audit`), y `Mutate` corrige automáticamente. | `kubectl get clusterpolicy` |
| **`verifyImages` (`cosign`)** | Regla de Kyverno que exige que toda imagen desplegada tenga firma criptográfica válida creada por tu pipeline (`S10 → S9`). | `cosign verify` |
| **`SBOM` (`sbom.cdx.json` / `Syft`)** | *Software Bill of Materials*: inventario completo en formato CycloneDX de paquetes OS y dependencias de una imagen para detectar nuevas CVEs en segundos. | `anchore/syft -o cyclonedx-json` |
| **Secret Detection (`dependencies: []`)** | En pipelines GitLab CI, vaciar `dependencies` en el job de secretos evita descargar `.tar` o reportes con hashes largos que provocan falsos positivos. | `dependencies: []` |
| **`Helm` (`Chart` / `Release`)** | Gestor de paquetes K8s basado en plantillas Go (`Chart.yaml` + `templates/` + `values.yaml`) con historial (`helm history`) y vuelta atrás (`helm rollback`). | `helm upgrade` / `helm lint` |
| **`Kustomize` (`base` / `overlays`)** | Personalizador nativo dentro de `kubectl` (`apply -k` / `diff -k`) que aplica parches YAML limpios por entorno sin llaves de plantilla `{{ }}`. | `kubectl kustomize overlays/dev` |
| **Selector Inmutable (K8s)** | En `Deployment`, `spec.selector.matchLabels` no puede cambiarse tras crearse: usar `includeSelectors: true` en dos entornos bajo el mismo namespace produce colisión. | Separar `namespace` por overlay |
| **`GitOps`** | Modelo operativo donde Git es la única fuente de verdad: ningún humano edita el clúster a mano (`kubectl edit`); todo cambio pasa por commit/MR y revertir es `git revert HEAD`. | GitLab Agent / ArgoCD / Flux |
| **`SLO` y Error Budget** | Meta medible de disponibilidad (ej. `99.9%` = **`43.2 min/mes`** de margen de fallo) que decide si puedes desplegar o debes estabilizar. | `30*24*60*0.001` |
