# 00. Diagnóstico Pedagógico y Plan de Mejora (Perspectiva Principiante 0 Conocimiento)

> **Veredicto ejecutivo:** El material actual **tiene muy buena base técnica y didáctica** (sobre todo los documentos `B1`, `B2` y el `Playbook Propio`), pero **para un principiante con 0 conocimiento previo todavía le falta pulir**. Hoy funciona muy bien como *apunte de refuerzo* para alguien que ya maneja terminal Linux, redes básicas y algo de desarrollo, pero haría tropezar a alguien que empieza completamente desde cero.

---

## 1. Lo que SÍ está muy bien logrado

1. **Analogías claras en `B1`, `B2` y `Playbook Propio`:**
   - Casas vs. edificio de departamentos para explicar VMs vs. Contenedores (`namespaces` = qué ve, `cgroups` = cuánto gasta).
   - Restaurante (`docker` CLI = mesero, `dockerd` = gerente, `containerd-shim` = supervisor, `runC` = instalador efímero).
   - "El Patrón y los Maistros" para Control Plane vs. Workers, y "meseros clonables / escritorio numerado / guardia por puerta / mensajero" para los workloads.
2. **Enfoque DevSecOps real desde el inicio:**
   - `USER 10001` numérico, `.dockerignore`, multi-stage builds, `trivy --exit-code 1`, `ResourceQuota`, `LimitRange`, `PSS restricted` y `PDB` no se dejan como "tema extra al final".
3. **Troubleshooting documentado con errores reales (`02 Bitácora` y `Acordeón de Emergencias`):**
   - Documenta fallos reales de Oracle Linux 9.5 + WSL2 (`python` vs `python3`, `kubeseal`, SSL corporativo en `hey`, `systemd=true` en `/etc/wsl.conf`, `No module named gunicorn`).
4. **Regla de no memorizar YAML desde cero:**
   - Enseñar `kubectl create ... --dry-run=client -o yaml` y el diagnóstico en 3 capas (`get -> describe -> logs`) es excelente práctica para principiantes.

---

## 2. Por qué todavía NO es óptimo para alguien con 0 conocimiento

### A. Faltan prerrequisitos base (Módulo 0 de supervivencia)
El material arranca en `01` y `S1` dando por hecho que el alumno ya domina:
- **Terminal Linux y WSL2:** `sudo`, `dnf`, `systemd`, `PID 1`, permisos (`srw-rw---- root docker`), enlaces simbólicos (`ln -s`), variables de entorno (`export`, `$USER`, `eval "$(...)"`), exit codes (`echo $?`), pipes (`|`), redirecciones (`>`, `>>`, `2>/dev/null`, `<<'EOF'`), regex en `grep`/`sed`.
- **Redes y web básicas:** qué es una IP, qué diferencia hay entre `localhost` (`127.0.0.1`), `0.0.0.0` y la IP interna de un contenedor, qué es un puerto, qué es DNS, cómo funciona HTTP (`curl -I`, `/healthz`).
- **Formatos y tooling:** sintaxis estricta de **YAML** (indentación por espacios, listas `-`, llaves `{}`), **JSON**, y uso básico de Git con **PAT / SSH**.

### B. Curva de arranque demasiado empinada en `S1`
- En `S1`, antes de que el alumno haya logrado correr 3 contenedores sencillos (`nginx`, `alpine`, entrar con `exec`, ver `logs`), ya se le introduce `floci aws start`, `eval "$(floci aws env -o text)"`, `gRPC`, `/var/run/docker.sock`, `overlay2` vs `overlayfs` snapshotter, `trivy`, `multi-stage`, `docker inspect -f '{{.Config.User}}'`, `healthcheck` y `upperdir/lowerdir/merged`.
- Para alguien con 0 conocimiento, esa densidad en los primeros 30 minutos genera **sobrecarga cognitiva**: copia y pega comandos sin entender qué está ocurriendo.

### C. Saltos conceptuales sin explicar antes de usarlos
- **`floci` aparece sin contexto en `01`, `S1` y `S2`:** un principiante no sabe qué es un emulador de nube, para qué lo arranca si está aprendiendo Docker, ni qué credenciales usar en `docker login <REGISTRO> -u <USUARIO>` en `S2`.
- **En `S2` falta pasar primero por un `Dockerfile` simple de 6–8 líneas** antes de saltar directo a multi-stage, wheels offline y gates de secretos/CVEs (el `Playbook` sí lo separa en Lección 4 y Lección 5, pero la guía del alumno `S1–S2` mezcla todo junto).
- **En `S4`–`S5` se mencionan `ConfigMap`, `Secret`, `Ingress`, `ClusterIP`/`LoadBalancer` y `Probes` antes de enseñarlos** (en el `Playbook` quedaron para Lecciones 17+ / S6–S8, dejando huecos mentales al ver `kompose`, `Deployment` y `Service`).

### D. Inconsistencias técnicas y mezcla de contenido Alumno vs. Instructor
Al revisar los 12 archivos completos aparecieron discrepancias concretas que confunden a un principiante:

| Archivo / Ubicación | Problema encontrado | Cómo corregirlo |
| --- | --- | --- |
| **`S1–S5` vs `Playbook Propio`** | Hay **dos repos/kits distintos mezclados**: `S1–S5` usan `~/kpb`, `flota-lab`, `flota-dev`, `flota-api:segura`, puerto `8080` y `ejercicios/s04..s09`; el `Playbook` usa `kit-capacitacion-docker-k8s`, `mi-cluster`, `demo-dev`, `demo-segura:v1` y puerto `8000`/`18080`. | Elegir **un solo kit oficial** (o añadir una tabla de equivalencia explícita) para que comandos, puertos, perfiles y namespaces coincidan al 100%. |
| **`03 Mapa` y carpetas `ejercicios/s04`, `s06`, `s08`, `s09`** | El curso se reajustó a **12 sesiones de 3 h**, pero el texto aún menciona sesiones `S14`–`S15` (de 2 h), Lecciones `1–16` y carpetas `s04/s06/s08/s09` dentro de `S2–S5`. | Aclarar en `03 Mapa` el mapeo exacto entre sesiones viejas (2 h) y sesiones actuales (3 h), o renombrar carpetas del repo. |
| **`S2` (pasos 8 vs explicación)** | El comando usa `--target build`, pero la nota explicativa abajo dice `--target builder` (`build` vs `builder`). | Unificar el nombre de la etapa a `builder` (o `build`) en todo el documento y en el `Dockerfile`. |
| **`S2` (ejemplo anotado Go vs app Python)** | El ejemplo anotado de `S2` usa **Go** (`golang:1.22-alpine`, puerto `8080`), mientras la práctica real del curso usa **Python + Gunicorn** (`app/Dockerfile`, puerto `8000` o `8080`). Además la tabla de `S2` reporta `uid=10001(flota) gid=101(flota)` mientras el `Playbook` reporta `uid=10001(appuser)`. | Usar **Python** como ejemplo anotado principal (y dejar Go como ejemplo adicional de compilación binaria), unificando UID/GID y puerto. |
| **`01` vs `B1`/`Playbook` (Python 3.9 vs 3.12)** | `01` lista `python3 3.9.25` en WSL2, pero los `Dockerfile` usan `python:3.12-alpine`. Un principiante puede creer que instaló mal Python. | Explicar explícitamente que el Python del host (`3.9.25`) es independiente del Python dentro del contenedor (`3.12`). |
| **`S1` (paso 12 `healthcheck`)** | Usa `wget -qO- http://localhost:8080/healthz` asumiendo que `wget` existe en la imagen y que la app escucha en `8080`. | Verificar en `Dockerfile` que la imagen tenga `wget` (o usar `python -c "import urllib.request..."` en imágenes `slim`) y confirmar el puerto real. |
| **`S4` (paso 4)** | Usa `kubectl describe pod -n kube-system kube-apiserver-minikube`, pero el perfil creado en el paso 2 se llama `flota-lab` (por lo que el pod es `kube-apiserver-flota-lab`). | Usar `-l component=kube-apiserver` o `kube-apiserver-flota-lab` para que no falle al copiar/pegar. |
| **`S5` (pasos 3 y 6) y `Playbook` L13** | En `S5` paso 3 se crea un Deployment con `--image=nginx`, y en el paso 6 se activa `PSS restricted`. Si el alumno vuelve a ejecutar el paso 3 después del paso 6, `nginx` estándar falla por correr como `root`. | Advertir explícitamente que `nginx` estándar corre como `root` (UID `0`) y usar `nginxinc/nginx-unprivileged:alpine` o una imagen no-root cuando `PSS restricted` esté activo. |
| **`S1–S5` (datos personales y bitácora sin limpiar)** | Contienen datos personales del autor (`gs.romero`, `SISOPERACION15`, `k8s-proyecto-base-gael`), checkboxes ya marcados (`[x]` en `S2`), y celdas con `*pendiente*`. | Separar en 3 espacios distintos: **Guía Limpia del Alumno**, **Bitácora Personal** y **Playbook del Instructor**. |
| **Falta evaluación formativa** | No hay ejercicios sin plantilla ("hazlo sin copiar") ni preguntas de comprobación rápida al final de cada bloque. | Agregar mini-retos guiados ("Reto sin red") y cuestionarios breves de 5 preguntas con respuestas explicadas. |

---

## 3. Qué archivos generados acompañan este diagnóstico

En esta misma carpeta quedaron listos los siguientes `.md` pulidos (listos para importar a Notion o usar directo en clase):

1. [`00-DIAGNOSTICO-Y-PLAN-DE-MEJORA.md`](./00-DIAGNOSTICO-Y-PLAN-DE-MEJORA.md) — Este diagnóstico y plan de correcciones.
2. [`M0-PRERREQUISITOS-LINUX-TERMINAL-Y-REDES.md`](../M0-PRERREQUISITOS-LINUX-TERMINAL-Y-REDES.md) — **Módulo 0 faltante** para alumnos con 0 experiencia en Linux, terminal, YAML, HTTP, puertos y Git.
3. [`GLOSARIO-DOCKER-K8S-DESDE-CERO.md`](../GLOSARIO-DOCKER-K8S-DESDE-CERO.md) — Glosario completo en español simple de todos los términos usados en `S1–S5`.
4. [`S1-S3-DOCKER-PULIDO-ALUMNO.md`](../S1-S3-DOCKER-PULIDO-ALUMNO.md) — **Bloque 1 (Docker) reescrito para principiantes desde cero**, con progresión gradual, corrección de inconsistencias, mini-retos y quiz de verificación.
5. [`S4-S5-KUBERNETES-PULIDO-ALUMNO.md`](../S4-S5-KUBERNETES-PULIDO-ALUMNO.md) — **Bloque 2 (Kubernetes S4–S5) reescrito para principiantes desde cero**, con ejemplos consistentes, trampa de `PSS restricted` resuelta, guía de errores y quiz de verificación.
6. [`PLAYBOOK-INSTRUCTOR-PULIDO-MEJORAS.md`](./PLAYBOOK-INSTRUCTOR-PULIDO-MEJORAS.md) — Mejoras concretas al `Playbook Propio` del instructor (unificación de kits, tiempos por sesión de 3 h, puente `ConfigMap`/`Secret`/`Ingress`/`Probes` y reglas de aula).
