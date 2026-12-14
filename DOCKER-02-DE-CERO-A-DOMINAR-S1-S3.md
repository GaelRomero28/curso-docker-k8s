# Docker 02 — Guía Definitiva para Entender y Enseñar Docker (`S1–S3` Sin Saltos)

> **Objetivo de esta guía:** Consolidar todo el **Bloque 1 (Sesiones `S1`, `S2` y `S3`)** en un orden cristalino, corrigiendo errores reales vistos en clase y conectando cada tema con **lo que te van a preguntar tus alumnos** y con el puente hacia Kubernetes.

---

## Capítulo 1 — Capas, Imágenes y Ciclo de Vida del Contenedor (`S1`)

### 1. Imagen vs. Contenedor (`overlay2` / `overlayfs`)
- **Imagen:** Es el **molde congelado de solo lectura**. Está formada por una pila de capas (*layers*) inmutables generadas por cada `FROM`, `RUN` y `COPY` del `Dockerfile`.
- **Contenedor:** Es la **instancia viva** de una imagen. Cuando arranca, Docker toma las capas de solo lectura de la imagen (`lowerdir`) y coloca **una sola hoja escribible** arriba (`upperdir`, *Copy-on-Write*), mostrando al proceso una vista combinada (`merged`).

> **Regla fundamental:** **1 imagen → N contenedores.** Un contenedor jamás puede combinar varias imágenes a la vez, pero de una sola imagen puedes crear 10 contenedores independientes.
> **Límite de capas:** En `overlay2`, el límite técnico es `128` capas; en práctica profesional mantenemos entre `5` y `15` capas encadenando `RUN` con `&&` y usando *multi-stage builds*. *(En Docker 29.x con snapshotter `containerd`, `docker info` puede mostrar `overlayfs` en lugar de `overlay2`).*

### 2. Ciclo de vida completo (`create → start → stop → rm`)
```mermaid
stateDiagram-v2
    [*] --> Created: "docker create (prepara capa RW vacía)"
    Created --> Running: "docker start (arranca PID 1)"
    Running --> Stopped: "docker stop (SIGTERM/SIGKILL, conserva capa RW)"
    Stopped --> Running: "docker start"
    Stopped --> [*]: "docker rm (borra capa RW; imagen intacta)"
```

- **`docker create`:** Prepara la carpeta en `/var/lib/docker/containers/<id>/` y su capa escribible vacía, pero **no arranca el proceso**.
- **`docker start`:** Monta la vista combinada y ejecuta el proceso `PID 1`.
- **`docker stop`:** Detiene el proceso enviando `SIGTERM` (y si en 10s no cierra, `SIGKILL`), pero **conserva archivos escritos y logs** (`docker ps -a` aún lo muestra).
- **`docker rm`:** Borra la capa escribible y los metadatos del contenedor. La imagen original queda intacta.

### 3. Auditoría rápida: `docker diff` vs `docker system df`
- **`docker diff <contenedor>`:** Lista qué archivos tocó ese contenedor en su capa escribible respecto a su imagen base (`A` = agregado, `C` = modificado, `D` = borrado). Sirve para auditar si una app está escribiendo basura temporal en disco.
- **`docker system df`:** Muestra cuánto espacio total consume Docker en disco (Imágenes, Contenedores, Volúmenes y Caché de Build) y cuánto puedes limpiar (`docker image prune`, `docker builder prune`).

### 4. `HEALTHCHECK`: "Vivo" no siempre significa "Sano"
Que `docker ps` diga `Up 2 minutes` solo significa que el proceso no se ha cerrado. Puede estar congelado en un bucle infinito o sin conexión a la base de datos. Con **`HEALTHCHECK`** (`--health-cmd` o dentro del `Dockerfile`), Docker ejecuta una prueba periódica (ej. consultar `http://127.0.0.1:8000/healthz`) y marca el contenedor como **`(healthy)`** o **`(unhealthy)`**.

---

## Capítulo 2 — Cómo Diseñar un `Dockerfile` Desde Cero (`S2`)

![Dockerfile Seguro y Multi-stage](./assets/06-dockerfile-multistage-y-seguridad.jpg)

### 1. Diferencia clara: `Dockerfile` vs `Docker Compose`
- **`Dockerfile`:** Receta para **construir UNA imagen** (`docker build`).
- **`Docker Compose` (`compose.yaml`):** Orquesta **VARIOS contenedores juntos** (`docker compose up`), sus redes, volúmenes y dependencias.

### 2. Las 5 preguntas antes de escribir tu `Dockerfile`
El archivo se llama literalmente **`Dockerfile`** (sin extensión, `D` mayúscula) en la raíz del proyecto, acompañado de **`.dockerignore`**. Antes de escribirlo responde:
1. **¿Qué lenguaje y versión exacta usa?** → Define `FROM` con tag fijo (`python:3.12-alpine`, **nunca `:latest`**).
2. **¿Necesita compilación o herramientas pesadas (gcc, SDK)?** → Si sí, usa **Multi-stage** para no llevar esas herramientas a producción.
3. **¿Cuál es su archivo de dependencias?** (`requirements.txt`, `package-lock.json`, `go.mod`) → Cópialo e instálalo **antes** de `COPY . .`.
4. **¿Qué puerto escucha y en qué IP?** → Tu app debe escuchar en **`0.0.0.0`** (todas las interfaces), **no en `127.0.0.1`**, si no, Docker no podrá reenviarle tráfico desde fuera.
5. **¿Cómo arranca y con qué usuario?** → Usa formato JSON `CMD ["..."]` y usuario no-root numérico (`USER 10001`).

### 3. La regla de oro de la caché de capas
Docker lee el `Dockerfile` **de arriba hacia abajo**. Si modificas la línea 5, Docker **invalida la caché de la línea 5 hasta el final** y vuelve a ejecutarlas.
- **Mal orden:** `COPY . .` arriba y `RUN pip install -r requirements.txt` abajo → cada vez que cambias 1 línea de código, vuelve a instalar todas las librerías desde internet.
- **Buen orden:** primero `COPY requirements.txt .` → `RUN pip install ...` → al final `COPY . .` → cuando cambias tu código, las dependencias salen de caché en **0.1 segundos**.

### 4. `.dockerignore` (Obligatorio en todo proyecto)
Antes de construir, la CLI envía toda tu carpeta al daemon `dockerd` (*build context*). Un `.dockerignore` bloquea `.git/`, `.env`, `.venv/`, `node_modules/`, `__pycache__/` y `*.log` para **no filtrar secretos** ni hacer lento el build.

### 5. `CMD` forma *Exec* vs *Shell* y `ENTRYPOINT`
- **Evita forma Shell:** `CMD python app.py` → Docker mete `/bin/sh -c` como `PID 1`. Cuando corres `docker stop`, `sh` ignora la señal `SIGTERM`, tarda **10 segundos** en apagarse y Docker lo mata a la fuerza (`SIGKILL`).
- **Usa forma Exec (JSON):** `CMD ["python", "-m", "gunicorn", "-b", "0.0.0.0:8000", "app:app"]` → tu app es directamente `PID 1`, recibe `SIGTERM` y cierra limpio al instante.
- **`ENTRYPOINT` vs `CMD`:** `ENTRYPOINT` fija el ejecutable principal; `CMD` define los argumentos por defecto (reemplazables desde `docker run`).

### 6. El misterio de los puertos: `EXPOSE` vs puerto real vs `-p HOST:CONTENEDOR`
Este es uno de los puntos que más confunde en clase:
1. **`EXPOSE 8000` (en el `Dockerfile`):** Es **solo documentación/metadato** (`docker inspect -f '{{.Config.ExposedPorts}}'`). **No abre ningún puerto.**
2. **Puerto real de la app (ej. `-b 0.0.0.0:8000`):** Es el que realmente manda dentro del contenedor.
3. **`-p HOST:CONTENEDOR` (en `docker run`):** Izquierda = puerto de tu PC/servidor; Derecha = puerto **real dentro del contenedor**. Si tu app escucha en `8000` y mapeas `-p 8080:8080`, el navegador dará **`ERR_EMPTY_RESPONSE`**. Lo correcto es **`-p 8080:8000`** (o `-p 18080:8000`).
4. **¿Chocan si corro 5 contenedores escuchando en el `8000`?** **NO.** Cada contenedor tiene su propio *network namespace*. Adentro los 5 pueden usar el `8000`; solo chocan en tu laptop si intentas asignar el mismo puerto izquierdo de `-p`.

---

## Capítulo 3 — Multi-stage Build, Usuario No-Root, Registry y Gates DevSecOps (`S2`)

### 1. Patrón Multi-stage Build
> *"Construye como `root` en la etapa `builder`, corre como usuario numérico sin privilegios (`USER 10001`) en la etapa `final`."*

En un `Dockerfile` con múltiples `FROM`:
- **Etapa 1 (`FROM python:3.12-alpine AS builder`):** Tiene compiladores (`gcc`, `musl-dev`, `pip` wheels) para compilar paquetes pesados.
- **Etapa 2 (`FROM python:3.12-alpine`):** Parte limpia, copia **únicamente** lo compilado con `COPY --from=builder ...`, instala y borra temporales, fija **`USER 10001`** y arranca.
- **Resultado:** Imagen mucho más liviana, menos superficie de ataque y menos vulnerabilidades (CVEs).

> **2 errores reales del curso que ya tienes documentados para evitar en clase:**
> 1. **Nombre del `--target`:** Si tu `Dockerfile` dice `FROM ... AS builder`, el comando de prueba debe ser `docker build --target builder ...` (en las notas originales mezclaron `build` y `builder` y falló con `target stage could not be found`).
> 2. **Falta de `RUN pip install` con `/tmp/wheels`:** Si en la etapa final copias `/tmp/wheels` y `/tmp/requirements.txt` desde `builder`, asegúrate de ejecutar `RUN pip install --no-cache-dir --no-index --find-links=/tmp/wheels -r /tmp/requirements.txt && rm -rf /tmp/wheels /tmp/requirements.txt` antes de `USER 10001` (sin eso lanza `No module named gunicorn`).

### 2. ¿Por qué `USER 10001` numérico?
Si escribes `USER appuser` (con nombre), Kubernetes al validar seguridad (`runAsNonRoot: true`) no puede saber si `appuser` tiene UID `0` sin inspeccionar `/etc/passwd` antes de arrancar, y puede rechazar el Pod. Poner **`USER 10001`** elimina toda ambigüedad.

### 3. Registro Privado (`tag → login → push → pull`)
- **`docker tag demo-segura:v1 <REGISTRO>/proyecto/demo-segura:v1`:** Solo crea un alias apuntando al mismo `IMAGE ID`; **no duplica espacio en disco**.
- **Prohibido `:latest` en producción:** `:latest` es mutable (hoy apunta a una versión, mañana a otra) y rompe la reproducibilidad. Usa tags explícitos (`v1.0.0`, SHA de commit).
- **`docker push` / `docker pull`:** Solo transfieren las capas que no existan en destino.

### 4. Gates DevSecOps (`trivy` y secretos)
- **Vulnerabilidades:** `trivy image --severity HIGH,CRITICAL --exit-code 1 demo-segura:v1` devuelve `exit=0` si está limpia o `exit=1` para romper un pipeline CI/CD si hay hallazgos críticos. **Regla:** jamás subas el umbral ni ignores el gate; actualiza la imagen base o paquete.
- **Secretos:** Jamás guardes contraseñas/tokens con `ENV` o `COPY` en un `Dockerfile` (quedan visibles en `docker history` / `docker inspect`). Usa `trivy fs --scanners secret,misconfig --exit-code 1 .` o detectores antes de hacer commit.

---

## Capítulo 4 — Redes Aisladas, Volúmenes y Contención (`S3`)

![Redes, Volúmenes y Docker Compose](./assets/07-redes-volumenes-y-compose.jpg)

### 1. Regla de 1 responsabilidad por contenedor
No metas frontend, backend y PostgreSQL dentro del mismo contenedor. Separarlos permite:
- Escalar cada pieza por separado.
- Vigilar la salud real de cada `PID 1`.
- Aislar quién puede hablar con quién por red.

### 2. Redes `bridge`: `docker0` vs Redes Creadas por Ti
- **Red por defecto (`docker0`):** Si no usas `--network`, los contenedores solo se ven por IP y **no tienen DNS por nombre** (y las IPs cambian al reiniciar).
- **Red creada por ti (`docker network create`) o por `docker compose`:** Activa automáticamente el **DNS interno de Docker (`127.0.0.11`)**. Los contenedores en la misma red se hablan por nombre (`http://api:8000`, `db:5432`).
- **Contención multi-red (`proxy → api → db`):**
  - `proxy` vive solo en `red-frontend`.
  - `db` vive solo en `red-backend`.
  - `api` se conecta a **ambas redes** (`docker network connect red-backend api`) y actúa como puente controlado.
  - **Resultado:** `proxy` alcanza `http://api:8000`, pero **queda bloqueado** si intenta atacar `db:5432`.

### 3. Almacenamiento Real: ¿Dónde viven los datos si borro el contenedor?
Si guardas datos dentro de la capa escribible del contenedor y corres `docker rm -f db`, **tus datos mueren para siempre**. Usa uno de estos 3 montajes según el caso:

| Tipo | Sintaxis | Dónde vive | Quién manda | Cuándo usarlo |
| --- | --- | --- | --- | --- |
| **Named Volume** | `-v datos_db:/var/lib/postgresql/data` | `/var/lib/docker/volumes/...` | Docker | **Bases de datos y producción.** Sobrevive a `docker rm -f db`. |
| **Bind Mount** | `-v ./src:/app` | Tu carpeta local | Tú (host) | **Desarrollo en vivo** (ver cambios de código al instante). |
| **tmpfs** | `--tmpfs /tmp` | **Solo en RAM** | Kernel Linux | Temporales sensibles o contenedores con `--read-only`. |

> **Choque clásico con `USER 10001` y Bind Mounts:** Si montas una carpeta de tu PC (que pertenece a tu usuario UID `1000`) dentro de un contenedor que corre como `USER 10001`, puede fallar con `Permission denied` al escribir. Con **Named Volumes**, Docker inicializa los permisos correctamente desde la imagen.

---

## Capítulo 5 — `Docker Compose` Endurecido y el Puente a Kubernetes (`kompose`)

### 1. Orquestación declarativa (`compose.yaml`)
Un archivo `compose.yaml` reemplaza 5 comandos largos de `docker run` en un documento versionado en Git:
- `docker compose up -d --build`: Construye si hace falta y levanta redes, volúmenes y contenedores respetando `depends_on: condition: service_healthy`.
- **`docker compose down` vs `docker compose down -v`:**
  - `down` apaga y limpia contenedores y redes, **pero CONSERVA tus volúmenes y datos**.
  - `down -v` **DESTRUYE también los volúmenes**. Úsalo solo si quieres reiniciar la base de datos desde cero.

### 2. Endurecimiento de Compose (para producción local)
Un buen Compose productivo agrega: `user: "10001"`, `read_only: true` + `tmpfs: /tmp`, `security_opt: [no-new-privileges:true]`, `healthcheck` y límites de CPU/RAM (`deploy.resources.limits`).

### 3. El puente hacia Kubernetes con `kompose`
`kompose convert -f compose.yaml -o /tmp/kompose-out/` traduce tus servicios de Compose a YAML iniciales de Kubernetes:
- `services` → `Deployment`
- `ports` → `Service` *(si `db` no declara `ports:`, `kompose` avisa con `WARN` y no crea `db-service.yaml`)*
- `volumes` → `PersistentVolumeClaim (PVC)`
- `networks` → `NetworkPolicy`

> **Tip de terminal:** Corre `rm -rf /tmp/kompose-out && mkdir -p /tmp/kompose-out` antes de `kompose convert ... -o /tmp/kompose-out/`. Si antes olvidaste la `/` final, `kompose` creó un archivo llamado `kompose-out` y luego `mkdir` falla con `File exists`.
> **Por qué NO se deja el resultado de `kompose` en producción:** Convierte bases de datos en `Deployment` (en vez de `StatefulSet`), deja contraseñas planas en vez de `Secret`/`SealedSecret` y omite `PDB`, `Probes` finos y `SecurityContext` completo. Úsalo como **"rueditas de entrenamiento"** para entender la equivalencia que ves en [`K8S-02`](./K8S-02-DE-CERO-A-DOMINAR-S4-S5.md).

---

## Capítulo 6 — Prueba de Fuego de Docker (8 Preguntas Modelo)

1. ¿Qué es realmente un contenedor y por qué arranca en menos de 1 segundo frente a una VM?
2. Cuando ejecutas `docker run`, ¿qué hacen `dockerd`, `containerd-shim` y por qué `runC` desaparece al instante?
3. Si editas una sola línea de tu código en `app.py` y el `Dockerfile` tiene `COPY . .` antes de `RUN pip install`, ¿qué pasa en el siguiente `docker build`?
4. ¿Por qué `CMD python app.py` tarda 10 segundos en detenerse con `docker stop` mientras `CMD ["python", "app.py"]` apaga al instante?
5. Tu app corre en el puerto `8000` dentro del contenedor, tienes `EXPOSE 8000`, pero lanzaste `docker run -p 8080:8080` y el navegador dice `ERR_EMPTY_RESPONSE`. ¿Por qué?
6. ¿Por qué en `docker0` no te puedes conectar a `http://api:8000`, pero en una red creada con `docker network create` sí?
7. ¿Cuál es la diferencia destructiva entre `docker compose down` y `docker compose down -v`?
8. ¿Por qué en producción exigimos `USER 10001` numérico en el `Dockerfile` y no un nombre o `root`?

<details>
<summary>Ver respuestas modelo listas para clase</summary>

1. Es un **proceso normal de Linux** aislado con `namespaces` (qué ve) y limitado con `cgroups` (cuánto gasta). Comparte el kernel del servidor sin arrancar otro Sistema Operativo entero.
2. `dockerd` coordina imagen/red/volúmenes, `containerd-shim` queda como niñera del contenedor (captura logs/exit code), y `runC` solo configura `namespaces`/`cgroups` en el kernel, arranca el proceso y sale de inmediato.
3. Invalidas la caché desde `COPY . .` hacia abajo, obligando a reinstalar todas las dependencias de Python en cada cambio de código.
4. En forma Shell, `/bin/sh` es el `PID 1` y no reenvía `SIGTERM` a Python; tras 10s Docker manda `SIGKILL`. En forma Exec (`["..."]`), Python es `PID 1` y apaga limpio.
5. `EXPOSE 8000` es solo documentación. `-p 8080:8080` reenvía al puerto `8080` interno donde nada escucha; debía ser `-p 8080:8000` (y validar que la app escuche en `0.0.0.0`, no `127.0.0.1`).
6. Porque la red por defecto `docker0` no activa el DNS interno (`127.0.0.11`); solo las redes creadas por el usuario o por Docker Compose lo activan.
7. `down` borra contenedores y redes **conservando los volúmenes** (tus datos sobreviven); `down -v` **borra también los volúmenes** y destruye la base de datos.
8. Porque si alguien compromete la app como `root` (`UID 0`) tiene máximo privilegio de escape; y hacerlo numérico (`10001`) permite que Kubernetes (`runAsNonRoot`) valide sin ambigüedad que no es `0`.

</details>
