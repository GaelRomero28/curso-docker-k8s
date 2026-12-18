# Bloque 2 Avanzado (S6–S8) — Configuración, Despliegues Seguros y Observabilidad para Alumnos

> **Requisitos previos:** Haber completado [`S4-S5-KUBERNETES-PULIDO-ALUMNO.md`](./S4-S5-KUBERNETES-PULIDO-ALUMNO.md) (`Pod`, `Deployment`, `Service`, `Namespace`, `ResourceQuota`/`LimitRange` y `PSS restricted`).  
> **Cómo estudiar este cuaderno sin abrumarte:** No intentes memorizar todos los YAML de golpe. Para cada sesión (**S6**, **S7**, **S8**), lee primero la **analogía**, corre el **ejemplo mínimo que funciona** en `practicas/02-kubernetes/`, provoca el **error típico** una vez y resuelve **Tu Turno** al final.

---

## S6 Pulido — Separar Código de Configuración y Secretos

![Sesión 6: ConfigMaps, Secrets, kubeseal y Rotación](./assets/09-sesion-6-config-secrets-kubeseal.jpg)

### 1. Analogía rápida: El Restaurante y la Caja Fuerte
- Tu **imagen Docker** (`mi-api:1.0.0`) debe ser **la misma** en Desarrollo, QA y Producción.
- Lo que cambia entre entornos (`DB_HOST`, `LOG_LEVEL`, contraseñas) va **afuera**:
  1. **`ConfigMap`** = menú visible en la barra (texto en claro para ajustes **no sensibles**).
  2. **`Secret`** = sobre cerrado en **`Base64`** (¡ojo: `Base64` NO es cifrado, cualquiera con permiso de lectura lo abre en 1 segundo con `base64 -d`!). Su protección real es **RBAC** + cifrado en reposo de **`etcd`**.
  3. **`SealedSecret` (`kubeseal`)** = candado asimétrico: cifras el YAML con la **llave pública** del clúster para poder subirlo a **Git sin riesgo**; solo el controlador dentro del clúster tiene la llave privada para abrirlo.
  4. **Gestor externo (Vault / AWS Secrets Manager / Azure Key Vault)** = para llaves maestras, credenciales bancarias o secretos que rotan solos cada pocas horas.

### 2. ¿Cómo se meten al Pod? (`env` vs Archivo montado `0444`)
| Modo de inyección | Cómo lo lee tu app | Qué pasa si actualizas el `Secret` | Riesgo / Ventaja |
| --- | --- | --- | --- |
| **Variables de entorno (`envFrom` / `env`)** | `os.getenv("DB_PASS")` | **NO cambia en Pods vivos.** Linux entrega `env` solo al arrancar → debes correr **`kubectl rollout restart`**. | Simple, pero queda visible con `printenv` dentro del contenedor. |
| **Volumen montado (`volumeMounts`)** | Lee `/etc/secrets/DB_PASS` | `kubelet` refresca el archivo en ~60 s *(si no usaste `subPath`)*. | No sale en `printenv`, vive en **RAM (`tmpfs`)** con permiso solo lectura **`0444`**. |

### 3. Comandos esenciales de S6 (`practicas/02-kubernetes/`)
```bash
# 1. Crear ConfigMap y Secret en demo-dev
kubectl apply -f practicas/02-kubernetes/04-configmap-secret.yaml
kubectl describe configmap demo-config -n demo-dev

# 2. Comprobar con "ojos de atacante" que Base64 != cifrado
kubectl get secret demo-secreto -n demo-dev -o jsonpath='{.data.DB_PASS}' | base64 -d; echo

# 3. Ver ConfigMap en printenv y Secret montado como archivo 0444 (NO en printenv)
kubectl apply -f practicas/02-kubernetes/09-s6-env-y-volumen.yaml
kubectl exec deploy/demo-s6-app -n demo-dev -- printenv | grep -E 'APP_ENV|LOG_LEVEL|DB_PASS' || true
kubectl exec deploy/demo-s6-app -n demo-dev -- ls -la /etc/secrets/
kubectl exec deploy/demo-s6-app -n demo-dev -- cat /etc/secrets/DB_PASS; echo

# 4. Sellar para Git (siempre encadena con && para no borrar origen si falla kubeseal)
# kubeseal --fetch-cert --controller-namespace kube-system > pub-cert.pem
# kubeseal --cert pub-cert.pem --format yaml < secret.yaml > mi-sealed.yaml && rm secret.yaml

# 5. Rotar un secreto usado por envFrom: actualizar + rollout restart
kubectl create secret generic demo-secreto --from-literal=DB_USER=appuser --from-literal=DB_PASS=ClaveNueva2026 -n demo-dev --dry-run=client -o yaml | kubectl apply -f -
kubectl rollout restart deploy/demo-s6-app -n demo-dev
```

---

## S7 Pulido — Despliegues Sin Caídas, Tráfico HTTP/S y Discos Persistentes

![Sesión 7: Blue-Green, Canary, Ingress + TLS y Storage](./assets/10-sesion-7-rollbacks-ingress-storage.jpg)

### 1. Las 3 Formas de Actualizar una App (`RollingUpdate`, `Blue-Green`, `Canary`)

```mermaid
flowchart LR
    RU["RollingUpdate (default)<br/>Cambia Pods poco a poco<br/>Rollback: rollout undo"]
    BG["Blue-Green<br/>2 entornos completos (blue / green)<br/>Rollback <1s: patch selector"]
    CAN["Canary (90/10)<br/>9 stable + 1 canary en mismo Service<br/>Rollback: canary replicas=0"]
```

| Estrategia | Analogía rápida | Qué comando dispara el cambio | Costo y cuándo elegirla |
| --- | --- | --- | --- |
| **`RollingUpdate`** | Cambias meseros uno por uno mientras siguen atendiendo. | `kubectl set image ...` y regresas con **`kubectl rollout undo`** (guarda `10` revisiones por defecto). | Mínimo costo extra. Ideal para despliegues diarios compatibles. *(Si dice `paused`, usa `rollout resume`)*. |
| **`Blue-Green`** | Dos cocinas idénticas (`blue` y `green`). Pruebas `green` en privado (`port-forward`) y cambias el letrero de golpe. | **`kubectl patch svc demo-bg -p '{"spec":{"selector":{"color":"green"}}}'`** | Exige **2× CPU/RAM** temporal y migraciones de BD compatibles (*Expand & Contract*). Rollback en `< 1 s` sin mezcla `v1`/`v2`. |
| **`Canary`** | Bajar un canario a la mina: mandas solo ~10% de usuarios a `v2` (`9 stable + 1 canary`) sin `track` en el `selector` del `Service`. | `kubectl apply -f 11-canary.yaml` → medir `sort \| uniq -c` → escalar `canary=0` si falla. | Riesgo mínimo ante cambios delicados. En prod real se usan pesos por **Ingress** / **Argo Rollouts** sin necesitar 99 Pods para un 1%. |

### 2. Cómo Entra Tráfico Real (`ClusterIP` → `NodePort` → `MetalLB` → `Ingress + TLS`)
- **`ClusterIP`:** IP solo interna del clúster (`api → postgres`).
- **`NodePort`:** Puerto fijo (`30000–32767`) en todos los nodos (solo pruebas).
- **`LoadBalancer` + `MetalLB`:** IP externa dedicada; en Cloud te la da AWS/Azure/GCP, en On-Premise la presta **MetalLB** desde un *pool* de tu VLAN.
- **`Ingress` (NGINX) + `TLS`:** Un solo recepcionista HTTP/HTTPS enruta por dominio/ruta (`demo.local/api` o `*.nip.io`), usando secreto TLS (`cert-manager` en prod).

### 3. Persistencia Real (`StorageClass` → `PV` → `PVC`) y el Aviso Multi-Nodo
- **`PV`:** el disco real; **`PVC`:** tu boleto pidiendo espacio (`128Mi`); **`StorageClass`:** la fábrica automática que crea el `PV`.
- **Ojo en varios servidores:** Un disco `local-path` o `standard` vive en **1 solo nodo** (si el Pod muere y renace en **otro** Worker, no verá los archivos). En producción On-Premise multi-nodo necesitas almacenamiento replicado como **Longhorn**, Ceph o NFS.
- **Aislamiento de red:** Recuerda que un `Namespace` **no** bloquea red; usa una **`NetworkPolicy`** (`07-networkpolicy-aislamiento.yaml`) para proteger tu BD.

---

## S8 Pulido — Probes, Autoescalado (`HPA`/`VPA`/`KEDA`) y Observabilidad

![Sesión 8: Probes, Autoescalado y Observabilidad](./assets/11-sesion-8-probes-autoescalado-observabilidad.jpg)

### 1. Los 3 Probes: No Mates Apps Sanas
1. **`startupProbe`:** *"Estoy arrancando lento, todavía no me vigiles con `liveness`."*
2. **`livenessProbe` (`/healthz`):** *"¿Mi proceso se congeló?"* Si falla, `kubelet` **REINICIA** el contenedor. **JAMÁS** lo apuntes a una BD ni a una ruta `404` porque crea **`CrashLoopBackOff`** sobre un proceso sano.
3. **`readinessProbe` (`/readyz`):** *"¿Puedo atender clientes?"* Si falla (ej. BD lenta), solo te saca del `Service` **sin reiniciar el Pod**.

### 2. Autoescalado (`HPA` vs `VPA` vs `KEDA`) — Orden Correcto
- **Secuencia recomendada para no perderse:** `1. Probes` → `2. Service (con name: http)` → `3. Prometheus + Loki + Tempo` → `4. HPA (CPU)` → `5. VPA (Off)` → `6. Borrar HPA previo y activar KEDA`.
- **`HPA`:** Escala **más réplicas** por CPU/RAM (`metrics-server`) o latencia **`p95 > 200 ms`** (requiere instalar `prometheus-adapter` aparte). **Obligatorio:** declara `resources.requests.cpu` y apunta tu carga (`hey`) al **`Service`**, porque `port-forward` conecta a **1 solo Pod** y no reparte tráfico entre réplicas.
- **`VPA`:** Recomienda o ajusta **`requests`/`limits`** según uso real. Úsalo en modo **`Off`** como recomendador (`kubectl describe vpa`, `apiVersion: autoscaling.k8s.io/v1`). **REGLA DE ORO:** nunca mezcles **`VPA-CPU` en `Auto`** con **`HPA-CPU`**.
- **`KEDA` (`ScaledObject`):** Escala por **eventos externos** (colas o consultas Prometheus) y **sí baja a `0` réplicas** tras su `cooldownPeriod`. **Ojo:** KEDA crea un `HPA` propio por debajo; si ya tienes un `HPA` manual vivo en ese Deployment, debes borrarlo antes o el webhook de KEDA rechazará el despliegue.

### 3. Las 3 Señales + `SLO` (`43.2 min/mes`)
```text
  Alerta de fallo
     ├─ 1. Métricas (Prometheus + ServiceMonitor + Grafana) ──▶ ¿QUÉ pasó y a QUÉ HORA? (p95, errores 5xx)
     ├─ 2. Logs (Loki + Promtail con enmascarado PII)       ──▶ ¿POR QUÉ falló a esa hora? (excepción exacta)
     └─ 3. Trazas (Tempo / OTLP)                            ──▶ ¿DÓNDE se atoró? (Gateway -> API -> SQL 3.4s)
```
- **4 trucos clave de S8 que te ahorran horas:**
  1. **`ServiceMonitor` en `DROPPED`:** Tu `Service` debe tener **`name: http`** en `spec.ports` y los *labels* exactos que busca Prometheus; si falta `name: http`, descarta los endpoints (`ACTIVE: 0`).
  2. **`curl` a Prometheus y Alpine:** En PromQL usa siempre `curl -sgG ... --data-urlencode 'query=...'` (sin `-g`, `{...}` falla). Y dentro de pods Alpine usa `kubectl exec <pod> -- wget -qO- ...` (trae `--`, y Alpine no trae `curl`).
  3. **Targets internos en `minikube` (`10257`, `10259`, `2381`):** Es normal verlos `DOWN` en `minikube`; lo importante es que tu API aparezca `ACTIVE` (`up == 1`).
  4. **Loki en Grafana + `inotify` en WSL2:** Si *Save & test* falla en Grafana UI, el datasource se carga por `ConfigMap` (`grafana_datasource: "1"`). Si un nodo cae a `NotReady` por `Too many open files`, sube `fs.inotify.max_user_watches` en Linux.
- **Error Budget:** Un mes de 30 días tiene **`43,200 minutos`**. Con **SLO de `99.9%`**, solo puedes fallar **`43.2 minutos al mes`** (`0.1%`). Si todavía tienes margen, puedes liberar cambios; si agotaste el presupuesto, **congelas deploys riesgosos y estabilizas**. *(Al cierre de S8 ya viste las bases de **S9 Seguridad**: avisos de `PSS restricted`, el webhook de KEDA y los permisos `RBAC` entre namespaces).*

---

## Tu Turno (3 Retos Graduados sin Copiar y Pegar)

1. **Reto S6 (Caza del secreto expuesto):** Despliega `04-configmap-secret.yaml` y `09-s6-env-y-volumen.yaml`, demuestra en terminal con `base64 -d` cuál era la contraseña y explica en 2 líneas por qué `printenv` **no** mostró `DB_PASS` aunque `ConfigMap` sí salió en `printenv`.
2. **Reto S7 (Corte instantáneo y reparto 80/20):** Aplica `10-blue-green.yaml`, verifica `/version` antes y después de hacer `kubectl patch svc` hacia `green`, luego limpia `blue-green` y aplica `11-canary.yaml` ejecutando un ciclo de 20 peticiones `curl` con `sort | uniq -c` para comprobar el reparto real.
3. **Reto S8 (Sabotaje controlado de `livenessProbe`):** Aplica `12-probes-hpa.yaml`, edita `livenessProbe.httpGet.path` a `/ruta-falsa`, diagnostica el `404` usando `kubectl describe pod` + `jsonpath`, vuelve a `/` y verifica `RESTARTS` quieto y `kubectl get hpa` marcando porcentaje de CPU.

---

## Checkpoint Rápido (6 Preguntas de Comprobación)

1. **Si cambias una contraseña en un `Secret` que tu app lee por variables de entorno (`envFrom`), ¿por qué la app sigue usando la vieja?**
2. **¿Cuál es la diferencia clave en las etiquetas del `Service` entre un despliegue Blue-Green y un Canary nativo?**
3. **¿Por qué un archivo guardado en `/data` sobrevive si borras el Pod en `minikube`, pero podría perderse en un clúster de 3 Workers si usas `local-path`?**
4. **Si una API está sana pero su base de datos tarda 15 segundos en responder, ¿qué probe debe fallar (`/readyz` o `livenessProbe`) y por qué?**
5. **¿Qué requisito indispensable pide el `HPA` en el YAML de tu `Deployment`, y qué pasa si activas `VPA-CPU` en modo `Auto` junto con él?**
6. **Con un SLO mensual de `99.9%` (`43.2 min/mes` de Error Budget), ya tuviste 50 minutos de errores el día 19 del mes. ¿Debes liberar una nueva funcionalidad ese viernes? ¿En qué orden investigas la falla usando Prometheus, Loki y Tempo?**

<details>
<summary>Ver respuestas modelo claras</summary>

1. Porque Linux entrega las variables de entorno al proceso únicamente cuando arranca (`PID 1`). Hay que actualizar el `Secret` y recrear los Pods con `kubectl rollout restart deploy/<nombre>`.
2. En **Blue-Green**, el `Service` filtra **ambas** etiquetas (`app` + `color: blue|green`), pasando el 100% del tráfico a un solo lado. En **Canary**, el `Service` filtra **solo la etiqueta común** (`app`), ignorando `track: stable|canary` para mezclar ambos grupos en proporción a sus réplicas.
3. Porque `local-path`/`standard` guarda el disco en un único servidor físico; si el Pod nuevo cae en **otro** Worker, no alcanza ese disco. En varios nodos se usa almacenamiento distribuido como **Longhorn**, Ceph o NFS.
4. Debe fallar **`readinessProbe` (`/readyz`)** para sacar temporalmente el Pod del `Service` sin reiniciarlo. Si fallara `livenessProbe`, Kubernetes reiniciaría en bucle contenedores sanos (`CrashLoopBackOff`) empeorando la caída.
5. Pide **`resources.requests.cpu`** declarado en el contenedor (sin eso no tiene base para calcular `%`). Si combinas `VPA-CPU Auto` + `HPA-CPU`, ambos compiten por la misma señal causando inestabilidad; usa `VPA` en modo **`Off`** solo para ver recomendaciones.
6. **No**, el presupuesto está agotado (`-6.8 min`), así que se congelan lanzamientos riesgosos y se estabiliza el sistema. Para diagnosticar: **1) Prometheus/Grafana** (métricas: qué subió y a qué hora), **2) Loki** (logs: error exacto en esa hora), **3) Tempo** (trazas: en qué salto/microservicio o query se atoró la petición).

</details>
