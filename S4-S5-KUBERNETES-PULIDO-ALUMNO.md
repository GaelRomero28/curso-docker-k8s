# Bloque 2 Pulido (S4–S5) — Kubernetes desde Cero para Principiantes

> **Requisitos previos:** Haber completado [`S1-S3-DOCKER-PULIDO-ALUMNO.md`](./S1-S3-DOCKER-PULIDO-ALUMNO.md) y tener claro qué es una imagen, un contenedor, un puerto y un volumen. Ten a mano [`CHEATSHEET-COMANDOS-ALUMNO.md`](./CHEATSHEET-COMANDOS-ALUMNO.md).

![Mapa de Herramientas del Curso por Etapas](./assets/01-mapa-herramientas-curso.jpg)

---

## S4 Pulido — Por qué existe Kubernetes, Arquitectura y Diagnóstico en 3 Capas

### 1. El salto mental: de `Docker Compose` a `Kubernetes`
- **`Docker Compose`** maneja varios contenedores en **1 sola computadora**. Si esa máquina se queda sin RAM o se apaga, tu sistema entero cae.
- **`Kubernetes (K8s)`** coordina **varios servidores (Nodos)** como si fueran uno solo:
  - Si un contenedor falla → lo reinicia.
  - Si un servidor muere → mueve tus contenedores a otro servidor sano.
  - Si falta capacidad → crea más réplicas y reparte el tráfico.

### 2. Tabla traductora Docker → Kubernetes

![Puente Visual de Docker Compose a Kubernetes](./assets/03-puente-docker-a-kubernetes.jpg)
| Lo que ya sabes en Docker | Su equivalente en Kubernetes | Para qué sirve |
| --- | --- | --- |
| Contenedor (`docker run`) | **`Pod`** | Cápsula mínima con IP temporal que envuelve tu contenedor. |
| Servicio en `compose.yaml` | **`Deployment` + `ReplicaSet`** | Mantiene `N` réplicas vivas y actualiza de `v1` a `v2` sin caída. |
| Nombre DNS interno (`api:8000`) | **`Service`** | Te da IP y nombre DNS fijos aunque los Pods mueran y cambien de IP. |
| Volumen (`pgdata`) | **`PersistentVolumeClaim (PVC)`** | Disco persistente separado del ciclo de vida del Pod. |
| Proyecto separado | **`Namespace`** | Carpetas lógicas para dividir el clúster (`dev`, `qa`, `prod`). |

---

### 3. Anatomía del Clúster (Control Plane vs. Workers)

![La Película Paso a Paso de kubectl apply](./assets/02-pelicula-kubectl-apply.jpg)

```mermaid
flowchart TD
    KCTL["kubectl (tu terminal)"] -->|"HTTPS :6443"| API["kube-apiserver (Ventanilla única)"]
    API <--> ETCD[("etcd (Memoria oficial)")]
    API <--> SCH["kube-scheduler (Acomodador)"]
    API <--> CTRL["kube-controller-manager (Supervisor)"]
    API --> KLET["kubelet (Agente del Worker)"]
    KLET --> RT["containerd"]
    RT --> POD["Pod"]
```

- **Control Plane ("el cerebro", vive en el namespace `kube-system`):**
  - `kube-apiserver`: única puerta de entrada (`6443`).
  - `etcd`: memoria oficial (si no está en `etcd`, no existe). Por consenso Raft exige nodos **impares** para tolerar caídas (`3` nodos toleran `1` caída).
  - `kube-scheduler`: toma Pods en `Pending` y decide en qué nodo caben.
  - `kube-controller-manager`: bucle infinito que iguala *estado deseado* = *estado actual*.
- **Workers ("los obreros"):** `kubelet` (recibe órdenes), `containerd` (corre contenedores) y `kube-proxy` (enrutamiento de `Services`).

---

### 4. Comandos clave de S4 (usando tu script transparente del repo)

Primero inspecciona el script de aprovisionamiento antes de ejecutarlo (`less practicas/00-entorno/crear-cluster.sh`) y levanta tu clúster local de 3 nodos (`bash practicas/00-entorno/crear-cluster.sh mi-cluster`):

```bash
# 1. Confirmar nodos y componentes del Control Plane
kubectl config current-context
kubectl get nodes -o wide
kubectl get pods -n kube-system

# 2. Inspeccionar el apiserver usando etiqueta (funciona sin importar el nombre del perfil)
kubectl describe pod -n kube-system -l component=kube-apiserver | head -30
kubectl get --raw='/readyz?verbose' | head -8

# 3. Experimento del Scheduler (verás qué pasa si muere)
kubectl -n kube-system delete pod -l component=kube-scheduler
kubectl run experimento --image=nginxinc/nginx-unprivileged:1.27-alpine -n demo-dev
kubectl get pods -n demo-dev | grep experimento     # Estado esperado: Pending
# Espera ~60-90 s a que kubelet reviva el Static Pod desde /etc/kubernetes/manifests/
sleep 90 && kubectl get pods -n kube-system | grep scheduler
kubectl get pods -n demo-dev | grep experimento     # Ahora pasa a Running
kubectl delete pod experimento -n demo-dev
```

> **Por qué usamos `-l component=kube-apiserver`:** Cuando el perfil de `minikube` se llama `mi-cluster`, el Pod se llama `kube-apiserver-mi-cluster` (y no `kube-apiserver-minikube`). Filtrar por etiqueta (`-l`) funciona en cualquier clúster.

---

### 5. Diagnóstico en 3 capas (tu receta para cualquier Pod roto)

![Workloads y Acordeón de Diagnóstico en 3 Capas](./assets/04-workloads-y-diagnostico-k8s.jpg)

Nunca adivines al azar; sigue siempre este orden:

```bash
# Capa 1 — ¿Qué objetos existen y en qué estado está el Pod?
kubectl get deploy,rs,pod -n <tu-namespace> -o wide

# Capa 2 — ¿Qué dijo Kubernetes al intentar crearlo o arrancarlo? (Lee "Events:" al final)
kubectl describe pod <nombre-pod> -n <tu-namespace> | tail -25

# Capa 3 — ¿Qué imprimió tu aplicación justo antes de fallar?
kubectl logs <nombre-pod> -n <tu-namespace>
kubectl logs <nombre-pod> -n <tu-namespace> --previous
```

#### Guía rápida de los 5 estados más comunes en principiantes
| Estado en `kubectl get pods` | Significado simple | Dónde miras primero |
| --- | --- | --- |
| **`Pending`** | Ningún nodo pudo correrlo aún (falta CPU/RAM o falta scheduler). | `describe pod` → `Events` |
| **`ErrImagePull` / `ImagePullBackOff`** | No pudo bajar la imagen (tag mal escrito, repo privado sin credencial). | `describe pod` → `Events` |
| **`CrashLoopBackOff`** | El contenedor arrancó pero tu app tronó y salió con error; K8s lo reinicia en bucle. | `logs <pod> --previous` |
| **`OOMKilled` (Exit `137`)** | Tu contenedor gastó más RAM que su `limit` y Linux lo mató. | `describe pod` → `Last State` |
| **`Forbidden` (al hacer `apply`)** | El `apiserver` lo rechazó en la puerta (faltan `requests` por `ResourceQuota`, o viola `PSS restricted`). | El mensaje inmediato de `kubectl apply` |

---

## S5 Pulido — Namespaces, Cuotas, Seguridad (`PSS`) y Workloads

### 1. Cómo leer un YAML de Kubernetes sin memorizarlo

![Anatomía Visual de un YAML de Kubernetes: Deployment, Service y PSS](./assets/19-anatomia-yaml-k8s-labels-pss.jpg)

Todo manifiesto tiene 4 bloques (`apiVersion`, `kind`, `metadata`, `spec`), y puedes generar la plantilla sin escribirla a mano:

```bash
kubectl create deployment mi-api --image=nginxinc/nginx-unprivileged:1.27-alpine --dry-run=client -o yaml > deploy.yaml
```

**El pegamento invisible (`labels` + `selector`):**
- En el Pod defines `metadata.labels` (ej. `app: demo-api`).
- En el `Deployment`, `Service` y `PDB` defines `spec.selector.matchLabels` (ej. `app: demo-api`).
- Si te equivocas en una sola letra, **YAML no marca error de sintaxis**, pero tu `Service` quedará apuntando a **0 Pods**.

---

### 2. `ResourceQuota`, `LimitRange`, `requests` y `limits`

![Gobernanza S5: requests vs limits, LimitRange, ResourceQuota y PSS restricted](./assets/12-gobernanza-s5-requests-limits-quota-pss.jpg)

- **Unidades:**
  - CPU: `1000m = 1 vCPU` (`50m` = 5% de un núcleo).
  - RAM: `Mi` = Mebibytes (`128Mi` ≈ 134 MB), `Gi` = Gibibytes.
- **`requests` vs `limits`:**
  - `requests`: lo mínimo garantizado (sirve para que el `scheduler` elija un nodo donde sí quepa).
  - `limits`: el techo máximo (si pasas CPU, se frena con *throttling*; si pasas RAM, el kernel mata el proceso con **`OOMKilled` / Exit 137**).
- **`ResourceQuota` vs `LimitRange`:**
  - `ResourceQuota`: **presupuesto total acumulado del Namespace** (`Used` vs `Hard`, exige que todo Pod nuevo traiga `requests`).
  - `LimitRange`: **regla individual por Pod/Contenedor** (asigna valores *default* si alguien olvidó declararlos y fija topes `Min`/`Max` individuales).
- **Regla clave ("No retroactivo"):** `ResourceQuota`, `LimitRange` y `PSS restricted` **no matan Pods viejos** ya corriendo. Si borras esos Pods viejos para que se recreen y el `ReplicaSet` se queda en `CURRENT: 0`, corre `kubectl describe rs` para ver si faltó alguno de los **4 campos obligatorios de `PSS restricted`** (`runAsNonRoot: true`, `seccompProfile: RuntimeDefault`, `allowPrivilegeEscalation: false`, `capabilities.drop: ["ALL"]`).

---

### 3. Trampa importante de S5: `PSS restricted` vs `nginx` estándar

En S5 proteges el namespace `demo-dev` con **Pod Security Standards (`enforce=restricted`)**, que **prohíbe contenedores corriendo como `root` (`UID 0`)**.

- **Cuidado:** La imagen clásica `nginx` (o `nginx:1.27-alpine`) arranca como `root` para abrir el puerto `80`.
- Si `enforce=restricted` **ya está activo** en `demo-dev`, correr `kubectl create deployment api --image=nginx ...` **fallará con `Forbidden`** (por eso en pruebas reales con `PSS restricted` usa una imagen no-root como `nginxinc/nginx-unprivileged:1.27-alpine` o tu propia `demo-segura:v1` con `USER 10001`).

```bash
# Prueba segura cuando enforce=restricted ya está activo en demo-dev:
kubectl apply -f practicas/02-kubernetes/00-namespaces-cuotas.yaml
kubectl apply -f practicas/02-kubernetes/01-deployment-service.yaml
kubectl get deploy,pod,svc -n demo-dev
```

---

### 4. Cómo elegir el Workload correcto

```mermaid
flowchart TD
    Q1{"¿La tarea termina sola?"} -->|"Una vez"| JOB["Job (migración BD)"]
    Q1 -->|"Por horario"| CRON["CronJob (reporte nocturno)"]
    Q1 -->|"Corre continuo"| Q2{"¿1 copia por cada servidor?"}
    Q2 -->|"Sí"| DS["DaemonSet (logs / monitoreo)"]
    Q2 -->|"No"| Q3{"¿Necesita nombre/disco fijo por réplica?"}
    Q3 -->|"Sí (BD)"| STS["StatefulSet (db-0, db-1 + PVC propio)"]
    Q3 -->|"No (API)"| DEP["Deployment (Pods clonables)"]
```

---

## Tu Turno (Retos sin copiar y pegar)

1. **Reto S4:** Genera con `--dry-run=client -o yaml` un archivo `reto-web.yaml` para un `Deployment` llamado `portal` con 2 réplicas usando `nginxinc/nginx-unprivileged:1.27-alpine`, aplícalo en un namespace nuevo `reto-ns`, borra uno de los dos Pods a mano y verifica que Kubernetes crea otro automáticamente.
2. **Reto S4 (Troubleshooting):** Cambia la imagen en `reto-web.yaml` a un tag inexistente (`:no-existe`), reaplica y recorre las 3 capas (`get`, `describe`, `logs`) anotando el evento exacto que explica por qué falló. Luego revierte el cambio y verifica `2/2 Running`.
3. **Reto S5:** Crea un `Namespace` `reto-pss` con etiqueta `pod-security.kubernetes.io/enforce=restricted` y comprueba qué pasa al intentar lanzar un Pod con `runAsUser: 0` vs un Pod con `runAsNonRoot: true` y `runAsUser: 10001`.

---

## Checkpoint Rápido (5 preguntas de comprobación)

1. **¿Qué componente del Control Plane es la "memoria oficial" del clúster y por qué pide un número impar de nodos en alta disponibilidad?**
2. **Si un `Service` existe y tus Pods están `Running`, pero el tráfico no llega a los Pods, ¿qué campo debes revisar primero en ambos YAML?**
3. **Tu Pod está en `CrashLoopBackOff`: ¿qué comando te muestra exactamente el último error impreso por tu app antes de morir?**
4. **Si un contenedor rebasa su `limits.cpu` vs si rebasa su `limits.memory`, ¿qué ocurre en cada caso?**
5. **¿Por qué una base de datos suele usar `StatefulSet` en lugar de `Deployment`?**

<details>
<summary>Ver respuestas explicadas</summary>

1. **`etcd`**. Usa consenso Raft (`N/2 + 1`): con 2 nodos si cae 1 no hay mayoría (`1/2`), mientras con **3 nodos** puedes perder **1** y conservar quórum (`2/3`).
2. **`metadata.labels` en la plantilla del Pod y `spec.selector` en el `Service`** (deben coincidir letra por letra) — además de verificar que `targetPort` coincida con el puerto real donde escucha el contenedor.
3. `kubectl logs <nombre-del-pod> -n <namespace> --previous`.
4. Si rebasa **CPU**, Kubernetes lo frena (*CPU throttling*: se alenta pero sigue vivo). Si rebasa **RAM**, el kernel lo mata inmediatamente (**`OOMKilled`**, exit code `137`).
5. Porque `StatefulSet` asigna identidades estables (`db-0`, `db-1`), arranca/elimina en orden y le da a cada réplica su propio disco (`PersistentVolumeClaim`) dedicado en vez de compartir un volumen desechable.

</details>
