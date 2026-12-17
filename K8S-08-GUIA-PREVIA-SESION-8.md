# K8s 08 — Guía Completa para Tu Sesión 8 (`Probes`, `HPA / VPA / KEDA`, Observabilidad en 3 Señales y `SLO`)

> **Para qué sirve esta guía:** Llegar a tu clase de **hoy (Sesión 8)** entendiendo desde cero **todo** lo que vas a ver: por qué un `livenessProbe` mal apuntado provoca `CrashLoopBackOff` en una app sana, cómo elegir entre **`HPA`**, **`VPA`** y **`KEDA`**, cómo cazar un incidente en minutos combinando **Prometheus + Loki + Tempo**, y cómo calcular un **SLO y su presupuesto de error** (`43.2 min/mes`).

![Sesión 8: Probes, Autoescalado y Observabilidad](./assets/11-sesion-8-probes-autoescalado-observabilidad.jpg)

---

## 1. Los 3 Probes sin Confusión (El Error Clásico de Producción)

Que un contenedor diga `Running` solo significa que el proceso Linux arrancó, **no** que tu API pueda responder clientes. Para eso existen los **3 Probes**, y confundir `liveness` con `readiness` es una de las causas más comunes de caídas en producción:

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
| **`livenessProbe`** | *"¿Mi proceso sigue vivo o se congeló en un deadlock?"* | **MATA y reinicia el contenedor** (`RESTARTS + 1` → `CrashLoopBackOff`). | Apunta a `/healthz` interno ligero. **REGLA DE ORO:** jamás lo apuntes a una ruta que dependa de la BD o a una ruta inexistente (`404`): si la BD parpadea, reiniciar tu API solo empeora el apagón! |
| **`readinessProbe`** | *"¿Estoy listo para atender usuarios?"* | **Saca al Pod de los `Endpoints` del `Service`** sin reiniciarlo. Cuando mejora, vuelve solo. | Apunta a `/readyz` (aquí **SÍ** puedes revisar conexión a BD/Redis). Si la BD falla 10 s, deja de recibir peticiones sin entrar en `CrashLoopBackOff`. |

### Pasos 1–3 del Lab: El Crimen (`404`), Autopsia y Corrección
1. **El crimen:** Despliegas un Pod donde el proceso está 100% sano, pero `livenessProbe` apunta a `/healthz-que-no-existe`.
2. **La autopsia en 2 comandos:**
   ```bash
   kubectl describe pod <pod> -n demo-dev | grep -A5 'Liveness\|Events' | tail -12
   # Verás: Liveness probe failed: Get http://.../healthz-que-no-existe: statuscode 404
   kubectl get deploy <nombre> -n demo-dev -o jsonpath='{.spec.template.spec.containers[*].livenessProbe}{"\n"}'
   ```
3. **La corrección:** Usar `startupProbe` generoso + `livenessProbe` en `/healthz` + `readinessProbe` en `/readyz` (ejemplo listo y compatible con `PSS restricted` en [`12-probes-hpa.yaml`](./practicas/02-kubernetes/12-probes-hpa.yaml)).

---

## 2. Autoescalado Inteligente: **`HPA` vs `VPA` vs `KEDA`**

En Kubernetes hay **3 autoescaladores** completamente distintos. Entender qué mide cada uno y cuál **no** mezclar con otro evita guerras internas en el clúster:

| Herramienta | Qué ajusta | Disparador (Qué mira) | ¿Baja a `0` réplicas? | Regla de oro / Trampa clásica |
| --- | --- | --- | --- | --- |
| **`HPA`** *(Horizontal Pod Autoscaler)* | **Más o menos réplicas (Pods)** (`minReplicas: 1` a `max: 6`). | CPU / RAM (`metrics-server`) **o métrica custom** (latencia **p95 > 200 ms** vía **Prometheus Adapter**). | ❌ No nativo (`min >= 1`). | **Sin `resources.requests` declarados en el Deployment, el HPA NO escala** (no sabe qué significa "60%"). Cooldown de bajada por defecto: **~5 minutos** (para evitar rebotes). |
| **`VPA`** *(Vertical Pod Autoscaler)* | **Tamaño (`requests` y `limits`)** de CPU/RAM dentro de cada Pod. | Historial real de consumo observado (tarda ~5 min con carga en juntar datos). | ❌ No cambia réplicas. | Úsalo en modo **`Off`** como **recomendador** (`lowerBound` / `target` / `upperBound`). En **`Auto`** reinicia Pods para reajustar RAM/CPU. **JAMÁS combines `VPA-CPU` en `Auto` con `HPA-CPU`**: ambos pelean por la misma métrica! |
| **`KEDA`** *(Kubernetes Event-driven Autoscaling)* | **Réplicas (de `0` hasta `N`)** usando un `ScaledObject`. | **Eventos externos:** profundidad de colas (RabbitMQ, Kafka, SQS) o alertas/series de **Prometheus** (ej. p95 > umbral). | ✅ **Sí (Scale-to-Zero)** tras su `cooldownPeriod` (ej. `120s`). | Ideal para *workers* de colas o microservicios que pueden apagarse por la noche cuando no hay eventos. Si dice `no triggers found`, revisa `serverAddress` hacia Prometheus. |

### Cómo funciona el flujo completo en el Lab (Pasos 4–8)
1. **HPA por CPU:**
   ```bash
   kubectl apply -f practicas/02-kubernetes/12-probes-hpa.yaml
   kubectl get hpa -n demo-dev -w
   # Generar carga sostenida (~60s) con hey o curl/wget en bucle y observar REPLICAS subir:
   # hey -z 60s -c 20 http://localhost:8080/
   ```
   - Si ves `TARGETS: <unknown>/60%`, espera 1–2 min a `metrics-server` o verifica que tu Pod tiene `resources.requests.cpu` definido.
2. **HPA por métrica custom (`p95 > 200 ms`):**
   - La CPU puede estar al 20% mientras tu app espera lenta a una BD. Por eso **Prometheus Adapter** traduce una métrica de Prometheus (percentil 95 de latencia) al API de métricas custom de K8s (`200m` = `200 ms`).
3. **VPA en modo `Off`:**
   - Corre carga unos minutos y revisa `kubectl describe vpa <nombre> -n demo-dev`: ahí te dice tus **`requests` reales basados en datos**, en vez de adivinar al azar!
4. **KEDA (`ScaledObject`):**
   - Escucha un *trigger* de Prometheus (o cola) y, al desaparecer el tráfico durante `cooldownPeriod: 120`, reduce el Deployment hasta `0` Pods para ahorrar recursos.

---

## 3. Observabilidad en **3 Señales** (`Prometheus` + `Loki` + `Tempo` en `Grafana`)

Separar la herramienta de observabilidad del negocio empieza creando el namespace dedicado **`observability`** (con `kube-prometheus-stack`, `loki` y `tempo` vía `helm`).

### Por qué necesitas las 3 señales (y ninguna sola basta)

```mermaid
flowchart LR
    INC["🔥 Alerta: Usuarios reportan lentitud / errores"] --> S1["1. MÉTRICAS (Prometheus + Grafana)<br/>¿QUÉ pasa y a QUÉ HORA?<br/>(Pico de 5xx o p95 a las 14:22)"]
    S1 --> S2["2. LOGS (Loki)<br/>¿POR QUÉ falló a esa hora?<br/>(Error exacto: timeout postgres)"]
    S2 --> S3["3. TRAZAS (Tempo / OTLP)<br/>¿DÓNDE se atoró la petición?<br/>(api -> auth OK -> db tardó 3.4 s)"]
```

| Señal | Herramienta en S8 | Cómo se conecta con tu app | Consulta / Dato clave que practicas |
| --- | --- | --- | --- |
| **1. Métricas** | **Prometheus** (+ Alertmanager) | Tu API expone `/metrics` en HTTP. Creas un **`ServiceMonitor`** (con el `label` `release` correcto del chart) para que Prometheus la descubra y raspe sola. | **`up{job="..."} == 1`**, peticiones/seg y latencia **p95**. |
| **2. Logs** | **Loki** (+ agente Promtail/Alloy) | Recolecta stdout de los contenedores automáticamente sin base de datos pesada de texto completo. | En Grafana → Explore → Loki: **`{namespace="demo-dev"}`** (filtra por hora exacta del pico!). |
| **3. Trazas** | **Tempo** (estándar **OTLP**) | La app envía *spans* con un `trace_id` propagado entre microservicios. | En Grafana → Explore → Tempo: buscas la traza más lenta para ver qué salto exacto consumió los milisegundos. |

### Las 3 consultas PromQL que debes reconocer al instante
No te asustes con la sintaxis de Prometheus; léela de adentro hacia afuera:
1. **Peticiones por segundo por ruta (*throughput*):**
   ```promql
   sum(rate(http_requests_total[5m])) by (handler)
   ```
   *(Calcula el ritmo por segundo de los últimos 5 min y súmalo agrupado por ruta `handler`).*
2. **Latencia percentil 95 (`p95`, la experiencia del 95% de tus usuarios más rápidos):**
   ```promql
   histogram_quantile(0.95, sum(rate(http_request_duration_seconds_bucket[5m])) by (le))
   ```
   *(El `le` son las cubetas de tiempo del histograma: si `p95 = 0.28`, el 95% de respuestas tardaron menos de 280 ms).*
3. **Tasa de errores `5xx`:**
   ```promql
   sum(rate(http_requests_total{status=~"5.."}[2m]))
   ```

> **Tropiezo clásico en el lab de Prometheus (`no data` en `ServiceMonitor`):**  
> Tu `Service` y tu `ServiceMonitor` deben coincidir en etiquetas (`kubectl get svc -n demo-dev --show-labels`), **y además** el `ServiceMonitor` debe llevar la etiqueta `release` que busca la instalación de Prometheus (si falta, `Grafana` muestra el datasource vacío).

---

## 4. **`SLO`** y **Presupuesto de Error** (*Error Budget*)

Tener 100% de disponibilidad todo el año es prácticamente imposible (y carísimo). Por eso SRE trabaja con **SLO (*Service Level Objective*)** y **Error Budget**:

- **Ejemplo clásico de clase (`SLO 99.9%` mensual):**
  - Un mes estándar de 30 días tiene: `30 × 24 × 60 = 43,200 minutos`.
  - Si tu objetivo (**SLO**) es **`99.9%`** disponible, tu margen de fallo permitido (**Error Budget**) es el **`0.1%`** restante:
    **`43,200 min × 0.001 = 43.2 minutos de caída o errores al mes`**
- **Regla práctica de negocio (¿Se despliega o se frena?):**
  - ✅ **Quedan 35 min de presupuesto:** Tienes margen sano → **sí puedes liberar cambios y experimentar** (con Blue-Green o Canary).
  - 🚨 **Quedan 0 min (presupuesto quemado el día 18):** **Se congelan despliegues de nuevas features** → todo el equipo se enfoca únicamente en estabilidad y corregir bugs (de ninguna manera publicas un viernes por la tarde!).

---

## 5. Checklist de Hoy y Asignación Asíncrona (S8)

- [ ] Reproducir el crimen del **`livenessProbe` en `404`** → confirmar con `kubectl describe` + `jsonpath` → reparar separando `startupProbe`, `livenessProbe` (`/healthz`) y `readinessProbe` (`/readyz`).
- [ ] Probar **`HPA`** escalando réplicas al generar carga (confirmando `requests` declarados) y entender **`HPA` por `p95`**.
- [ ] Leer la recomendación del **`VPA` en modo `Off`** y ver **`KEDA`** (`ScaledObject`) escalando por evento y bajando a `0`.
- [ ] Confirmar targets `UP` y `ServiceMonitor` en **Prometheus (`:9090`)**, armar dashboard mínimo en **Grafana (`:3000`)** (RPS, `p95`, réplicas) y diagnosticar el incidente usando **Métricas → Logs (Loki) → Trazas (Tempo)**.
- [ ] Escribir tu tabla comparativa **HPA vs VPA vs KEDA** + tu **SLO** con su presupuesto mensual (`43.2 min/mes` al `99.9%`) y 3 alertas accionables vinculadas al presupuesto.
