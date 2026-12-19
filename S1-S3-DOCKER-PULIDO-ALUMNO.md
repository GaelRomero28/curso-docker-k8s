# Bloque 1 Pulido (S1–S3) — Docker desde Cero para Principiantes

> **Antes de empezar:** Asegúrate de haber completado [`M0-INSTALACION-ENTORNO-DESDE-CERO.md`](./M0-INSTALACION-ENTORNO-DESDE-CERO.md) y [`M0-PRERREQUISITOS-LINUX-TERMINAL-Y-REDES.md`](./M0-PRERREQUISITOS-LINUX-TERMINAL-Y-REDES.md). Ten a mano [`GLOSARIO-DOCKER-K8S-DESDE-CERO.md`](./GLOSARIO-DOCKER-K8S-DESDE-CERO.md) y [`CHEATSHEET-COMANDOS-ALUMNO.md`](./CHEATSHEET-COMANDOS-ALUMNO.md).

![Motor Docker: docker run, capas overlay2 y ciclo de vida](./assets/05-docker-engine-y-ciclo-vida.jpg)

---

## S1 Pulido — Tu primer contenedor en 5 minutos (y luego cómo funciona por dentro)

### 1. El "Por qué": ¿Qué problema resuelve Docker?
Imagina que en un servidor quieres correr:
- Una API nueva en **Python 3.12**,
- Una app vieja en **Python 3.8**,
- Y una base de datos **PostgreSQL 16**.

**Sin contenedores:**
- Si usas máquinas virtuales (VMs), cada una arranca un sistema operativo completo (~1.5 GB RAM base cada una y minutos en encender).
- Si instalas todo junto en el mismo Linux, las librerías chocan entre sí ("en mi máquina sí funcionaba").

**Con contenedores:**
- Comparten **un solo kernel Linux**, arrancan en menos de 1 segundo y cada app lleva sus propias librerías aisladas (`namespaces`) y su propio tope de CPU/RAM (`cgroups`).

```mermaid
flowchart TD
    HOST["Kernel Linux del Servidor"] --> NS["Namespaces (¿Qué ve cada app?)"]
    HOST --> CG["Cgroups (¿Cuánto puede gastar?)"]
    NS --> C1["Contenedor 1: Python 3.12"]
    CG --> C1
    NS --> C2["Contenedor 2: Postgres 16"]
    CG --> C2
```

---

### 2. Tu primera victoria en 5 minutos (antes de ver teoría pesada)

Corre estos 6 comandos en tu terminal **Oracle Linux 9.5** para sentir cómo se opera un contenedor real:

```bash
# 1. Prueba mínima: descarga una imagen diminuta, imprime saludo y termina
docker run --rm hello-world

# 2. Levanta un servidor web Nginx real en segundo plano (-d) en tu puerto 8081
docker run -d --name mi-web -p 8081:80 nginx:1.27-alpine

# 3. Confirma que está corriendo y abre la página desde terminal
docker ps
curl -I http://localhost:8081      # Esperado: HTTP/1.1 200 OK

# 4. Lee sus logs y entra brevemente a ver sus archivos
docker logs mi-web
docker exec -it mi-web sh -c "hostname && id"

# 5. Detenerlo vs eliminarlo
docker stop mi-web                 # Lo apaga, sigue existiendo en "docker ps -a"
docker ps -a
docker rm mi-web                   # Borra el contenedor (la imagen queda en caché)
```

**Lo que acabas de aprender sin memorizar nada:**
- `docker run` = `create` + `start` juntos.
- `-d` = corre en segundo plano (*detached*) para que no bloquee tu terminal.
- `--name` = le da un nombre fácil de recordar (si no, Docker inventa uno).
- `-p 8081:80` = conecta el puerto `8081` de tu PC al puerto `80` donde escucha Nginx adentro.
- **1 imagen → N contenedores:** aunque borraste `mi-web`, la imagen `nginx:1.27-alpine` sigue en disco (`docker images`).

---

### 3. Ahora sí: ¿Qué pasó por dentro al correr `docker run`?

Cuando escribes un comando `docker`, hay **4 piezas** pasándose la estafeta:

```mermaid
sequenceDiagram
    actor U as Tú
    participant CLI as docker (CLI)
    participant D as dockerd
    participant C as containerd + shim
    participant R as runC
    participant K as Contenedor

    U->>CLI: docker run -d alpine sleep 120
    CLI->>D: Petición por /var/run/docker.sock
    D->>C: Pide crear e iniciar contenedor
    C->>R: Invoca a runC
    R->>K: Crea namespaces + cgroups y arranca sleep 120
    Note over R: runC termina al instante
    C-->>K: El shim queda cuidando logs y exit code
```

Compruébalo en vivo en tu máquina (2 minutos):

```bash
docker run -d --name mirador --memory="64m" --cpus="0.5" alpine sleep 120
ps -ef | grep -E "dockerd|containerd|sleep 120" | grep -v grep
docker top mirador
docker rm -f mirador
```

- Verás a `dockerd`, `containerd`, un `containerd-shim` exclusivo para `mirador` y el proceso `sleep 120` corriendo como un proceso normal de Linux (`runC` ya desapareció porque solo construye la jaula y sale).
- Si una app intenta escribir archivos en disco (`touch /tmp/hola`), Docker los guarda en una **capa escribible superior** (*Copy-on-Write*) sin modificar jamás la imagen base (`docker diff <nombre>` te muestra `A` agregado, `C` modificado, `D` borrado).

---

### 4. Preparar tu carpeta de prácticas del curso

Todo el código listo para practicar este bloque vive dentro de **`practicas/01-docker/`** en este mismo repositorio:

```bash
# Clona el repo en tu carpeta personal Linux (~) y verifica el entorno
cd ~
git clone https://github.com/GaelRomero28/curso-docker-k8s.git
cd curso-docker-k8s
bash practicas/00-entorno/verificar-entorno.sh

# Entra a la carpeta de prácticas del Bloque 1
cd practicas/01-docker
ls -la
```

> *(Nota sobre registries y seguridad: en empresas las imágenes se suben a un **Registry privado** —como Harbor, GitLab Registry o AWS ECR; algunos laboratorios usan un emulador local como `floci`—. Además, pertenecer al grupo `docker` permite controlar todos los contenedores a través de `/var/run/docker.sock`, por lo que nunca debes montar ese socket dentro de contenedores sin necesidad estricta).*

---

## S2 Pulido — Cómo crear tu propio `Dockerfile` (de simple a seguro multi-stage)

![Dockerfile Seguro: Caché de capas, Multi-stage y USER 10001](./assets/06-dockerfile-multistage-y-seguridad.jpg)

### 1. Primero gatea antes de correr: Un `Dockerfile` mínimo de 7 líneas

Antes de hacer *multi-stage builds* y escaneos automáticos, entiende qué hace un `Dockerfile` básico para una API en Python:

```dockerfile
FROM python:3.12-alpine         # 1. Imagen base ligera con versión fija (NUNCA :latest)
WORKDIR /app                    # 2. Carpeta de trabajo adentro del contenedor
COPY requirements.txt .         # 3. Copiamos dependencias PRIMERO (aprovecha caché)
RUN pip install --no-cache-dir -r requirements.txt
COPY . .                        # 4. Copiamos nuestro código al final (cambia seguido)
EXPOSE 8000                     # 5. Documenta el puerto (no abre puertos solo)
CMD ["python", "-m", "gunicorn", "-b", "0.0.0.0:8000", "app:app"]  # 6. Escucha en 0.0.0.0 (exec form)
```

**Dos reglas que salvan horas de frustración:**
1. **Siempre crea `.dockerignore`** junto al `Dockerfile` (`.git`, `.env`, `.venv/`, `__pycache__/`, `*.log`) para no meter contraseñas ni basura dentro de la imagen.
2. **Usa formato JSON (`["..."]`) en `CMD` / `ENTRYPOINT`:** así tu aplicación es el `PID 1` y recibe el aviso de apagado limpio (`SIGTERM`) cuando haces `docker stop`, en lugar de esperar 10 segundos y morir de golpe (`SIGKILL`).

---

### 2. Por qué hacemos `Multi-stage` + `USER 10001` + Gates (`trivy`)

El `Dockerfile` básico anterior funciona, pero deja herramientas de compilación adentro y corre como **`root` (`UID 0`)**. En producción aplicamos la regla de oro:

> **Construye como `root` en la etapa `builder`, pero entrega solo el resultado limpio en una etapa `final` corriendo como usuario numérico sin privilegios (`USER 10001`).**

Ejemplo unificado en Python (mismo patrón usado en la app del laboratorio):

```dockerfile
# --- ETAPA 1: BUILDER (compila paquetes en wheels) ---
FROM python:3.12-alpine AS builder
WORKDIR /build
COPY requirements.txt .
RUN pip wheel --no-cache-dir --wheel-dir /wheels -r requirements.txt

# --- ETAPA 2: FINAL (solo lo necesario para correr, sin compiladores) ---
FROM python:3.12-alpine
WORKDIR /app
COPY --from=builder /wheels /wheels
COPY requirements.txt .
RUN pip install --no-cache-dir --no-index --find-links=/wheels -r requirements.txt \
 && rm -rf /wheels requirements.txt
COPY . .
EXPOSE 8000
HEALTHCHECK --interval=10s --timeout=3s CMD wget -qO- http://127.0.0.1:8000/healthz || exit 1
USER 10001
CMD ["python", "-m", "gunicorn", "-b", "0.0.0.0:8000", "app:app"]
```

*(Nota: verifica el puerto real que escucha tu app en el laboratorio — por ejemplo `8000` u `8080` — y asegúrate de que `HEALTHCHECK` y `-p` apunten al mismo puerto. Si tu imagen base usa `-slim` en vez de `-alpine` y no incluye `wget`, usa `python3 -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/healthz')"`).*

---

### 3. Comandos clave de S2 (ejecutables directo en `practicas/01-docker/`)

```bash
cd ~/curso-docker-k8s/practicas/01-docker

# 1. Comparar la etapa builder vs la imagen final segura
docker build -f Dockerfile.seguro --target builder -t demo-builder:v1 .
docker build -f Dockerfile.seguro -t demo-segura:v1 .
docker images | grep demo-

# 2. Comprobar que NO corre como root
docker inspect -f '{{.Config.User}}' demo-segura:v1      # Esperado: 10001
docker run --rm demo-segura:v1 id                        # Esperado: uid=10001

# 3. Levantar y comprobar salud (/healthz)
docker run -d --name segura -p 18080:8000 demo-segura:v1
sleep 8
docker inspect -f '{{.State.Health.Status}}' segura      # Esperado: healthy
curl -s http://localhost:18080/healthz
docker rm -f segura

# 4. Gates de seguridad: si encuentra HIGH o CRITICAL, devuelve exit=1 y bloquea el CI/CD
trivy image --severity HIGH,CRITICAL --exit-code 1 demo-segura:v1; echo "exit=$?"
trivy fs --scanners secret,misconfig --exit-code 1 .; echo "exit=$?"
```

*(Tip: si en Oracle Linux 9 algún script falla con `No such file or directory: 'python'`, crea el enlace `sudo ln -sf /usr/bin/python3 /usr/local/bin/python` una sola vez).*

---

## S3 Pulido — Redes, Volúmenes y Docker Compose sin confusiones

![Redes Aisladas, Volúmenes Persistentes y Docker Compose](./assets/07-redes-volumenes-y-compose.jpg)

### 1. Qué resuelve `Docker Compose`
En cuanto tienes **3 contenedores** (`proxy` + `api` + `db`), correr comandos `docker run` largos a mano se vuelve frágil. **`compose.yaml`** guarda toda esa arquitectura en un archivo versionable en Git.

### 2. Las 3 ideas esenciales de S3
1. **Redes aisladas:**
   - La red por defecto (`docker0`) **NO** traduce nombres de contenedores.
   - En redes creadas por ti (`docker network create`) o por `docker compose`, Docker activa su **DNS interno (`127.0.0.11`)**: `api` alcanza a `db` llamando simplemente a `db:5432`.
   - `proxy` vive solo en `frontend`; `db` solo en `backend`; **`api` vive en ambas como puente**, así un atacante que comprometa `proxy` no puede saltar directo a `db`.
2. **Persistencia (`Named Volume` vs `Bind Mount` vs `tmpfs`):**
   - Los contenedores son desechables; las bases de datos usan **Named Volumes** (`pgdata:/var/lib/postgresql/data`).
   - `docker compose down` apaga contenedores y redes **conservando los volúmenes**; `docker compose down -v` **borra los datos** (úsalos con precaución).
3. **Puertos (`127.0.0.1` vs `0.0.0.0` y colisiones):**
   - Dentro de sus contenedores, 10 servicios distintos pueden escuchar en el puerto `8000` sin chocar (tienen redes aisladas).
   - Solo chocan en tu PC si mapeas dos contenedores al mismo puerto izquierdo de `-p`.

---

## Tu Turno (Retos sin copiar y pegar)

1. **Reto S1:** Levanta un contenedor `alpine` llamado `mi-reto` con límite de `32m` de RAM que duerma `60` segundos, entra a crear un archivo `/tmp/marca.txt`, verifica con `docker diff mi-reto` qué letra aparece delante de `/tmp/marca.txt`, y bórralo.
2. **Reto S2:** Escribe desde cero un `.dockerignore` y un `Dockerfile` de 6–8 líneas para un `index.html` servido con `nginxinc/nginx-unprivileged:1.27-alpine` (ya corre sin `root`), constrúyelo como `mi-sitio:v1`, verifícalo con `trivy image --severity HIGH,CRITICAL mi-sitio:v1` y ábrelo en `http://localhost:8090`.
3. **Reto S3:** Levanta una base Postgres en Compose, crea una tabla, corre `docker compose down` (**sin `-v`**), vuelve a correr `docker compose up -d` y comprueba que tu tabla sigue ahí.

---

## Checkpoint Rápido (5 preguntas de comprobación)

1. **Si modificas `app.py` en tu carpeta local, ¿un contenedor que ya estaba corriendo refleja el cambio automáticamente?**
2. **¿Por qué `CMD python app.py` tarda 10 segundos en detenerse con `docker stop` mientras `CMD ["python", "app.py"]` responde al instante?**
3. **Si tu app escucha en `127.0.0.1:8000` dentro del contenedor y corres `docker run -p 8000:8000 mi-app`, ¿por qué falla al entrar desde tu navegador?**
4. **¿Qué diferencia hay entre `docker compose down` y `docker compose down -v`?**
5. **¿Por qué preferimos `USER 10001` en vez de `USER appuser` o dejar `root`?**

<details>
<summary>Ver respuestas explicadas</summary>

1. **No** (a menos que montes un *bind mount* en desarrollo). La imagen es una fotografía congelada al momento del `docker build`; debes reconstruir (`docker build` o `docker compose up -d --build`) y recrear el contenedor.
2. Porque `CMD python app.py` envuelve el comando en `/bin/sh -c`, y `sh` no reenvía la señal `SIGTERM` a Python; al cumplirse 10 s, Docker envía `SIGKILL` forzoso. Con la forma *exec* `["python", "app.py"]`, tu app es `PID 1` y recibe `SIGTERM`.
3. Porque `127.0.0.1` dentro del contenedor significa "solo accesible desde adentro del mismo contenedor". Debe escuchar en `0.0.0.0:8000` para aceptar tráfico que llega por el mapeo `-p`.
4. `down` elimina contenedores y redes pero **conserva** los volúmenes con tus datos; `down -v` **también destruye los volúmenes** y borra la base de datos.
5. Para reducir el daño si comprometen el contenedor (`UID != 0`), y usar un número (`10001`) permite que políticas como `runAsNonRoot` en Kubernetes validen de inmediato que no es `root` sin tener que resolver nombres en `/etc/passwd`.

</details>
