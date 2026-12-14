# Mejoras al Playbook del Instructor (`Playbook Propio`)

> Este documento complementa el archivo `Playbook Propio — Guía para Impartir Capacitación (Docker & K8s)` con los ajustes necesarios para enseñar a un grupo con **0 conocimiento previo** sin tropiezos de sincronización.

---

## 1. Decisiones estructurales urgentes antes de dar el curso

### A. Unificar los 2 kits en un solo estándar
Actualmente el material mezcla dos convenciones:
- **Guías `S1–S5`:** repo `kpb`, perfil minikube `flota-lab`, namespaces `flota-dev` / `flota-qa` / `flota-prod`, imagen `flota-api:segura`, puerto `8080`, carpetas `ejercicios/s04..s09`.
- **Playbook Propio:** repo `kit-capacitacion-docker-k8s`, perfil `mi-cluster`, namespace `demo-dev`, imagen `demo-segura:v1`, puerto `8000` (`18080:8000`).

**Acción recomendada:**
1. Elige **un solo kit oficial** para proyectar en clase y para los ejercicios del alumno.
2. Si necesitas conservar ambos, agrega una tabla de 4 líneas al inicio del Playbook indicando qué nombre cambia entre el kit de clase y el repo de tareas.

### B. Limpiar contenido personal del material para alumnos
Antes de compartir las páginas `S1–S5` con alumnos principiantes:
- Quita nombres/rutas personales de bitácora (`gs.romero`, `SISOPERACION15`, `k8s-proyecto-base-gael`).
- Desmarca los checkboxes `[x]` de `S2` y reemplaza las celdas `*pendiente*` por plantillas limpias `(tu resultado aquí)`.
- Deja `02 Bitácora` como **Anexo de Troubleshooting del Instructor / Referencia**.

### C. Aclarar la numeración de sesiones (`36 h = 12 sesiones de 3 h`)
En `03 Mapa del Curso`:
- Elimina o marca claramente como *"temario original de 2 h"* las menciones a `S14`, `S15` y explica por qué las carpetas del repo dicen `s04`, `s06`, `s08`, `s09` cuando las guías son `S1–S5`. Eso evita que el alumno crea que le faltan archivos o módulos.

---

## 2. Guion sugerido de tiempos por sesión de 3 horas (para nivel 0)

| Tramo | Tiempo | Qué hacer en clase | Por qué funciona con nivel 0 |
| --- | --- | --- | --- |
| **1. Gancho + Victoria rápida** | `0:00 – 0:25` | Analogía corta + 1 demo donde el alumno corre algo que funciona en 5 min (`nginx`, `pod`, etc.). | Baja la ansiedad inicial antes de entrar a arquitectura interna. |
| **2. Concepto guiado** | `0:25 – 1:05` | Explicar 3–4 conceptos máximo + diagrama Mermaid + lectura en vivo de archivos (`Dockerfile` / YAML). | Evita bombardear con 15 siglas seguidas. |
| **3. Descanso** | `1:05 – 1:15` | Pausa de 10 min. | — |
| **4. Lab guiado paso a paso** | `1:15 – 2:10` | Ejecutar en vivo explicando **qué hace cada flag** y mostrando la salida esperada antes de correrlo. | El alumno sabe distinguir éxito vs. error. |
| **5. Reto sin plantilla (en parejas)** | `2:10 – 2:40` | Dar un reto pequeño sin comandos para copiar/pegar (ej. cambiar puerto, arreglar etiqueta rota, validar `trivy`). | Detecta si realmente entendieron o solo copiaron comandos. |
| **6. Cierre + Quiz + Dudas** | `2:40 – 3:00` | Responder 3–5 preguntas en grupo y documentar errores reales del día en el acordeón. | Consolida el modelo mental. |

---

## 3. Puente obligatorio faltante para Lecciones 17+ (`S6–S8`)

El `Playbook` termina en la Lección 16 y menciona *"Lecciones 17+: ConfigMaps/Secrets, Rollbacks, Ingress y Almacenamiento"*. Para que un principiante no sienta un hueco al pasar de S5 a DevSecOps/Observabilidad, este debe ser el orden exacto del bloque siguiente:

1. **Lección 17 — `ConfigMap` y `Secret` (adiós valores fijos en el YAML):**
   - Conexión directa con Docker: reemplazan el archivo `.env` y `-e`.
   - Mostrar que `Secret` usa Base64 (codificado, **NO** cifrado) y por qué luego entra `kubeseal`.
2. **Lección 18 — Cómo entra tráfico desde fuera (`ClusterIP` vs `NodePort` vs `LoadBalancer` vs `Ingress`):**
   - Conectar el `addon ingress` y `metallb` que ya activaron en la Lección 10 (`crear-cluster.sh`), pero aún no usaron.
3. **Lección 19 — Cero caídas reales (`Liveness` vs `Readiness` probes + `RollingUpdate` + `Rollback`):**
   - Conectar el `HEALTHCHECK` de Docker (S1/S2) con las sondas de Kubernetes (`readinessProbe` = cuándo darle tráfico, `livenessProbe` = cuándo reiniciarlo) y practicar `kubectl rollout undo`.
4. **Lección 20 — Persistencia real en K8s (`PV`, `PVC`, `StorageClass`):**
   - Conectar el `Named Volume` de Docker (S3) con el `PVC` generado en `StatefulSet` (S5).

---

## 4. Tres adiciones al "Acordeón de Emergencias en Clase"

Sumar estos 3 casos reales detectados en la revisión del material actual:

| Lo que dice la pantalla | Por qué pasó | Cómo destrabarlo en 30 s |
| --- | --- | --- |
| `Error from server (NotFound): pods "kube-apiserver-minikube" not found` | El perfil de minikube se llama `flota-lab` o `mi-cluster`, no `minikube`. | Usar selector por etiqueta: `kubectl describe pod -n kube-system -l component=kube-apiserver`. |
| `Error from server (Forbidden): ... violates PodSecurity "restricted:latest"` al usar `nginx` | La imagen `nginx` estándar arranca como `root` (`UID 0`) en un namespace que ya tiene `PSS restricted`. | Usar `nginxinc/nginx-unprivileged:1.27-alpine` o una imagen propia con `USER 10001` y `securityContext` restringido. |
| `target stage "builder" could not be found` | El `Dockerfile` definió `AS build` (o viceversa) pero el comando `docker build --target` usó otro nombre. | Revisar la primera línea `FROM ... AS <nombre>` del `Dockerfile` antes de pasar `--target`. |
