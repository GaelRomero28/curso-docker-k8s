# Docker 01 — Arquitectura Interna, Kernel y Entorno Sin Mitos

> **Para qué sirve esta guía:** Aunque ya viste Docker en `S1–S3`, cuando te toque **enseñarlo** los alumnos siempre preguntan *"¿qué diferencia hay con una máquina virtual?"*, *"¿dónde corre Docker si estoy en Windows?"* y *"¿qué pasa exactamente cuando escribo `docker run`?"*. Aquí tienes la base técnica limpia y lista para explicar desde cero.

![Cómo funciona Docker por dentro](./assets/05-docker-engine-y-ciclo-vida.jpg)

---

## 1. El Problema Real: Máquina Virtual (Hipervisor) vs. Contenedor

### 🎯 La analogía que nunca falla en clase
- **Máquina Virtual (`VM`):** Es construir una **casa independiente** para cada familia. Cada casa lleva sus propios cimientos, instalación eléctrica, plomería y techo (**cada VM arranca un Sistema Operativo completo con su propio kernel**). Pesa gigas, tarda minutos en encender y desperdicia RAM.
- **Contenedor (`Docker`):** Es un **edificio de departamentos**. Todos los departamentos comparten los mismos cimientos (**un solo kernel Linux del servidor**), pero cada departamento tiene puerta con llave (**`namespaces`**) y medidor independiente de luz y agua (**`cgroups`**).

| Criterio | Máquina Virtual (VM) | Contenedor (Docker) |
| --- | --- | --- |
| **Qué virtualiza** | Hardware completo + SO entero | Solo el proceso y su entorno de ejecución |
| **Kernel** | 1 kernel por cada VM | Comparte **1 solo kernel Linux** del host |
| **Arranque** | Segundos / minutos | Milisegundos / < 1 segundo |
| **Consumo RAM base** | Alto (GBs extra solo del SO huésped) | Mínimo (solo tu proceso y sus librerías) |
| **Aislamiento** | Mayor (hardware virtualizado) | A nivel de proceso Linux (`namespaces` + `cgroups`) |

> **Pregunta trampa de alumno:** *"¿Entonces un contenedor es más seguro que una VM por defecto?"*  
> **Respuesta:** **No.** Como todos los contenedores comparten el mismo kernel Linux, si un atacante escapa del contenedor siendo `root`, compromete el servidor. Por eso en este curso aplicamos endurecimiento desde el día 1 (`USER 10001`, imágenes mínimas y escaneo con `trivy`).

---

## 2. Cómo aísla Linux un contenedor (`namespaces` + `cgroups`)

Un contenedor **no es magia**: es un proceso normal de Linux al que el kernel le aplica dos mecanismos:

```mermaid
flowchart TD
    HOST["Kernel Linux del Servidor"] --> NS["Namespaces (¿Qué puede ver?)"]
    HOST --> CG["Cgroups (¿Cuánto puede gastar?)"]
    NS --> CONT["Contenedor aislado"]
    CG --> CONT
```

### A. `namespaces` ("los lentes de realidad virtual" — qué puede ver)
- **`pid`:** Dentro del contenedor, tu app cree ser el único proceso (`PID 1`); afuera en el servidor tiene otro número real (ej. `4820`).
- **`net`:** Cada contenedor tiene su propia tarjeta virtual (`eth0`), su propia IP y sus propios **65,535 puertos** (`localhost` del contenedor ≠ `localhost` de tu laptop).
- **`mnt`:** Ve su propio árbol de carpetas (`/`), aislado del disco de tu servidor.
- **`uts`:** Tiene su propio `hostname` (el ID del contenedor).
- **`ipc` / `user`:** Aíslan memoria compartida y mapeo de usuarios.

### B. `cgroups` ("el presupuesto de recursos" — cuánto puede gastar)
Controlan **RAM máxima** (`--memory`), **CPU** (`--cpus`), **procesos** (`--pids-limit`) y disco.  
Si una app tiene fuga de memoria y supera su límite, el kernel mata **solo ese contenedor** (**`OOMKilled`**) sin tumbar el servidor completo.

---

## 3. Qué pasa por dentro al ejecutar `docker run` (Las 4 Piezas)

Cuando corres `docker run -d --name mirador alpine sleep 300`, no es un único programa el que trabaja. Hay **4 piezas pasándose la estafeta**:

```mermaid
sequenceDiagram
    actor U as Usuario
    participant CLI as docker (CLI)
    participant D as dockerd (Daemon)
    participant C as containerd
    participant S as containerd-shim
    participant R as runC (OCI)
    participant K as Contenedor (PID)

    U->>CLI: docker run -d --name mirador alpine sleep 300
    CLI->>D: Petición REST por /var/run/docker.sock
    D->>D: Verifica/descarga imagen alpine
    D->>C: Solicita crear e iniciar contenedor (gRPC)
    C->>S: Lanza un shim dedicado para mirador
    S->>R: Invoca a runC
    R->>K: Crea namespaces + cgroups y arranca sleep 300
    Note over R: runC termina al instante
    S-->>K: Queda como padre del proceso (logs y exit code)
```

1. **`docker` (CLI — el mesero):** Solo traduce tu comando a una petición HTTP/REST hacia `/var/run/docker.sock`.
2. **`dockerd` (el gerente):** Servicio en segundo plano (`systemctl status docker`). Gestiona imágenes, redes, volúmenes y envía la orden a `containerd` por gRPC.
3. **`containerd` + `containerd-shim` (el supervisor):** `containerd` gestiona el ciclo de vida estándar (el mismo motor que luego usa Kubernetes). Para cada contenedor lanza una "niñera" (`containerd-shim`) que captura logs y código de salida; por eso el contenedor puede seguir vivo aunque reinicies `dockerd`.
4. **`runC` (el instalador relámpago):** Habla directo con el kernel Linux, crea los `namespaces` y `cgroups`, arranca `sleep 300` **y desaparece en ese instante**.

### Mini-Lab de 2 minutos para demostrarlo en vivo
```bash
docker run -d --name mirador --memory="64m" --cpus="0.5" alpine sleep 300
ps -ef | grep -E "dockerd|containerd|sleep 300" | grep -v grep
docker top mirador
docker rm -f mirador
```
- **Qué señalas en pantalla:** `dockerd` y `containerd` están vivos, existe un `containerd-shim-runc-v2` padre de `sleep 300`, **`runC` ya no aparece** porque murió tras crearlo, y en `docker top mirador` ves el PID real del host vs el `PID 1` interno.

---

## 4. El Entorno Real en Windows (`WSL2` + `Oracle Linux 9.5`) — Tropiezos que debes anticipar

En la bitácora del curso salieron errores reales de entorno que frenan a cualquier alumno el día 1. Explícalos antes de empezar:

1. **¿Dónde estoy parado? (PowerShell vs WSL2):**
   - Los contenedores Linux necesitan un **kernel Linux**. En Windows, eso vive dentro de **WSL2** (en nuestro curso, **Oracle Linux 9.5**).
   - **Regla de oro:** Antes de clonar cualquier repositorio, corre `cd ~ && pwd`. Si `pwd` muestra `/mnt/c/Windows/System32`, `git clone` fallará con `Permission denied`.
2. **¿Por qué activamos `systemd=true` en `/etc/wsl.conf`?**
   - Porque `dockerd` y `containerd` son servicios del sistema administrados por `systemd` (`PID 1`). Sin `systemd=true`, `sudo systemctl start docker` falla.
3. **¿Por qué `sudo usermod -aG docker $USER` es delicado?**
   - El socket `/var/run/docker.sock` tiene permisos `srw-rw---- root docker`. Pertenecer al grupo `docker` te permite correr `docker` sin `sudo`, **pero equivale a tener permisos de `root` en esa máquina**. Por eso **jamás** debes montar `/var/run/docker.sock` dentro de un contenedor de producción sin control estricto.
4. **Python del servidor (`3.9.25`) vs Python del contenedor (`3.12`):**
   - Oracle Linux 9 trae `python3` (`3.9.25`) instalado en el host (y no trae el alias `python`, por eso scripts como `gate_secretos.py` pueden pedir `sudo ln -s /usr/bin/python3 /usr/local/bin/python`).
   - Tu contenedor puede usar `FROM python:3.12-alpine` **sin instalar Python 3.12 en tu laptop**: ese Python vive encapsulado adentro de las capas de la imagen.
5. **¿Qué pinta `floci` en `S1` y `S2`?**
   - Igual que en Kubernetes, `floci` es un emulador local de AWS (por ejemplo para simular un Registry privado o servicios cloud sin internet/tarjeta). **No es parte de Docker Engine.** Si estás enseñando Docker puro desde cero, primero domina imágenes, redes y Compose localmente sin meter `floci`.

---

## Siguiente paso

Pasa a [`DOCKER-02-DE-CERO-A-DOMINAR-S1-S3.md`](./DOCKER-02-DE-CERO-A-DOMINAR-S1-S3.md) para recorrer **Capas, `Dockerfile` Multi-stage, Redes, Volúmenes y Docker Compose** de principio a fin.
