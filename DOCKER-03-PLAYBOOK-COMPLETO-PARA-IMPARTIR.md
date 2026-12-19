# Docker 03 — Playbook Completo para Impartir Docker (Lecciones 0 a 8)

> **Cómo usar este Playbook:** Es el espejo exacto de [`K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`](./K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md) para la **primera mitad de tu curso (Bloque 1: Docker)**. Incluye el guion de voz alta, analogías, qué dibujar en el pizarrón, demos comentadas, preguntas difíciles de alumnos y retos prácticos.

---

## Convención Unificada del Bloque 1

- **Carpeta de trabajo local:** [`./practicas/01-docker/`](./practicas/01-docker/) (archivos ejecutables listos en este repo, comentados línea por línea en [`DOCKER-04-PLANTILLAS-DOCKERFILE-Y-COMPOSE.md`](./DOCKER-04-PLANTILLAS-DOCKERFILE-Y-COMPOSE.md)). Scripts de entorno en [`./practicas/00-entorno/`](./practicas/00-entorno/).
- **Imagen segura de clase:** `demo-segura:v1` (Python + Flask/Gunicorn escuchando en `0.0.0.0:8000`, `USER 10001`). *(Equivale a `flota-api:segura` en tu curso de oficina).*
- **Puertos de prueba:** En tu laptop `18080:8000` (y `18081:80` para el proxy NGINX, evitando chocar con el puerto `80` en Windows).
- **Redes y volumen:** `red-frontend`, `red-backend`, volumen `datos_db`. *(Equivalen a `fa-frontend`, `fa-backend` y `pgdata`).*

---

## Mapa Narrativo del Bloque 1 (Lecciones 0 a 8)

```mermaid
flowchart TD
    L0["0. Supervivencia WSL2/Terminal"] --> L1["1. VM vs Contenedor"]
    L1 --> L2["2. Motor Docker (run)"]
    L2 --> L3["3. Capas y Ciclo de Vida"]
    L3 --> L4["4. Tu primer Dockerfile"]
    L4 --> L5["5. Multi-stage + No-Root + Trivy"]
    L5 --> L6["6. Redes y Puertos"]
    L6 --> L7["7. Volúmenes Persistentes"]
    L7 --> L8["8. Compose + Puente a K8s"]
```

---

## Lección 0 — Supervivencia Mínima en Terminal y WSL2

### 🎯 Idea clave en 15 segundos
> "Antes de tirar el primer comando de Docker, quitamos los 5 tropiezos de terminal, rutas y permisos que frenan al 90% de la gente el día 1."

### 🗣️ Qué explicar antes de empezar
1. En Windows + WSL2 abran su distro **Linux** (Oracle Linux 9 / Ubuntu), **no** PowerShell ni CMD.
2. **Regla de oro:** Siempre `cd ~ && pwd`. Si dice `/mnt/c/Windows/System32`, Windows bloquea escrituras y `git clone`.
3. Verificar `systemd` y que Docker responde (`Client` y `Server`).
4. Si `git clone` pide clave en GitLab/GitHub por HTTPS, se usa **Personal Access Token (PAT)** (o llave SSH si el puerto 22 está abierto).
5. Si en Oracle Linux 9 un script llama `python` a secas y falla, se arregla con `sudo ln -s /usr/bin/python3 /usr/local/bin/python`.

### 💻 Demo de arranque (2 min)
```bash
cd ~ && pwd                      # Salida esperada: /home/<tu-usuario>
ps -p 1 -o comm=                 # Salida esperada: systemd
docker version                   # Deben salir Client Y Server
docker info | grep -i storage    # Salida esperada: overlay2 u overlayfs
```
- *Si sale `permission denied`:* `sudo usermod -aG docker $USER`, cerrar y reabrir la terminal.

---

## Lección 1 — El Problema Real: VM vs. Contenedor (`namespaces` + `cgroups`)

### 🎯 Idea clave en 15 segundos
> "Un contenedor no es una máquina virtual chiquita: es un **proceso normal de Linux** al que el kernel le limita **qué puede ver (`namespaces`)** y **cuánto puede gastar (`cgroups`)**."

### 🗣️ Qué dibujar en el pizarrón
- **Izquierda (VMs):** 3 casas separadas (cada una con cimientos/kernel propio → ~4.5 GB RAM, minutos para encender).
- **Derecha (Contenedores):** 1 edificio de departamentos (comparten cimientos/kernel Linux; cada app lleva su Python 3.12 o Python 3.8 aislado → ~150 MB RAM, <1 segundo).

### 💻 Demo en vivo (2 min)
```bash
docker run -d --name demo-l1 --memory="64m" --cpus="0.5" alpine sleep 120
docker exec demo-l1 ps aux       # Adentro cree ser PID 1
docker exec demo-l1 hostname      # Hostname aislado
ps -ef | grep "sleep 120" | grep -v grep   # Afuera es un proceso normal Linux
docker rm -f demo-l1
```

### ❓ Pregunta típica de alumno
- ***"¿Si comparten el kernel, un contenedor es menos seguro que una VM?"*** → *"Sí, el aislamiento es menor por defecto; por eso nunca los corremos como `root`, recortamos paquetes y escaneamos con `trivy`."*

---

## Lección 2 — Qué Pasa Por Dentro al Correr `docker run`

### 🎯 Idea clave en 15 segundos
> "Cuando escribes `docker run`, tú no creas el contenedor: el mesero (`docker` CLI) le pasa el pedido al gerente (`dockerd`), que llama al supervisor (`containerd-shim`), que usa un instalador relámpago (`runC`)."

### 🗣️ Qué explicar
Apóyate en la lámina [`./assets/05-docker-engine-y-ciclo-vida.jpg`](./assets/05-docker-engine-y-ciclo-vida.jpg) y recorre los 4 actores (`CLI` → `/var/run/docker.sock` → `dockerd` → `containerd + shim` → `runC`).

### 💻 Demo en vivo (ver que `runC` ya desapareció)
```bash
docker run -d --name mirador alpine sleep 300
ps -ef | grep -E "dockerd|containerd|sleep 300" | grep -v grep
docker top mirador
docker rm -f mirador
```
- **Qué señalar en pantalla:** El proceso padre de `sleep 300` es `containerd-shim-runc-v2`, y `runC` ya terminó su trabajo y salió.

---

## Lección 3 — Imagen, Capas y Ciclo de Vida (`create → start → stop → rm`)

### 🎯 Idea clave en 15 segundos
> "Una **imagen** es el molde de solo lectura; un **contenedor** es ese molde más una hojita escribible encima. Los contenedores son ganado, no mascotas."

### 🗣️ Qué explicar
- Relación **1 imagen → N contenedores**.
- Límite `128` capas en `overlay2` (ideal `5–15`).
- `docker diff` (qué escribió este contenedor) vs `docker system df` (cuánto disco usa todo Docker).

### 💻 Demo en vivo
```bash
docker create --name demo-ciclo alpine sh -c "touch /tmp/hola && sleep 60"
docker start demo-ciclo
docker diff demo-ciclo          # Salida esperada: A /tmp/hola
docker stop demo-ciclo          # Sigue visible en "docker ps -a" (capa RW intacta)
docker rm demo-ciclo            # Borra capa RW; la imagen alpine queda intacta
docker system df
```

---

## Lección 4 — Diseñar un `Dockerfile` Desde Cero (y Entender Caché y Puertos)

### 🎯 Idea clave en 15 segundos
> "Un `Dockerfile` se lee de arriba hacia abajo; si cambias la línea 3, rompes la caché de la 3 hasta el final."

### 🗣️ Qué explicar
- Las 5 preguntas antes de escribirlo (versión fija sin `:latest`, compilación, orden de dependencias, escuchar en `0.0.0.0`, `CMD` en formato JSON `["..."]` para recibir `SIGTERM`).
- `.dockerignore` obligatorio (para no meter `.git` ni `.env` a la imagen).
- `EXPOSE 8000` (solo documentación) vs `-p 18080:8000`.

### 💻 Demo en vivo (construir, probar y demostrar el error de caché/reconstrucción)
```bash
# Usando los archivos de DOCKER-04 (Dockerfile.basico + app.py)
docker build -f Dockerfile.basico -t mi-api:v1 .   # ¡No olvidar el punto "."!
docker run -d --name api1 -p 18080:8000 mi-api:v1
curl http://localhost:18080/healthz                # Salida esperada: {"status":"ok"}

# Demostrar que editar app.py NO cambia el contenedor vivo hasta reconstruir:
docker rm -f api1
docker build -f Dockerfile.basico -t mi-api:v1 .
```

### ❓ Pregunta típica de alumno
- ***"¿Por qué no funciona si pongo `app.py` con `127.0.0.1:8000`?"*** → *"Porque `127.0.0.1` dentro del contenedor es el `localhost` privado del contenedor; desde tu laptop nadie puede entrar ahí. Siempre se escucha en `0.0.0.0`."*

---

## Lección 5 — Multi-stage Build, `USER 10001` y Gates DevSecOps (`trivy`)

### 🎯 Idea clave en 15 segundos
> "Regla de oro: **construye como `root` en `builder`, corre como usuario numérico sin privilegios (`10001`) en `final`**."

### 🗣️ Qué explicar
Apóyate en la lámina [`./assets/06-dockerfile-multistage-y-seguridad.jpg`](./assets/06-dockerfile-multistage-y-seguridad.jpg).
- Comparar **antipatrón** (1 etapa, `:latest`, corre como `root`, llena de CVEs) vs **multi-stage seguro** (`builder` con `wheels` → `final` limpia + `USER 10001` + `HEALTHCHECK`).
- Por qué `USER 10001` numérico (para que Kubernetes `runAsNonRoot` lo valide sin fallar).
- Cómo `docker tag` + `docker push` + `trivy --exit-code 1` actúan como aduana antes de pasar a Kubernetes.

### 💻 Demo en vivo
```bash
# 1. Comparar tamaño: antipatrón vs etapa builder vs imagen final segura
docker build -f Dockerfile.antipatron -t demo-mala:latest .
docker build -f Dockerfile.seguro --target builder -t demo-builder:v1 .
docker build -f Dockerfile.seguro -t demo-segura:v1 .
docker images | grep demo-

# 2. Verificar que NO corre como root
docker inspect -f '{{.Config.User}}' demo-segura:v1    # Esperado: 10001
docker run --rm demo-segura:v1 id                     # Esperado: uid=10001

# 3. Verificar HEALTHCHECK integrado
docker run -d --name segura -p 18080:8000 demo-segura:v1
sleep 8
docker ps --filter name=segura                        # Debe mostrar (healthy)
docker rm -f segura

# 4. Gate de seguridad con Trivy (0 HIGH/CRITICAL = exit 0)
trivy image --severity HIGH,CRITICAL --exit-code 1 demo-segura:v1; echo "exit=$?"
trivy fs --scanners secret,misconfig --exit-code 1 .; echo "exit=$?"
```

---

## Lección 6 — Redes Aisladas, Puertos y Contención (`proxy → api → db`)

### 🎯 Idea clave en 15 segundos
> "Regla de 1 responsabilidad por contenedor. En tu red por defecto (`docker0`) no hay DNS; en tus propias redes sí (`127.0.0.11`), y así aislamos la base de datos."

### 🗣️ Qué dibujar
Usa la parte superior de [`./assets/07-redes-volumenes-y-compose.jpg`](./assets/07-redes-volumenes-y-compose.jpg):
- `red-frontend` (`proxy` + `api`) y `red-backend` (`api` + `db`).
- Pregunta: *"Si alguien hackea `proxy` (NGINX expuesto a internet), ¿puede llegar directo a Postgres?"* → **NO**, porque no comparten red.

### 💻 Demo en vivo
```bash
docker network create red-backend
docker network create red-frontend

docker run -d --name db --network red-backend -e POSTGRES_PASSWORD=demo123 -e POSTGRES_DB=appdb postgres:16-alpine
docker run -d --name api --network red-frontend --network-alias api -p 18080:8000 demo-segura:v1
docker network connect red-backend api
docker run -d --name proxy --network red-frontend -p 18081:80 nginx:1.27-alpine

# Proxy SÍ alcanza a api por nombre DNS interno:
docker exec proxy wget -qO- http://api:8000/healthz
# Proxy NO alcanza a db (prueba de contención):
docker exec proxy wget -qO- --timeout=3 http://db:5432 || echo "BLOQUEADO: db aislado"
```

---

## Lección 7 — Persistencia Real (`Named Volume` vs `Bind Mount` vs `tmpfs`)

### 🎯 Idea clave en 15 segundos
> "El contenedor es desechable; los datos viven fuera de él en un **volumen**."

### 💻 Demo en vivo (Matar la BD y probar que el dato sobrevivió)
```bash
docker rm -f db
docker run -d --name db --network red-backend -v datos_db:/var/lib/postgresql/data -e POSTGRES_PASSWORD=demo123 -e POSTGRES_DB=appdb postgres:16-alpine
sleep 6
docker exec db psql -U postgres -d appdb -c "CREATE TABLE IF NOT EXISTS prueba(id int); INSERT INTO prueba VALUES (1);"

# Destruir el contenedor db por completo:
docker rm -f db

# Recrear usando el mismo Named Volume datos_db:
docker run -d --name db --network red-backend -v datos_db:/var/lib/postgresql/data -e POSTGRES_PASSWORD=demo123 -e POSTGRES_DB=appdb postgres:16-alpine
sleep 6
docker exec db psql -U postgres -d appdb -c "SELECT * FROM prueba;"
# Salida esperada: fila id = 1 intacta

# Limpieza manual antes de pasar a Compose
docker rm -f proxy api db
docker network rm red-frontend red-backend
```

---

## Lección 8 — `Docker Compose` Endurecido y el Puente hacia Kubernetes (`kompose`)

### 🎯 Idea clave en 15 segundos
> "`compose.yaml` vuelve declarativos tus `docker run` en Git. Es el último paso en 1 máquina antes de dar el salto a varios servidores con Kubernetes."

### 💻 Demo en vivo
```bash
# 1. Levantar todo con compose.endurecido.yaml (de DOCKER-04)
docker compose -f compose.endurecido.yaml up -d --build
docker compose -f compose.endurecido.yaml ps
curl -s http://localhost:18080/api/unidades

# 2. Demostrar persistencia con down (SIN -v)
docker compose -f compose.endurecido.yaml down
docker volume ls | grep datos_db    # ¡El volumen sigue vivo!

# 3. Puente visual hacia Kubernetes con kompose
rm -rf /tmp/kompose-out && mkdir -p /tmp/kompose-out
kompose convert -f compose.endurecido.yaml -o /tmp/kompose-out/
ls -la /tmp/kompose-out/
```
- **Cierre perfecto hacia Bloque 2 (Kubernetes):** Muestra los archivos generados por `kompose` (`Deployment`, `Service`, `PVC`) y pregunta al grupo: *"Todo esto corre increíble en **esta** laptop. ¿Qué hacemos mañana si este servidor se apaga o necesitamos 10 servidores?"* → Ahí arrancas la **Lección 9** de [`K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`](./K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md).

---

## Retos Sin Plantilla para Tus Alumnos (Bloque 1)

1. **Reto S1:** Corre un `nginx:1.27-alpine` en el puerto `9090` de tu PC con `--memory="64m"`, confirma que responde con `curl -I localhost:9090`, crea un archivo `/tmp/marca.txt` adentro y usa `docker diff` para demostrar que quedó registrado en la capa escribible.
2. **Reto S2:** Construye un `Dockerfile` para una app simple que corra con `USER 10001`, verifica con `docker run --rm <imagen> id` que no sea `root`, y pasa `trivy image --severity HIGH,CRITICAL --exit-code 1` con `exit=0`.
3. **Reto S3:** Levanta una base de datos Postgres en una red `privada` con volumen `mi_bd`, inserta una fila, borra el contenedor con `docker rm -f`, vuelve a levantarlo con el mismo volumen y demuestra que el dato sigue ahí.
