# Guía de Diseño y Aprendizaje: Cómo Dominar Este Curso y Enseñarlo Sin Saltos

> **Por qué existe este documento:** Cuando aprendes Kubernetes en sesiones rápidas de 3 horas, el riesgo no es falta de comandos: es **perder el mapa mental** entre decenas de herramientas (`kubeseal`, `MetalLB`, `HPA`, `VPA`, `KEDA`, `Prometheus`, `Loki`, `Tempo`) y terminar copiando YAML sin entender *por qué*.  
> Aquí tienes **el método exacto** para estudiar hoy con menos frustración **y** la plantilla probada para diseñar tu propia capacitación para alumnos.

---

## Parte 1 — Cómo Aprender Mejor (Tu Rutina de Estudio en 4 Pasos)

Cada vez que veas un tema nuevo (por ejemplo `kubeseal`, `Canary` o `KEDA`), aplica esta regla en exactamente **4 pasos** antes de leer documentación pesada:

1. **Responde primero: *"¿Qué dolor real resuelve esto?"***  
   - Ejemplo: *"¿Para qué sirve `kubeseal`?"* → Porque `Secret` usa `Base64` (texto visible) y si subes `secret.yaml` a Git filtras contraseñas; `kubeseal` te deja guardar la clave cifrada en Git sin miedo.
2. **Graba 1 analogía humana en una sola línea:**  
   - Ejemplo: `livenessProbe` = botón de reinicio del módem; `readinessProbe` = letrero de *"Pase / Cerrado"* en la puerta del negocio.
3. **Corre el Mínimo Viable en 60 segundos (`practicas/`):**  
   - Ejecuta primero una plantilla pequeña que **SÍ funciona** (`10-blue-green.yaml`, `12-probes-hpa.yaml`), verificando el resultado esperado en `CURSO-VISUAL-INTERACTIVO.html`.
4. **Provoca 1 error controlado y explícalo en voz alta:**  
   - Cambia una ruta del `livenessProbe` a `/404`, decodifica un `Secret` con `base64 -d`, o lanza `nginx` bajo `PSS restricted`. **Cuando ves fallar algo a propósito y encuentras la pista con `describe` o `logs`, se graba 10 veces más rápido que leyendo 50 diapositivas.**

### Plan de Repaso Recomendado (5 Bloques de 30 Minutos)

| Día | Meta concreta | Material exacto para usar | Prueba de que ya lo dominas |
| --- | --- | --- | --- |
| **Día 1** | Bases Linux + Docker engine + Dockerfile seguro | `M0`, `DOCKER-01`, `S1-S3-DOCKER-PULIDO-ALUMNO.md`, Bloque 1 Web | Explicas `namespaces`/`cgroups` y por qué `COPY requirements.txt` va antes de `COPY . .`. |
| **Día 2** | Compose + K8s Control Plane + Diagnóstico 3 capas | `K8S-01`, `K8S-02`, `S4-S5-KUBERNETES-PULIDO-ALUMNO.md` | Resuelves `Pending`, `ImagePullBackOff` y `CrashLoopBackOff` sin adivinar. |
| **Día 3** | Cuotas (`Quota`/`LimitRange`), `PSS` + Config/Secrets (`S6`) | `K8S-06`, Pestaña 4 y 5 Web, `04` y `09` YAML | Explicas por qué `Quota` no es retroactiva y por qué `envFrom` pide `rollout restart`. |
| **Día 4** | Rollbacks, Blue-Green, Canary, Ingress y PVC (`S7`) | `K8S-07`, Pestaña 6 Web, `10-blue-green.yaml`, `11-canary.yaml` | Conmutas `Blue <-> Green` y explicas la trampa de `local-path` vs `Longhorn`. |
| **Día 5** | Probes, HPA/VPA/KEDA, 3 Señales y SLO (`S8`) | `K8S-08`, `S6-S8-KUBERNETES-PULIDO-ALUMNO.md`, Pestaña 7 Web | Distinguir `liveness` vs `readiness`, regla anti-conflicto `VPA/HPA` y calcular `43.2 min/mes`. |

---

## Parte 2 — Cómo Diseñar el Curso para Tus Alumnos (Sin Perderlos en Clase)

El error más común de los instructores técnicos es enseñar **herramientas sueltas** desde la diapositiva 1. Para que tus alumnos aprendan sólido desde cero, organiza tus sesiones con estas **4 reglas de diseño instruccional**:

### Regla 1 — Enseña por "3 Carriles" (Qué es obligatorio hoy vs qué va después)

No trates todos los conceptos como si tuvieran la misma urgencia el día 1. Muestra esta brújula al inicio de cada módulo:

| Carril | Qué entra aquí | Objetivo con el alumno |
| --- | --- | --- |
| **🟢 Carril 1: Supervivencia (Obligatorio)** | `docker run`, `Dockerfile`, `Compose`, `Pod`, `Deployment`, `Service`, `ConfigMap`, `Secret`, `get/describe/logs`. | Que el alumno pueda levantar, exponer y diagnosticar una app sin ayuda. |
| **🟡 Carril 2: Producción Segura** | `USER 10001`, `PSS restricted`, `requests/limits`, `Quota`/`LimitRange`, `Probes`, `rollout undo`, `Ingress + TLS`, `PVC/Longhorn`. | Que sus despliegues no tumben el clúster ni filtren credenciales. |
| **🔵 Carril 3: Escala y Plataforma (S7–S8)** | `Blue-Green`, `Canary`, `kubeseal`, `HPA` p95 / `VPA` / `KEDA`, `Prometheus + Loki + Tempo`, `SLO` y On-Premise HA `3×3`. | Que entiendan cómo operan las plataformas reales en equipo. |

### Regla 2 — Estructura de cada Bloque de Clase (Ciclo de 50 minutos)
1. **Min 0–5 (Gancho):** Problema real + lámina visual (`assets/`) antes de enseñar comandos.
2. **Min 5–15 (Modelo mental):** Máximo **3 conceptos nuevos** + analogía + dibujo en pizarrón o simulador en `CURSO-VISUAL-INTERACTIVO.html`.
3. **Min 15–35 (Lab guiado transparente):** Antes de que presionen `Enter`, enséñales **qué salida deben esperar ver** y **qué harían si sale distinto**. Nunca introduzcas 2 cambios secretos en el mismo paso.
4. **Min 35–45 (Error inducido):** Rompan algo juntos (`v2-rota`, `liveness` 404, `nginx` en `PSS restricted`) y practiquen **Diagnóstico en 3 Capas**.
5. **Min 45–50 (Cierre activo):** 2 preguntas rápidas del Quiz + anotar en su bitácora qué pasó.

### Regla 3 — Paquete Exacto a Entregar a Tus Alumnos (Por Etapas)

Usa el filtro **`🎓 Para Alumnos`** en la pestaña **Láminas y Guías → Guías Escritas y Kit Práctico** de la página web, o reparte únicamente estos archivos limpios para evitar saturarlos:

| Etapa de tu capacitación | Qué le entregas al alumno | Qué te guardas tú como instructor |
| --- | --- | --- |
| **Antes de empezar** | [`M0-PRERREQUISITOS-LINUX-TERMINAL-Y-REDES.md`](./M0-PRERREQUISITOS-LINUX-TERMINAL-Y-REDES.md) + [`GLOSARIO-DOCKER-K8S-DESDE-CERO.md`](./GLOSARIO-DOCKER-K8S-DESDE-CERO.md) | Script de verificación (`practicas/00-entorno/verificar-entorno.sh`) |
| **Módulo Docker (`S1–S3`)** | [`S1-S3-DOCKER-PULIDO-ALUMNO.md`](./S1-S3-DOCKER-PULIDO-ALUMNO.md) + carpeta [`practicas/01-docker/`](./practicas/01-docker/) | [`DOCKER-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`](./DOCKER-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md) + [`DOCKER-04-PLANTILLAS-DOCKERFILE-Y-COMPOSE.md`](./DOCKER-04-PLANTILLAS-DOCKERFILE-Y-COMPOSE.md) |
| **Módulo K8s Base (`S4–S5`)** | [`S4-S5-KUBERNETES-PULIDO-ALUMNO.md`](./S4-S5-KUBERNETES-PULIDO-ALUMNO.md) + `00`–`03` y `06` YAML | [`K8S-01`](./K8S-01-CONTEXTO-Y-HERRAMIENTAS.md), [`K8S-02`](./K8S-02-DE-CERO-A-DOMINAR-S4-S5.md) y [`K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`](./K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md) |
| **Módulo K8s Avanzado (`S6–S8`)** | [`S6-S8-KUBERNETES-PULIDO-ALUMNO.md`](./S6-S8-KUBERNETES-PULIDO-ALUMNO.md) + `04`–`12` YAML | [`K8S-06`](./K8S-06-GUIA-PREVIA-SESION-6.md), [`K8S-07`](./K8S-07-GUIA-PREVIA-SESION-7.md), [`K8S-08`](./K8S-08-GUIA-PREVIA-SESION-8.md) y [`K8S-05`](./K8S-05-PRUEBAS-VS-ONPREMISE-VS-CLOUD.md) |
| **Proyector en vivo y repaso** | **[Página Visual Interactiva](https://gaelromero28.github.io/curso-docker-k8s/)** (con 11 infografías, simuladores y Quizzes) | Mismos simuladores para demostrar antes de correr en terminal real |
