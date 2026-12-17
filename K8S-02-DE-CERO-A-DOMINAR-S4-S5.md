# K8s 02 — Guía Definitiva para Entender Kubernetes Desde Cero (S4 y S5 Sin Saltos)

> **Objetivo de esta guía:** Que entiendas al 100% **todo lo que vieron en las sesiones S4 y S5**, pero en el **orden lógico correcto** (sin saltos ni comandos mágicos). Si dominas este documento, no solo entenderás lo que pasó en clase: ya tendrás el modelo mental para explicárselo a alguien más.

---

## Capítulo 1 — De Docker Compose a Kubernetes: Los 5 Ladrillos Base

![De Docker Compose a Kubernetes](./assets/03-puente-docker-a-kubernetes.jpg)

### 1. ¿Por qué existe Kubernetes si ya sabemos Docker Compose?
Con **Docker Compose** manejas varios contenedores (`proxy`, `api`, `db`) dentro de **1 sola máquina**. Eso funciona muy bien para desarrollo o sistemas pequeños, pero tiene dos límites graves:
1. Si esa única máquina se queda sin RAM o se apaga, **todo tu sistema muere**.
2. Si mañana llegan 10 veces más usuarios y necesitas repartir contenedores entre 5 servidores, **Docker Compose no sabe coordinar varios servidores**.

**Kubernetes (`K8s`)** resuelve justo eso: une varios servidores (**Nodos**) bajo un mismo cerebro para que trabajen como si fueran una sola computadora gigante. Si un contenedor falla, lo reinicia; si un servidor físico muere, mueve las cargas a otro servidor sano; si hay mucho tráfico, crea más copias.

---

### 2. Los 5 objetos fundamentales (en su orden natural)

```mermaid
flowchart TD
    NS["Namespace (Carpeta lógica: dev / qa / prod)"] --> SVC["Service (IP y nombre DNS fijo)"]
    SVC -->|"Encuentra por labels"| POD1["Pod 1 (IP temporal)"]
    SVC -->|"Encuentra por labels"| POD2["Pod 2 (IP temporal)"]
    DEP["Deployment (Jefe de versiones)"] -->|"Controla"| RS["ReplicaSet (Vigilante de cantidad)"]
    RS -->|"Mantiene vivos"| POD1
    RS -->|"Mantiene vivos"| POD2
```

1. **`Pod` (la cápsula mínima):**
   En Kubernetes nunca lanzas un contenedor suelto; siempre lo metes dentro de un **Pod** (en el 95% de los casos, 1 Pod = 1 contenedor).
   - Cada Pod recibe su **propia IP interna** dentro del clúster.
   - **Regla clave:** *Los Pods son mortales y desechables.* Si un Pod muere, nace uno nuevo con **otro nombre** y **otra IP**.

2. **`ReplicaSet` (el vigilante de cantidad):**
   Su único trabajo es contar: *"Me pidieron 2 copias vivas de esta app. ¿Hay 1 porque alguien borró una? Creo otra de inmediato"*. Tú casi nunca creas un `ReplicaSet` a mano; lo maneja el `Deployment`.

3. **`Deployment` (el jefe de versiones — lo que tú SÍ creas):**
   Envuelve al `ReplicaSet` y te permite actualizar tu app de `v1` a `v2` poco a poco sin dejar a los usuarios sin servicio (*Rolling Update*), y regresarte a `v1` (*Rollback*) si algo sale mal.

4. **`Service` (el teléfono fijo):**
   Como los Pods mueren y cambian de IP cada vez que se recrean, nadie puede conectarse directo a la IP de un Pod.
   El **`Service`** te da una **IP fija** y un **nombre DNS estable** (por ejemplo `demo-api:8000`) que siempre reenvía el tráfico hacia los Pods sanos que estén vivos en ese momento.

5. **`Namespace` (las carpetas lógicas del clúster):**
   Sirve para dividir un mismo clúster en áreas (`demo-dev`, `demo-qa`, `demo-prod`, `kube-system`). Permite tener un servicio llamado `api` en `dev` y otro llamado `api` en `qa` sin que choquen nombres.

---

### 3. El "pegamento invisible": `labels` y `selector`

En Docker Compose conectabas servicios por nombre dentro del mismo archivo (`depends_on: db`). En Kubernetes los archivos están sueltos, así que los objetos se encuentran mediante **etiquetas (`labels`)**:

- Al **Pod** (dentro del `Deployment`) le pegas una etiqueta: `app: demo-api`.
- Al **`Service`** le pones un buscador (`selector`): *"Envía tráfico a todo Pod que tenga la etiqueta `app: demo-api`"*.

> **Error clásico de principiantes:** Si en el Pod pusiste `app: demo-api` y en el `Service` escribiste `app: demo_api` (con guion bajo), **Kubernetes no te marca error al aplicar el YAML**, pero el `Service` apunta a **0 Pods** y tu página nunca responde.

---

## Capítulo 2 — La Película en Cámara Lenta: Qué Pasa al Correr `kubectl apply`

![La Película de Kubernetes](./assets/02-pelicula-kubectl-apply.jpg)

Este es el corazón que casi nadie explica bien en clase. Cuando tú escribes `kubectl apply -f app.yaml` pidiendo 2 réplicas de tu API, **no aparece mágicamente el contenedor**. Ocurre esta secuencia exacta de 8 pasos:

1. **Terminal (`kubectl`):** Lee tu archivo YAML, lo convierte a JSON y lo envía por **HTTPS al puerto `6443`**.
2. **`kube-apiserver` (La Ventanilla Única):** Es el **único componente con el que habla el mundo exterior** (y con el que hablan todas las demás piezas entre sí).
   - Verifica quién eres (autenticación), si tienes permiso (autorización) y revisa reglas de entrada como **PSS** (¿corre como `root`?) y **ResourceQuota** (¿pediste recursos?). Si algo viola una regla, aquí mismo te rechaza con `Forbidden`.
3. **`etcd` (La Memoria Oficial):** El `kube-apiserver` guarda tu YAML en `etcd` (base de datos clave-valor).
   - **Regla de oro:** *Para Kubernetes, si algo no está guardado en `etcd`, no existe.*
4. **`kube-controller-manager` (El Supervisor en bucle infinito):** Está observando cambios en `etcd`. Ve que guardaste un `Deployment` con `replicas: 2`, así que crea un `ReplicaSet`, y el `ReplicaSet` registra **2 objetos `Pod` en estado `Pending`** (todavía sin servidor asignado).
5. **`kube-scheduler` (El Acomodador):** Está buscando Pods nuevos en estado **`Pending`** que no tengan campo `nodeName`. Revisa cuánto CPU/RAM pidió cada Pod (`requests`), revisa qué Worker tiene espacio libre, y escribe en `etcd`: *"Este Pod va al nodo `mi-cluster-m02`"*.
6. **`kubelet` (El Agente del Nodo Worker):** Cada Worker tiene su propio `kubelet` vigilando al `apiserver`. El `kubelet` de `m02` ve *"¡Ah, me asignaron este Pod!"* y toma el control.
7. **`containerd` (El Motor de Contenedores):** `kubelet` le ordena a `containerd` (el mismo motor que vive debajo de Docker) que descargue la imagen y levante el contenedor. El Pod pasa de `Pending` → `ContainerCreating` → **`Running`**.
8. **`kube-proxy` + `CoreDNS` + `Service`:** En cuanto el Pod pasa a listo, el `Service` registra la IP de ese Pod nuevo en su lista de destinos (`Endpoints`) y `kube-proxy` actualiza las reglas de red en los nodos para que cuando alguien llame a `http://demo-api:8000`, el tráfico llegue al Pod.

---

### Ahora sí tienen sentido los 3 misterios de la Sesión S4

En `S4`, el instructor los puso a hacer cosas en `kube-system` antes de explicar la película anterior. Ahora míralo con claridad:

#### Misterio 1: ¿Por qué el Control Plane (`apiserver`, `etcd`, `scheduler`) aparece como Pods en `kube-system`?
En un clúster moderno (como `minikube` o `kubeadm`), los 4 procesos del cerebro también corren dentro de contenedores en el namespace **`kube-system`**.
Pero hay un dilema del huevo y la gallina: *si el `kube-apiserver` aún no arranca, ¿quién arranca al `kube-apiserver`?*
- **Respuesta:** Los **`Static Pods`**. En el nodo Control Plane existe una carpeta especial llamada **`/etc/kubernetes/manifests/`** con 4 archivos (`etcd.yaml`, `kube-apiserver.yaml`, `kube-controller-manager.yaml`, `kube-scheduler.yaml`).
- El `kubelet` de ese nodo vigila esa carpeta directamente (sin necesitar al `apiserver`). Si borras uno de esos Pods, **`kubelet` ve que falta el archivo en esa carpeta y lo vuelve a levantar automáticamente**.

#### Misterio 2: ¿Por qué hicimos el experimento de borrar `kube-scheduler`?
En `S4` corriste:
```bash
kubectl -n kube-system delete pod -l component=kube-scheduler
kubectl run experimento --image=nginx:1.27-alpine
```
Lo que ese experimento demuestra paso a paso usando la película de 8 pasos:
1. Al borrar el `kube-scheduler`, el **`kube-apiserver` y `etcd` siguen vivos**. Por eso `kubectl run experimento` **sí funciona** y guarda el Pod en `etcd`.
2. El Pod se queda atascado en **`Pending`** porque **no hay acomodador (`scheduler`)** que le asigne un Nodo Worker.
3. Después de ~60–90 segundos, `kubelet` recrea el Static Pod de `kube-scheduler` leyendo `/etc/kubernetes/manifests/kube-scheduler.yaml`.
4. En cuanto despierta `kube-scheduler`, lee los Pods `Pending` pendientes en `etcd`, asigna `experimento` a un Worker, y el Pod pasa a **`Running`**.

#### Misterio 3: ¿Qué era `kubectl get --raw='/readyz?verbose'` y por qué falló `kube-apiserver-minikube`?
- **`--raw='/readyz?verbose'`:** Le pregunta directo a la API REST del `kube-apiserver` sus chequeos internos de salud (`[+]etcd ok`, `[+]ping ok`) sin pedir ningún Pod o Service.
- **Por qué falló `describe pod ... kube-apiserver-minikube`:** En las notas originales asumieron que el perfil se llamaba `minikube`, pero al usar `--profile flota-lab` (o `mi-cluster`), el Pod se llama `kube-apiserver-flota-lab`. Si filtras por etiqueta (**`-l component=kube-apiserver`**), funciona sin importar cómo hayas nombrado tu clúster.

---

### Por qué `etcd` pide nodos impares (y por qué en producción no se mezclan cargas)
- **Quórum de `etcd` (Consenso Raft):** Para evitar que dos mitades del cerebro crean que mandan (*split-brain*), `etcd` necesita mayoría estricta (`N/2 + 1`):
  - **1 nodo:** necesita 1 → tolera **0** caídas.
  - **2 nodos:** mayoría de 2 es 2 → si cae 1, solo queda 1 → tolera **0** caídas (no sirve para alta disponibilidad y además escribe más lento).
  - **3 nodos:** mayoría de 3 es 2 → tolera **1** caída.
  - **5 nodos:** mayoría de 5 es 3 → tolera **2** caídas.
- **Dimensionamiento y *Taints*:** En un clúster grande real, solo el Control Plane puede consumir decenas de GB de RAM (`apiserver` + `etcd` + `controller-manager` + `scheduler`), por eso al nodo Control Plane se le pone un bloqueo (**`taint`**) para prohibir que corran apps ahí y dejar toda su memoria dedicada a gobernar. En `minikube`, si usas 1 nodo todo vive junto; con `--nodes 3` tienes 1 Control Plane y 2 Workers reales.

---

## Capítulo 3 — Cómo Hablar con `kubectl`, Leer YAML y Entender `jsonpath`

### 1. Las 4 secciones de cualquier YAML de Kubernetes
Todos los manifiestos de Kubernetes (sea `Pod`, `Deployment`, `Service`, `Namespace` o `ConfigMap`) tienen siempre estas **4 llaves principales**:

```yaml
apiVersion: apps/v1        # 1. Qué versión de la API de K8s entiende este objeto
kind: Deployment           # 2. Qué tipo de objeto estás creando
metadata:                  # 3. Ficha de identidad: nombre, namespace y etiquetas (labels)
  name: demo-api
  namespace: demo-dev
spec:                      # 4. Lo que deseas (estado deseado: réplicas, imagen, puertos)
  replicas: 2
  selector:
    matchLabels:
      app: demo-api
  template:                # Molde exacto de los Pods que va a crear el Deployment
    metadata:
      labels:
        app: demo-api      # <-- DEBE coincidir letra por letra con matchLabels
    spec:
      containers:
        - name: api
          image: nginxinc/nginx-unprivileged:1.27-alpine
          ports:
            - containerPort: 8080
```

> **Regla de supervivencia:** **Nunca memorices ni escribas un YAML desde cero.** Pídele a `kubectl` que te fabrique el esqueleto sin crearlo en el clúster:
> ```bash
> kubectl create deployment demo-api --image=nginxinc/nginx-unprivileged:1.27-alpine --dry-run=client -o yaml > deploy.yaml
> ```
> - `--dry-run=client`: *"simula el comando en mi laptop, no lo mandes al clúster"*.
> - `-o yaml`: *"imprime el resultado en formato YAML"*.

---

### 2. Traductor de comandos `kubectl` (qué significa cada bandera)

| Qué escribes | Qué significa en español |
| --- | --- |
| `-n demo-dev` | Haz esto **dentro** del namespace `demo-dev` (sin `-n`, busca en `default`). |
| `-A` (`--all-namespaces`) | Muéstrame todos los namespaces juntos. |
| `-l app=demo-api` | Filtra solo los objetos que tengan esa etiqueta (*label*). |
| `-o wide` | Tabla extendida (muestra en qué **NODE** corre y su **IP**). |
| `-o yaml` | Muestra todo el objeto tal como está guardado en `etcd`. |
| `-w` (`--watch`) | Quédate mirando cambios en vivo (sales con `Ctrl+C`). |
| `apply -f archivo.yaml` | Crea o actualiza declarativamente lo que dice el archivo. |
| `apply -f -` | Lee el YAML que viene de una tubería (`|`) en vez de un archivo. |
| `port-forward svc/demo-api 18080:80` | Abre un túnel temporal desde el puerto `18080` de tu PC hacia el puerto `80` del Service en el clúster. |

---

### 3. Descifrando `jsonpath` sin dolor (el comando raro de S4)

En `S4`, apareció este comando que asusta a cualquiera:
```bash
kubectl get nodes -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.nodeInfo.kubeletVersion}{"\n"}{end}'
```
No es magia: Kubernetes guarda todo internamente como un objeto **JSON** (igual que el que ves con `-o json`). `jsonpath` simplemente te deja imprimir solo los campos que quieres en lugar de una tabla enorme. Léelo por pedazos:

1. **`{range .items[*]}`** → *"Recorre uno por uno todos los elementos de la lista `.items` (cada Nodo)"*.
2. **`{.metadata.name}`** → *"Imprime su nombre"*.
3. **`{"\t"}`** → *"Pon un tabulador (espacio de columna)"*.
4. **`{.status.nodeInfo.kubeletVersion}`** → *"Imprime su versión de kubelet"*.
5. **`{"\n"}`** → *"Salto de línea para el siguiente Nodo"*.
6. **`{end}`** → *"Termina el bucle"*.

¿Cómo sabes qué ruta escribir (`.status.phase`, `.metadata.name`)? Primero corres `kubectl get pod <nombre> -o yaml` o `-o json | head -40`, ves la estructura real de llaves y simplemente las unes con puntos.

---

### 4. Alias seguros en `~/.bashrc` (y por qué NO abreviar `delete`)
Los alias ahorran tiempo en vivo (`k` en vez de `kubectl`), pero **jamás** se crea un alias corto para borrar (`kd` = `kubectl delete`): escribir `delete` completo te obliga a pensar dos veces antes de destruir un recurso en producción.

---

## Capítulo 4 — Diagnóstico en 3 Capas y los 5 Errores Reales

![Workloads y Diagnóstico de Errores](./assets/04-workloads-y-diagnostico-k8s.jpg)

Cuando un Pod no levanta, **nunca adivines**. Sigue siempre estas 3 capas en orden:

```bash
# Capa 1: ¿Qué objetos existen y qué síntoma tiene el Pod?
kubectl get deploy,rs,pod -n <namespace> -o wide

# Capa 2: ¿Qué ocurrió al intentar programarlo, bajar la imagen o arrancarlo?
kubectl describe pod <nombre-pod> -n <namespace> | tail -25

# Capa 3: Si el contenedor sí arrancó pero tu app falló por dentro, ¿qué imprimió?
kubectl logs <nombre-pod> -n <namespace>
kubectl logs <nombre-pod> -n <namespace> --previous
```

### Tabla de los 5 estados que SÍ te van a salir

| Lo que ves en `get pods` | Qué está pasando por dentro | Dónde miras primero | Cómo se arregla |
| --- | --- | --- | --- |
| **`Pending`** | Se guardó en `etcd`, pero **ningún Worker pudo recibirlo** (falta CPU/RAM libre, o no hay `kube-scheduler`). | `describe pod` → `Events` | Revisa `requests` muy altos, libera recursos o verifica el scheduler. |
| **`ErrImagePull` / `ImagePullBackOff`** | El Worker intentó descargar la imagen con `containerd` y **no la encontró o no tuvo permiso**. | `describe pod` → `Events` | Corrige nombre/tag de imagen (ej. `:noexiste`), o revisa si la imagen local no está cargada en `minikube` / falta `imagePullSecret`. |
| **`CrashLoopBackOff`** | La imagen sí bajó y arrancó el contenedor, pero **tu aplicación tronó** y salió con código != 0. K8s la reinicia con pausas crecientes. | `logs <pod> --previous` | Lee la excepción de tu app (falta variable de entorno, error de puerto, dependencia faltante). |
| **`OOMKilled` (Exit `137`)** | Tu aplicación consumió más memoria RAM que su **`limits.memory`** y el kernel Linux la mató al instante. | `describe pod` → `Last State` | Sube `limits.memory` o corrige la fuga de memoria de la app. |
| **`Error from server (Forbidden)`** | Ni siquiera llegó a `etcd`. El **`kube-apiserver` lo rechazó en la puerta**. | El mismo mensaje en terminal al correr `apply` | Revisa si faltan `requests` (por `ResourceQuota`), si rebasaste la cuota, o si el contenedor intenta correr como `root` (`UID 0`) en un namespace con **`PSS restricted`**. |

---

## Capítulo 5 — Todo lo de la Sesión S5 (Sin Confusiones)

En `S5` vieron 4 temas juntos que en realidad son las **reglas de convivencia** de un clúster compartido por varios equipos (`dev`, `qa`, `prod`).

### 1. `Namespace` + `CoreDNS` (¿Cómo se encuentran dos servicios?)
- Un `Namespace` separa nombres, cuotas y políticas, **pero NO bloquea el tráfico de red por sí solo** (para bloquear tráfico entre namespaces existen las `NetworkPolicies`).
- Dentro del clúster existe un servidor DNS interno llamado **`CoreDNS`**. Gracias a él:
  - Si dos Pods están en el **mismo** namespace (`demo-dev`), uno llama al otro solo por su nombre de Service: `http://demo-api:8000`.
  - Si un Pod en `demo-qa` quiere llamar a un Service que vive en `demo-dev`, usa el nombre con namespace: `http://demo-api.demo-dev:8000` (el nombre largo completo es `demo-api.demo-dev.svc.cluster.local`).

---

### 2. `requests` vs `limits`, `ResourceQuota` y `LimitRange`

![Gobernanza S5: requests vs limits, LimitRange, ResourceQuota y PSS restricted](./assets/12-gobernanza-s5-requests-limits-quota-pss.jpg)

Primero entiende las unidades raras de Kubernetes:
- **CPU en milicores (`m`):** `1000m = 1 vCPU` (1 núcleo). Por lo tanto, `100m` = 10% de un núcleo y `50m` = 5%.
- **RAM en `Mi` / `Gi`:** Mebibytes (`128Mi` ≈ 134 MB) y Gibibytes (`1Gi` ≈ 1.07 GB).

Ahora entiende las **4 piezas** que regulan CPU y RAM:

| Concepto | Analogía del edificio | Qué pasa si falta o se rebasa |
| --- | --- | --- |
| **`requests`** (en el Pod) | *"Mínimo que necesito para vivir"*. | Lo usa el `kube-scheduler` para decidir en qué Worker cabe el Pod. |
| **`limits`** (en el Pod) | *"Techo máximo que tengo permitido gastar"*. | Si rebasas **CPU**: Kubernetes solo te frena (*throttling*, va lento pero vive). Si rebasas **RAM**: el kernel te mata (**`OOMKilled` / 137**). |
| **`ResourceQuota`** (en el Namespace) | *"Presupuesto total acumulado de todo el departamento `demo-dev`"* (`Used` vs `Hard`: ej. máximo 2 CPU, 2 Gi RAM y 15 Pods sumando todos los contenedores). | Si existe `ResourceQuota`, **todo Pod nuevo está obligado a declarar `requests`** (o tener un `LimitRange` que los ponga por él); si no, el `apiserver` responde `Forbidden`. |
| **`LimitRange`** (en el Namespace) | *"Regla individual por cada apartamento (Pod/Contenedor)"*: pone `defaultRequest`/`default` si un YAML olvida declararlos y fija topes `Min`/`Max` por contenedor. | Evita que un solo Pod gigante acapare el presupuesto del namespace o que comandos rápidos sin YAML fallen por falta de `requests`. |

> **Duda real de clase — ¿Por qué `kubectl describe quota` a veces muestra `pods: 2` pero `requests.cpu: 0` / `requests.memory: 0`, y al borrar los Pods el `ReplicaSet` se atora en `DESIRED: 2, CURRENT: 0`?**  
> 1. **`ResourceQuota`, `LimitRange` y `PSS restricted` NO son retroactivos:** nunca matan ni modifican Pods que ya estaban corriendo antes de aplicar esas reglas; esos Pods viejos siguen sin `requests` (por eso la cuota cuenta el número de Pods en `2`, pero CPU/RAM en `0`).  
> 2. **Qué pasa si los borras manualmente para que se recreen:** El `ReplicaSet` intenta crear Pods nuevos y ahí sí entra la inspección nueva. Si además activaste `PSS enforce=restricted` y el `Deployment` aún no tenía los **4 campos obligatorios de `restricted`**, el `apiserver` bloquea los Pods nuevos y el `ReplicaSet` queda en `DESIRED: 2, CURRENT: 0` (`FailedCreate`, visible con **`kubectl describe rs <nombre> -n demo-dev`**).

| Entorno recomendado | Namespace | `ResourceQuota` sugerida | `LimitRange` por contenedor | Nivel `PSS` (`enforce`) |
| --- | --- | --- | --- | --- |
| **Desarrollo** | `demo-dev` | `2 CPU`, `2Gi RAM`, `15 Pods` | Default `100m / 128Mi` · Max `1 CPU / 1Gi` | `baseline` o `restricted` |
| **QA / Pruebas** | `demo-qa` | `4 CPU`, `4Gi RAM`, `25 Pods` | Default `100m / 128Mi` · Max `1 CPU / 1Gi` | `restricted` |
| **Producción** | `demo-prod` | `8+ CPU`, `16Gi+ RAM`, `50 Pods` | `requests/limits` explícitos obligatorios | `restricted` (+ RBAC + NetPol) |

---

### 3. Seguridad en la puerta: `Pod Security Standards (PSS)` y la trampa de `nginx`

Kubernetes tiene 3 perfiles oficiales para controlar qué tan peligroso puede ser un contenedor antes de dejarlo entrar al clúster:
1. **`privileged`:** Sin restricciones (solo para infraestructura especial del sistema).
2. **`baseline`:** Bloquea privilegios obvios (acceso a la red del host, montar discos del host).
3. **`restricted`:** Endurecimiento estricto para producción (los **4 candados obligatorios** en `securityContext`):
   - `runAsNonRoot: true` (prohíbe correr como `root` / `UID 0`, suele ir con `runAsUser: 10001` o `101`).
   - `allowPrivilegeEscalation: false` (impide ganar más privilegios dentro del contenedor).
   - `capabilities: { drop: ["ALL"] }` (suelta todas las capacidades administrativas del kernel Linux).
   - `seccompProfile: { type: RuntimeDefault }` (restringe las *syscalls* peligrosas hacia el kernel).

> **La trampa que confundió a medio grupo en S5:**  
> En los primeros pasos crearon un `Deployment` usando `--image=nginx`. Luego etiquetaron el namespace con `pod-security.kubernetes.io/enforce=restricted`.  
> La imagen oficial clásica `nginx` **intenta arrancar como `root` (`UID 0`)** para abrir el puerto `80`. Si vuelves a lanzar `--image=nginx` cuando `enforce=restricted` ya está activo, **Kubernetes lo rechaza** (`Forbidden`).  
> **Solución:** Usar `nginxinc/nginx-unprivileged:1.27-alpine` (escucha en puerto `8080` sin ser `root`) o tu propia imagen endurecida con `USER 10001`.

---

### 4. Seguro de vida en mantenimientos: `PodDisruptionBudget (PDB)`
Imagina que tienes 2 réplicas de tu API corriendo en el Worker 2, y el administrador necesita apagar el Worker 2 para actualizar Linux (`kubectl drain`).
- Sin `PDB`, Kubernetes desaloja ambos Pods a la vez y tu app se cae mientras renacen en otro nodo.
- Con un **`PodDisruptionBudget`** (`minAvailable: 1`), Kubernetes le dice al administrador: *"Puedes apagar uno, esperar a que otro nazca sano en otro nodo, y solo entonces apagar el segundo; jamás dejes menos de 1 vivo durante un mantenimiento voluntario"*.

---

### 5. ¿Qué Workload elegir? (Los 4 Jefes)

No todo en Kubernetes es un `Deployment`. Elige según la naturaleza de tu proceso:

```mermaid
flowchart TD
    Q1{"¿La tarea termina sola?"} -->|"Una sola vez"| JOB["Job (migración BD, script)"]
    Q1 -->|"Por horario"| CRON["CronJob (reporte cada 15 min)"]
    Q1 -->|"Corre siempre"| Q2{"¿Necesitas 1 copia en CADA nodo?"}
    Q2 -->|"Sí (agente)"| DS["DaemonSet (logs, monitoreo)"]
    Q2 -->|"No"| Q3{"¿Cada copia necesita nombre e historial/disco único?"}
    Q3 -->|"Sí (BD)"| STS["StatefulSet (db-0, db-1 + PVC propio)"]
    Q3 -->|"No (API)"| DEP["Deployment (Pods clonables)"]
```

| Workload | Analogía para recordar | Cómo se llaman sus Pods | Qué pasa con sus datos / discos |
| --- | --- | --- | --- |
| **`Deployment`** | **Meseros clonables:** cualquiera reemplaza a cualquiera. | Nombres aleatorios (`demo-api-7f9b-x2k`). | Comparten configuración; normalmente sin estado (*stateless*). |
| **`StatefulSet`** | **Escritorio numerado:** cada uno tiene su nombre y su propio cajón. | Ordenados y fijos (`db-0`, `db-1`). Nacen en orden `0 → 1` y mueren al revés `1 → 0`. | Cada réplica recibe su propio **PVC** dedicado (`data-db-0`, `data-db-1`) que **no se borra automáticamente** al borrar el StatefulSet. |
| **`DaemonSet`** | **Guardia por puerta:** si hay 3 edificios, hay 3 guardias. | 1 Pod en cada Nodo del clúster. Si agregas un Nodo 4, nace el Pod #4 solo. | Se usa para agentes de monitoreo, recolectores de logs o red. |
| **`Job` / `CronJob`** | **Mensajero por encargo:** entrega el paquete y se va. | Viven hasta terminar (`Completed`). | `Job` corre 1 vez; `CronJob` lanza un `Job` según horario cron (`*/15 * * * *`). |

---

## Capítulo 6 — Prueba de Fuego (¿Ya lo entiendes para explicarlo?)

Antes de pasar al Playbook para impartir clase, intenta responder estas **8 preguntas en voz alta** sin ver las respuestas:

1. Si ya tengo Docker Compose, ¿por qué alguien pagaría el costo de aprender Kubernetes?
2. ¿Cuál es la diferencia entre `docker ps` y `kubectl get nodes` cuando usas `minikube --nodes 3`?
3. Dime los pasos en orden desde que corro `kubectl apply` hasta que mi contenedor está `Running`.
4. Si borras el Pod de `kube-scheduler`, ¿por qué el clúster no explota, por qué el nuevo Pod queda `Pending` y quién revive al scheduler?
5. Tu compañero creó un `Deployment` y un `Service`, los Pods están `Running 1/1`, pero nadie puede conectarse al `Service`. ¿Qué 2 cosas revisas primero en el YAML?
6. ¿Qué diferencia hay entre que un contenedor rebase `limits.cpu` y que rebase `limits.memory`?
7. ¿Por qué `nginx` estándar falla en un namespace con `PSS restricted` si antes sí funcionaba?
8. ¿Cuál es la diferencia entre `ResourceQuota` y `LimitRange`?

<details>
<summary>Ver respuestas modelo (explicadas como las dirías en clase)</summary>

1. Porque Compose solo gobierna **1 servidor**; si ese servidor cae o necesita crecer a 10 máquinas, Compose no puede mover cargas entre servidores ni repartirlas automáticamente.
2. `docker ps` ve los **3 contenedores desde afuera** (la "maqueta" de servidores); `kubectl get nodes` ve los **3 nodos desde adentro de Kubernetes** (1 `control-plane` y 2 `workers`).
3. `kubectl` → `kube-apiserver` (`:6443`, autentica y valida PSS/Quota) → `etcd` (guarda el deseo) → `kube-controller-manager` (crea ReplicaSet y Pods `Pending`) → `kube-scheduler` (asigna Worker) → `kubelet` del Worker → `containerd` (descarga imagen y corre contenedor) → `Service` + `CoreDNS` + `kube-proxy` (enruta tráfico).
4. Porque `apiserver` y `etcd` siguen vivos y guardan el Pod, pero sin acomodador nadie le asigna nodo (`Pending`). Lo revive el **`kubelet`** del Control Plane porque lee la carpeta `/etc/kubernetes/manifests/` (*Static Pods*).
5. 1) Que `metadata.labels` de la plantilla del Pod coincida exactamente con `spec.selector` del `Service`, y 2) que `targetPort` del `Service` coincida con el puerto real donde escucha la app dentro del contenedor.
6. En **CPU** Kubernetes solo lo frena (*throttling*: se alenta pero sigue vivo). En **RAM** el kernel Linux lo mata al instante (**`OOMKilled`**, exit code `137`).
7. Porque `nginx` estándar arranca con usuario `root` (`UID 0`) para usar el puerto `80`, y el perfil `restricted` de `PSS` rechaza en la puerta cualquier Pod sin `runAsNonRoot: true`. Se resuelve usando `nginxinc/nginx-unprivileged` o una imagen con `USER 10001`.
8. `ResourceQuota` es el **presupuesto total** del namespace (y exige `requests` en cada Pod). `LimitRange` es la **regla por Pod/contenedor** (asigna defaults automáticos si no los pusiste y fija topes máximos individuales).

</details>

---

## Siguiente paso

Ahora que ya dominas `S4` y `S5` de principio a fin, abre:
- [`K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`](./K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md) — Tu guion maestro para dar clase (Lecciones 9 a 20, incluyendo lo que viene después de S5: `ConfigMap`, `Secret`, `Ingress`, `Probes` y `PV/PVC`).
- [`K8S-04-PLANTILLAS-YAML-COMENTADAS.md`](./K8S-04-PLANTILLAS-YAML-COMENTADAS.md) — Todos los YAML limpios, unificados y comentados línea por línea para practicar sin depender de carpetas perdidas.
