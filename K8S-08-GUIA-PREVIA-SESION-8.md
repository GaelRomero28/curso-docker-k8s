# K8s 08 — Sesión 8 Aterrizada al 100%: `Probes`, `HPA / VPA / KEDA`, Observabilidad (`Prometheus + Loki + Tempo`), `SLO` y Tropiezos Reales

> **Por qué tanta gente se pierde en S8 (y cómo aterrizarlo hoy en 10 minutos):**  
> La **Sesión 8** mezcla demasiadas herramientas nuevas a la vez y, para colmo, muchas guías de laboratorio traen el **orden cruzado** (te piden probar `HPA custom` y `KEDA` por Prometheus *antes* de instalar Prometheus), **nombres de namespaces distintos** (`observability` vs `monitoreo`), **`Service` sin puerto nombrado** y varios **bugs reales de WSL2 / Helm / VPA**.  
> Aquí tienes **exactamente qué hace cada pieza, en qué orden lógico van, cómo se conectaron entre sí y por qué falló cada cosa**.

![Sesión 8: Probes, Autoescalado y Observabilidad](./assets/11-sesion-8-probes-autoescalado-observabilidad.jpg)

---

## 0. El Mapa Mental Real: El Orden Correcto para No Perderte en S8

Olvida el orden desordenado; en el mundo real **toda la Sesión 8 se construye en esta secuencia exacta**:

```mermaid
flowchart LR
    P1["1. Probes Sanos<br/>(startup / liveness / readiness)"] --> P2["2. Service con labels<br/>y port name: http"]
    P2 --> P3["3. Observabilidad (monitoreo)<br/>Prometheus + Loki + Tempo"]
    P3 --> P4["4. HPA por CPU<br/>(carga sobre Service, no port-forward)"]
    P4 --> P5["5. VPA en modo Off<br/>(lee requests reales)"]
    P5 --> P6["6. Quitar HPA manual<br/>y activar KEDA (eventos)"]
```

- **Por qué en clase parecía que nada encajaba al principio:**
  1. Sin `Service` (y sin `name: http` en su puerto), ni el tráfico de carga (`hey`) reparte entre réplicas ni Prometheus logra raspar métricas (`DROPPED`).
  2. Si corres `HPA custom` o `KEDA` **antes** de desplegar Prometheus, no existen las series que esperan consultar.
  3. **KEDA crea su propio HPA por debajo**: si dejas encendido un `HPA` previo en el mismo `Deployment`, el *webhook* de KEDA rechaza el despliegue.

---

## 1. Los 3 Probes sin Confusión (`startup`, `liveness` y `readiness`)

Que un Pod diga `Running` solo significa que el proceso Linux arrancó, **no** que tu API pueda responder clientes.

```mermaid
flowchart TD
    START["Pod arranca"] --> SP{"1. startupProbe<br/>¿Ya terminó de arrancar?"}
    SP -->|"No todavía"| WAIT["Espera sin reiniciar (hasta failureThreshold)"]
    SP -->|"Sí, ya arrancó"| RUN["Corriendo: inician Liveness y Readiness"]
    RUN --> LP{"2. livenessProbe<br/>¿Proceso vivo (/healthz)?"}
    LP -->|"Falla"| KILL["kubelet REINICIA el contenedor<br/>(riesgo de CrashLoopBackOff)"]
    RUN --> RP{"3. readinessProbe<br/>¿Listo para tráfico (/readyz)?"}
    RP -->|"Falla (ej. BD lenta)"| OUT["Sale temporalmente del Service<br/>(NO reinicia el Pod!)"]
```

| Probe | Pregunta que responde | Qué hace `kubelet` si falla | Qué debes probar ahí (y qué **JAMÁS** probar) |
| --- | --- | --- | --- |
| **`startupProbe`** | *"¿Ya terminé de cargar?"* | Frena a `liveness` y `readiness` hasta que la app termine su arranque lento. | Úsalo en Java/Spring o apps pesadas que tardan 30–60 s en iniciar. Evita que `liveness` las mate antes de nacer. |
| **`livenessProbe`** | *"¿Mi proceso sigue vivo o se congeló?"* | **MATA y reinicia el contenedor** (`RESTARTS + 1` → `CrashLoopBackOff`). | Apunta a `/healthz` interno ligero. **REGLA DE ORO:** jamás lo apuntes a una ruta que dependa de la BD ni a una ruta `404` (`/salud`): reiniciar una API sana por culpa de la BD o un `404` solo empeora la caída! |
| **`readinessProbe`** | *"¿Estoy listo para atender usuarios?"* | **Saca al Pod de los `Endpoints` del `Service`** sin reiniciarlo. Cuando mejora, vuelve solo. | Apunta a `/readyz` (aquí **SÍ** puedes revisar conexión a BD/Redis). |

### El experimento del Probe roto (`404`) y un tropiezo de `exec`
```bash
# 1. Ver el evento exacto del liveness fallando (404)
kubectl describe pod <pod> -n demo-dev | grep -A5 'Liveness\|Events' | tail -12
kubectl get deploy <nombre> -n demo-dev -o jsonpath='{.spec.template.spec.containers[*].livenessProbe}{"\n"}'

# 2. Cuidado al probar dentro de contenedores Alpine (Error real de S8):
# ❌ kubectl exec <pod> -c api curl -s localhost:8000/healthz  -> falla sin "--" y Alpine NO trae curl!
# ✅ Usa "--" y wget (o Python) o port-forward desde tu host:
kubectl exec <pod> -n demo-dev -- wget -qO- http://localhost:8000/healthz
```

---

## 2. Autoescalado Inteligente: **`HPA` vs `VPA` vs `KEDA`**

En Kubernetes hay **3 autoescaladores** distintos, y entender su relación evita todos los bloqueos que suelen aparecer en S8:

| Herramienta | Qué ajusta | Disparador (Qué mira) | ¿Baja a `0` réplicas? | Regla de oro / Trampa real de laboratorio |
| --- | --- | --- | --- | --- |
| **`HPA`** *(Horizontal Pod Autoscaler)* | **Número de réplicas (Pods)** (`minReplicas: 1` a `max: 6+`). | CPU / RAM (`metrics-server`) **o métrica custom** (p95 vía **Prometheus Adapter**). | ❌ No nativo (`min >= 1`). | **1)** Sin `resources.requests.cpu` en el Pod marca `<unknown>` y no escala. **2)** Cargar vía `port-forward` conecta a **1 solo Pod** (no balancea); pega directo al **`Service`** (`NodePort` o Pod generador interno). **3)** Métrica custom (`p95`) necesita `prometheus-adapter` instalado aparte! |
| **`VPA`** *(Vertical Pod Autoscaler)* | **Tamaño (`requests` y `limits`)** de CPU/RAM dentro de cada Pod. | Historial real de consumo observado (~5 min con carga). | ❌ No cambia réplicas. | Úsalo en modo **`Off`** como **recomendador** (`lowerBound` / `target` / `upperBound`). **JAMÁS combines `VPA-CPU Auto` con `HPA-CPU`**. El YAML exige `apiVersion: autoscaling.k8s.io/v1` (no `autoscaling/v1`!). |
| **`KEDA`** *(Event-driven Autoscaling)* | **Réplicas (de `0` hasta `N`)** usando un `ScaledObject`. | **Eventos externos:** colas (RabbitMQ, Kafka, SQS) o series reales de **Prometheus** (ej. req/s o p95). | ✅ **Sí (Scale-to-Zero)** tras `cooldownPeriod` (ej. `120 s`). | **KEDA crea un HPA automático por debajo.** Si ya existe otro `HPA` apuntando al mismo `Deployment`, el *webhook* (`vscaledobject.kb.io`) **bloquea la creación** hasta borrar el HPA manual! |

### Por qué fallaba el script oficial de VPA en el lab (y cómo se arregló)
El comando rápido de muchas guías (`git clone --depth 1 ... /tmp/autoscaler && .../hack/vpa-up.sh`) falla con **`fatal: invalid reference: vertical-pod-autoscaler-1.8.1`** por dos razones:
1. `--depth 1` no descarga los *tags* de Git (`vertical-pod-autoscaler-1.8.1`).
2. `vpa-up.sh` ejecuta `git switch` dentro del directorio actual, no dentro de `/tmp/autoscaler`.
- **Solución exacta:**
  ```bash
  git -C /tmp/autoscaler fetch --depth 1 origin tag vertical-pod-autoscaler-1.8.1
  (cd /tmp/autoscaler/vertical-pod-autoscaler && ./hack/vpa-up.sh)
  ```

---

## 3. Observabilidad en **3 Señales** (`Prometheus` + `Loki` + `Tempo` en `Grafana`)

Separar monitoreo del negocio en su propio namespace (como **`monitoreo`** u **`observability`**) evita mezclar infraestructura pesada con tus aplicaciones.

### Qué hace cada señal y cómo se conecta sin magia

```mermaid
flowchart LR
    API["API (expone /metrics + stdout + OTLP)"] -->|"/metrics (Service port name: http)"| PROM["1. Métricas: Prometheus + Grafana<br/>¿QUÉ pasa y a QUÉ HORA?"]
    API -->|"stdout + Promtail (PII masking)"| LOKI["2. Logs: Loki<br/>¿POR QUÉ falló en ese minuto?"]
    API -->|"OTLP gRPC/HTTP"| TEMPO["3. Trazas: Tempo<br/>¿DÓNDE se atoró la petición?"]
```

| Señal | Piezas involucradas | Requisito oculto para que funcione | Qué responde en un incidente |
| --- | --- | --- | --- |
| **1. Métricas** | **Prometheus** (`kube-prometheus-stack`) + **`ServiceMonitor`** + **Grafana** | El **`Service`** de tu API debe tener los *labels* que busca el `ServiceMonitor` **Y un puerto con nombre explícito (`name: http`)**; si solo pones `port: 80` sin `name: http`, Prometheus **descarta todos los Pods (`DROPPED: 3` / `ACTIVE: 0`)**! | **QUÉ pasa y a QUÉ HORA:** ves el pico de CPU, tasa de peticiones por segundo o errores `5xx`. |
| **2. Logs** | **Loki** + agente **Promtail** (`loki-stack`) | En el lab, **Promtail** recoge logs de los nodos y puede **enmascarar datos sensibles (PII)** como tarjetas, correos o CURP antes de guardarlos en Loki. Si el botón *Save & test* da `unexpected IDENTIFIER` en Grafana UI, carga el datasource vía `ConfigMap` con label `grafana_datasource: "1"`. | **POR QUÉ falló:** lees el traceback/excepción exacta justo a la hora del pico (`{namespace="demo-dev"}`). |
| **3. Trazas** | **Tempo** + estándar **OpenTelemetry (`OTLP`)** | La app debe instrumentarse con SDK **OTLP** para emitir *spans* hacia Tempo (si la app demo no envía OTLP, Tempo arranca listo pero no mostrará trazas propias aún). | **DÓNDE se atoró:** ves cuánto tardó cada salto (`Gateway -> API 12ms -> SQL 3,400ms`). |

### Trucos reales con `Prometheus` y `Grafana` en terminal
1. **Por qué `curl` a Prometheus devolvía vacío en clase:**  
   Sin las banderas **`-g`** y **`--data-urlencode`**, `curl` interpreta las llaves `{namespace="..."}` de PromQL como rangos *glob* y rompe la URL!
   ```bash
   # ✅ Forma correcta siempre:
   curl -sgG 'http://localhost:9090/api/v1/query' --data-urlencode 'query=up{namespace="demo-dev"}' | python3 -m json.tool
   ```
2. **Qué métricas usar si tu API demo no expone histograma `p95`:**  
   `histogram_quantile(0.95, sum(rate(http_request_duration_seconds_bucket[5m])) by (le))` funciona cuando la app exporta un **Histograma** (`_bucket`). Si una app demo sencilla solo exporta un contador de peticiones (ej. `rate(..._requests_total[5m])`) y `uptime`, graficas tráfico real + CPU por Pod y verificas la serie `up == 1` en Grafana (`ConfigMap` con label `grafana_dashboard: "1"`).
4. **Si Promtail no manda logs a Loki (`lookup logs: i/o timeout`):**  
   El chart `loki-stack` configura por defecto `clients[0].url` como `http://<release>:3100/...` (`http://logs:3100`), mientras que el `Service` real de Loki se llama **`logs-loki:3100`**. Solución: fijar `clients: [{url: http://logs-loki:3100/loki/api/v1/push}]` en `values`, correr `helm upgrade` y reiniciar `ds/logs-promtail`.
5. **Targets del Control Plane (`10257`, `10259`, `2381`) en `DOWN` en `minikube`:**  
   Es **100% normal** en `minikube`: corresponden a `controller-manager`, `scheduler` y métricas locales de `etcd` escuchando solo en `127.0.0.1` dentro del nodo. Lo importante es que los targets de tu app (`ACTIVE`, `up="1"`), `kubelet` y `apiserver` estén `UP`.

---

## 4. Todos los Tropiezos Reales de S8 en Resumen (Acordeón de Supervivencia)

| Síntoma que viste en pantalla | Causa raíz real | Solución exacta |
| --- | --- | --- |
| **`exec: "curl": executable file not found`** | Faltó `--` en `kubectl exec` y la imagen Alpine no trae `curl`. | `kubectl exec <pod> -n <ns> -- wget -qO- http://localhost:8000/healthz` o `port-forward`. |
| **`hey` no escala el HPA y sale `<unknown>/200`** | (1) `port-forward` pega a **1 solo Pod**; sin `Service` no hay reparto; (2) falta `prometheus-adapter` para métricas custom. | Crear `Service` con `selector` correcto, cargar contra el `Service` (Pod interno o `NodePort`), y probar HPA por CPU con `requests.cpu` definidos. |
| **Prometheus muestra `DROPPED: 3` y `ACTIVE: 0`** | Al `Service` le falta **`name: http`** en `spec.ports` (o no coinciden `labels` con el `ServiceMonitor`). | Agregar `name: http` en el `Service` (`12-probes-hpa.yaml` ya lo trae!) y verificar `labels`. |
| **`KEDA` falla al aplicar `ScaledObject` (`webhook denied`)** | Ya existía un `HorizontalPodAutoscaler` vivo sobre el mismo `Deployment` y KEDA crea uno propio por debajo. | Borrar el `HPA` previo (`kubectl delete hpa ...`) antes de aplicar el `ScaledObject`. |
| **Nodo `m03` en `NotReady`: `Too many open files`** | Al levantar todo el stack en WSL2, se agotaron los límites de `inotify` del kernel. | `sudo sysctl -w fs.inotify.max_user_watches=1048576 fs.inotify.max_user_instances=8192` + reiniciar `kubelet` en ese nodo. |
| **Loki `Save & test` falla (`unexpected IDENTIFIER`)** | Healthcheck de Grafana nuevo vs versión de Loki en `loki-stack`. | Cargar el datasource vía `ConfigMap` con label `grafana_datasource: "1"`. |
| **`vpa-up.sh` falla con `invalid reference: ...-1.8.1`** | `--depth 1` omite tags y el script corre `git switch` fuera del repo. | `git -C /tmp/autoscaler fetch --depth 1 origin tag vertical-pod-autoscaler-1.8.1` y correr desde `/tmp/autoscaler/vertical-pod-autoscaler`. |
| **Promtail sin logs (`lookup logs on ...:53: i/o timeout`)** | `loki-stack` apunta por defecto a `http://logs:3100` en lugar del Service real `logs-loki:3100`. | Definir `clients: [{url: http://logs-loki:3100/loki/api/v1/push}]` en `loki-tempo-values.yaml`, hacer `helm upgrade` y reiniciar `ds/logs-promtail`. |

---

## 5. **`SLO`** y **Presupuesto de Error** (*Error Budget*)

Tener 100% de disponibilidad todo el año es inviable. Por eso SRE define un **SLO** medible y un **Error Budget**:

- **Fórmula para `SLO 99.9%` en un mes de 30 días (`43,200` minutos):**
  - **`43,200 min × 0.001 = 43.2 minutos de caída o errores permitidos al mes`**
- **Cómo gobierna tus despliegues (y alertas `PrometheusRule`):**
  - ✅ **Quedan 30 min de margen:** Puedes liberar cambios nuevos (idealmente con Blue-Green o Canary).
  - 🚨 **Quedan 0 min (Error Budget agotado):** **Congelas liberaciones riesgosas** (prohibido desplegar un viernes por la tarde!) y todo el equipo corrige causas raíz hasta recuperar estabilidad.

---

## 6. Puente Directo hacia la **Sesión 9** (Seguridad: `RBAC`, Auditoría, `PSS` y `Admission`)

Sin darte cuenta, al final de S8 ya viste **3 piezas reales de S9** trabajando delante de ti:
1. **`Pod Security Standards (PSS)`:** Cuando lanzabas Pods rápidos de prueba (`carga-hpa`), Kubernetes avisaba `Warning: would violate PodSecurity "restricted:latest"`. En S9 verás cómo **exigirlo** (`enforce=restricted`) para bloquear contenedores como `root`.
2. **`Admission Controllers` (Webhooks):** Hoy el webhook de KEDA (`admission webhook "vscaledobject.kb.io" denied the request`) y `vpa-admission-controller` interceptaron tu `kubectl apply` antes de guardar en `etcd`. En S9 verás cómo funcionan estos guardianes (como Kyverno/OPA y webhooks nativos).
3. **`RBAC` (Permisos Mínimos):** Prometheus, Promtail, KEDA y VPA necesitaron **`ServiceAccount` + `ClusterRole`** para leer métricas o escalar Pods en `demo-dev` desde otro namespace. En S9 aprenderás a crear roles mínimos para que ni humanos ni servicios lean `Secrets` (`base64`) sin permiso.

---

## 7. Plantilla Lista y Checklist (`S8`)

- Plantilla compatible con `PSS restricted` y `ServiceMonitor` (`name: http` incluido): [`practicas/02-kubernetes/12-probes-hpa.yaml`](./practicas/02-kubernetes/12-probes-hpa.yaml).
- [ ] Reproducir el **`livenessProbe` roto (`404`)** → confirmar con `describe` + `jsonpath` → corregir separando `startup` / `liveness` / `readiness`.
- [ ] Comprobar **`Service` con `name: http`** + carga repartida + **`HPA`** escalando réplicas.
- [ ] Confirmar **`up == 1`** en Prometheus (`curl -sgG --data-urlencode`), dashboard vivo en Grafana y datasource Loki sin errores.
- [ ] Ver recomendación del **`VPA` en modo `Off`** y observar **`KEDA`** (`ScaledObject`) escalando tras quitar el HPA manual.
- [ ] Escribir tu tabla **HPA vs VPA vs KEDA**, tu política de autoescalado, tu **`SLO` (`43.2 min/mes` al 99.9%)** y 3 alertas accionables vinculadas al presupuesto.
