# K8s 04 — Plantillas YAML Unificadas y Comentadas Línea por Línea

> **Para qué sirve este archivo:** Para que **nunca dependas de archivos perdidos** ni pelees con errores invisibles de `PSS restricted` o `ResourceQuota`. Todos estos manifiestos están alineados con [`K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`](./K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md), usan el estándar unificado (`demo-dev` / `demo-api`) y están comentados línea por línea para que sepas **qué hace cada bloque**.

---

## Cómo usar estos archivos rápido en tu terminal

Puedes guardar cada bloque en su propio archivo (por ejemplo dentro de `~/k8s-practica/`) usando `cat <<'EOF' > nombre-archivo.yaml` o copiarlos directo.

---

## 1. `00-namespaces-cuotas.yaml` (Namespaces + Seguridad PSS + Quota + LimitRange)

Crea los 3 entornos (`demo-dev`, `demo-qa`, `demo-prod`), activa `PSS restricted` en la puerta de `demo-dev`, fija el presupuesto global del namespace (`ResourceQuota`) y define valores por defecto para Pods que no declaren recursos (`LimitRange`).

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: demo-dev
  labels:
    # Pod Security Standards (PSS): rechaza en la puerta Pods como root
    pod-security.kubernetes.io/enforce: restricted
    pod-security.kubernetes.io/warn: restricted
---
apiVersion: v1
kind: Namespace
metadata:
  name: demo-qa
  labels:
    pod-security.kubernetes.io/enforce: restricted
---
apiVersion: v1
kind: ResourceQuota
metadata:
  name: quota-dev
  namespace: demo-dev
spec:
  hard:
    # Presupuesto TOTAL sumando todos los Pods vivos dentro de demo-dev
    pods: "15"
    requests.cpu: "2"          # 2 vCPU (= 2000m) garantizadas en total
    requests.memory: 2Gi       # 2 GiB de RAM garantizada en total
    limits.cpu: "4"
    limits.memory: 4Gi
---
apiVersion: v1
kind: LimitRange
metadata:
  name: limites-dev
  namespace: demo-dev
spec:
  limits:
    - type: Container
      # Si un Pod nuevo olvida poner requests/limits, Kubernetes le asigna esto:
      defaultRequest:
        cpu: 100m
        memory: 128Mi
      default:
        cpu: 250m
        memory: 256Mi
      # Ningún contenedor individual puede pedir más que este tope:
      max:
        cpu: "1"
        memory: 1Gi
```

---

## 2. `01-deployment-service.yaml` (App no-root + Probes + Service estable)

Despliega 2 réplicas de `nginxinc/nginx-unprivileged:1.27-alpine` cumpliendo al 100% con **`PSS restricted`**, con **Probes** de salud y un **`Service` (`ClusterIP`)** conectado mediante `labels`/`selector`.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: demo-api
  namespace: demo-dev
  labels:
    app: demo-api
spec:
  replicas: 2
  selector:
    matchLabels:
      app: demo-api               # El Deployment controla Pods con esta etiqueta
  template:
    metadata:
      labels:
        app: demo-api             # DEBE coincidir letra por letra con selector
    spec:
      # Endurecimiento a nivel Pod requerido por PSS "restricted"
      securityContext:
        runAsNonRoot: true
        runAsUser: 101            # Usuario no-root de nginx-unprivileged
        seccompProfile:
          type: RuntimeDefault
      containers:
        - name: nginx
          image: nginxinc/nginx-unprivileged:1.27-alpine
          ports:
            - containerPort: 8080 # Puerto real interno (no-root usa >1024)
          # Endurecimiento a nivel Contenedor requerido por PSS "restricted"
          securityContext:
            allowPrivilegeEscalation: false
            capabilities:
              drop: ["ALL"]
          resources:
            requests:
              cpu: 50m              # Mínimo para que kube-scheduler lo acomode
              memory: 64Mi
            limits:
              cpu: 200m             # Si pasa CPU se frena (throttling)
              memory: 128Mi         # Si pasa RAM muere con OOMKilled (137)
          readinessProbe:         # ¿Ya puede recibir tráfico del Service?
            httpGet:
              path: /
              port: 8080
            initialDelaySeconds: 3
            periodSeconds: 5
          livenessProbe:          # ¿Sigue vivo o hay que reiniciarlo?
            httpGet:
              path: /
              port: 8080
            initialDelaySeconds: 10
            periodSeconds: 10
---
apiVersion: v1
kind: Service
metadata:
  name: demo-api                  # Nombre DNS dentro de demo-dev: http://demo-api
  namespace: demo-dev
spec:
  type: ClusterIP                 # IP fija interna (solo dentro del clúster)
  selector:
    app: demo-api                 # El imán: busca Pods con etiqueta app=demo-api
  ports:
    - name: http
      port: 80                    # Puerto que expone el Service hacia el clúster
      targetPort: 8080            # Puerto real donde escucha el contenedor
```

> **Si quieres usar tu propia imagen `demo-segura:v1` (puerto `8000`, `USER 10001`):**  
> Primero cárgala en Minikube (`minikube image load demo-segura:v1 -p mi-cluster`), luego cambia `image: demo-segura:v1`, `imagePullPolicy: IfNotPresent`, `runAsUser: 10001`, `containerPort: 8000`, `targetPort: 8000` y el `path: /healthz` en las probes.

---

## 3. `02-pdb.yaml` (Seguro de vida contra mantenimientos)

Garantiza que durante un mantenimiento de nodos (`kubectl drain`) siempre quede vivo al menos `1` Pod de `demo-api`.

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: demo-api-pdb
  namespace: demo-dev             # Debe vivir en el mismo namespace que los Pods
spec:
  minAvailable: 1                 # Nunca apagar todos juntos; mínimo 1 sano siempre
  selector:
    matchLabels:
      app: demo-api               # Coincide con las etiquetas de los Pods protegidos
```

---

## 4. `03-workloads.yaml` (`StatefulSet` + `DaemonSet` + `CronJob`)

Ejemplos completos y **compatibles con `PSS restricted`** para ver en pantalla nombres ordenados con PVC propio (`demo-db-0`, `demo-db-1`), 1 Pod por cada Nodo (`demo-agente`), y tareas programadas (`demo-reporte`).

```yaml
# Servicio Headless (sin IP fija) requerido por StatefulSet para dar DNS único a demo-db-0 / demo-db-1
apiVersion: v1
kind: Service
metadata:
  name: demo-db-headless
  namespace: demo-dev
spec:
  clusterIP: None
  selector:
    app: demo-db
  ports:
    - port: 5432
      name: postgres
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: demo-db
  namespace: demo-dev
spec:
  serviceName: demo-db-headless
  replicas: 2                     # Creará demo-db-0 y luego demo-db-1 en orden
  selector:
    matchLabels:
      app: demo-db
  template:
    metadata:
      labels:
        app: demo-db
    spec:
      securityContext:
        runAsNonRoot: true
        runAsUser: 70             # UID oficial del usuario postgres en alpine
        runAsGroup: 70
        fsGroup: 70               # Permiso de grupo al montar el disco PVC
        seccompProfile:
          type: RuntimeDefault
      containers:
        - name: postgres
          image: postgres:16-alpine
          env:
            - name: POSTGRES_DB
              value: appdb
            - name: POSTGRES_USER
              value: appuser
            - name: POSTGRES_PASSWORD
              value: demo123      # En Lección 17 se reemplaza por secretKeyRef
            - name: PGDATA
              # Subcarpeta obligatoria para evitar choque con lost+found del disco
              value: /var/lib/postgresql/data/pgdata
          ports:
            - containerPort: 5432
          securityContext:
            allowPrivilegeEscalation: false
            capabilities:
              drop: ["ALL"]
          resources:
            requests: { cpu: 100m, memory: 128Mi }
            limits:   { cpu: 300m, memory: 256Mi }
          volumeMounts:
            - name: data
              mountPath: /var/lib/postgresql/data
  # Cada réplica recibe su propio disco independiente (data-demo-db-0 y data-demo-db-1)
  volumeClaimTemplates:
    - metadata:
        name: data
        labels:
          app: demo-db
      spec:
        accessModes: ["ReadWriteOnce"]
        resources:
          requests:
            storage: 256Mi
---
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: demo-agente
  namespace: demo-dev
spec:
  selector:
    matchLabels:
      app: demo-agente
  template:
    metadata:
      labels:
        app: demo-agente
    spec:
      securityContext:
        runAsNonRoot: true
        runAsUser: 10001
        seccompProfile:
          type: RuntimeDefault
      containers:
        - name: agente
          image: busybox:1.36
          command: ["sh", "-c", "while true; do echo \"agente vivo en $(hostname)\"; sleep 30; done"]
          securityContext:
            allowPrivilegeEscalation: false
            capabilities:
              drop: ["ALL"]
          resources:
            requests: { cpu: 20m, memory: 32Mi }
            limits:   { cpu: 50m, memory: 64Mi }
---
apiVersion: batch/v1
kind: CronJob
metadata:
  name: demo-reporte
  namespace: demo-dev
spec:
  schedule: "*/15 * * * *"        # Cada 15 minutos
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: OnFailure
          securityContext:
            runAsNonRoot: true
            runAsUser: 10001
            seccompProfile:
              type: RuntimeDefault
          containers:
            - name: reporte
              image: busybox:1.36
              command: ["sh", "-c", "date; echo conciliacion ok"]
              securityContext:
                allowPrivilegeEscalation: false
                capabilities:
                  drop: ["ALL"]
              resources:
                requests: { cpu: 20m, memory: 32Mi }
                limits:   { cpu: 50m, memory: 64Mi }
```

---

## 5. `04-configmap-secret.yaml` (Lección 17: Configuración fuera del código)

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: demo-config
  namespace: demo-dev
data:
  APP_ENV: "desarrollo"
  API_TIMEOUT: "30s"
---
apiVersion: v1
kind: Secret
metadata:
  name: demo-secreto
  namespace: demo-dev
type: Opaque
# stringData acepta texto plano y K8s lo convierte a Base64 al guardarlo en etcd.
# RECUERDA: Base64 NO es cifrado; nunca subas Secret real a Git sin kubeseal.
stringData:
  DB_USER: "appuser"
  DB_PASS: "SuperSecretoDemo123"
```

---

## 6. `05-ingress.yaml` (Lección 18: Exponer por dominio HTTP con NGINX Ingress)

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: demo-ingress
  namespace: demo-dev
spec:
  ingressClassName: nginx         # Usa el addon ingress que encendimos en minikube
  rules:
    - host: demo.local            # Dominio virtual que escuchará el recepcionista
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: demo-api    # Envía tráfico al Service demo-api (puerto 80)
                port:
                  number: 80
```

---

## 7. `06-pod-roto-practica.yaml` (Para practicar diagnóstico en 3 capas)

Está configurado para **pasar el filtro de entrada (`PSS restricted` y `Quota`)**, pero fallar al intentar descargar la imagen (`ImagePullBackOff`) para que practiques `get → describe → logs`.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: pod-roto-practica
  namespace: demo-dev
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 101
    seccompProfile:
      type: RuntimeDefault
  containers:
    - name: app
      # Tag inexistente a propósito para provocar ErrImagePull / ImagePullBackOff
      image: nginxinc/nginx-unprivileged:tag-que-no-existe
      securityContext:
        allowPrivilegeEscalation: false
        capabilities:
          drop: ["ALL"]
      resources:
        requests: { cpu: 50m, memory: 64Mi }
        limits:   { cpu: 100m, memory: 128Mi }
```

---

## 8. `10-blue-green.yaml` y `11-canary.yaml` (Estrategias S7 listas para ejecutar)

Ambas plantillas viven en `practicas/02-kubernetes/` y cumplen con los **4 candados de `PSS restricted`** + `requests`/`limits`:

- **[`10-blue-green.yaml`](./practicas/02-kubernetes/10-blue-green.yaml):** Levanta `demo-bg-blue` (`blue-v1`) y `demo-bg-green` (`green-v2`) más un `Service` único `demo-bg` apuntando inicialmente a `color: blue`. El cambio instantáneo ocurre con:
  ```bash
  kubectl patch svc demo-bg -n demo-dev -p '{"spec":{"selector":{"color":"green"}}}'
  ```
- **[`11-canary.yaml`](./practicas/02-kubernetes/11-canary.yaml):** Levanta `demo-canary-stable` (4 réplicas por defecto para respetar la cuota de `15` Pods en `demo-dev`, escalable a `9` para 90/10 exacto) y `demo-canary-canary` (1 réplica). El `Service` `demo-canary` filtra **solo por `app: demo-canary`** (sin `track`), repartiendo tráfico de forma proporcional entre ambos Deployments.

---

## 9. `12-probes-hpa.yaml` (Probes separados + Autoescalado HPA en S8)

Plantilla de la **Sesión 8** con los 3 Probes (`startupProbe`, `livenessProbe`, `readinessProbe`) bien configurados y un `HorizontalPodAutoscaler` (`autoscaling/v2`) listo para probar escalado horizontal por CPU:
- **[`12-probes-hpa.yaml`](./practicas/02-kubernetes/12-probes-hpa.yaml):** Incluye `resources.requests.cpu: 50m` obligatorios para que `HPA` calcule porcentaje (`averageUtilization: 60`) y escala de `1` a `5` réplicas (compatible con `PSS restricted` en `demo-dev`).

---

## 10. `13-rbac-kyverno-ejemplo.yaml` (RBAC Mínimo Privilegio + Kyverno S9)

Plantilla de la **Sesión 9**:
- **[`13-rbac-kyverno-ejemplo.yaml`](./practicas/02-kubernetes/13-rbac-kyverno-ejemplo.yaml):** La Parte A crea `ServiceAccount demo-sa` + `Role demo-leer-configmaps` (solo `get`/`list` en `configmaps`) + `RoleBinding` para probar `kubectl auth can-i`. La Parte B incluye `ClusterPolicy` de Kyverno comentadas (`:latest` prohibido con `exclude` de namespaces de sistema y `requests`/`limits` obligatorios en modo `Enforce`).

---

## 11. `14-kustomize-base-overlays/` (Kustomize Base + Overlays S11)

Kit completo de **Sesión 11** en [`practicas/02-kubernetes/14-kustomize-base-overlays/`](./practicas/02-kubernetes/14-kustomize-base-overlays/):
- **`base/deployment-service.yaml` + `base/kustomization.yaml`:** Manifiesto base compatible con `PSS restricted` y puerto `name: http` (para `ServiceMonitor`).
- **`overlays/dev/` y `overlays/prod/`:** Separan `namespace` (`demo-dev` vs `demo-prod`) y usan `includeSelectors: false` para escalar réplicas (`1` vs `3`) sin chocar con el **`selector` inmutable** de Kubernetes.

---

## 12. `15-helm-demo-chart/` (Helm Chart Completo con `templates/` S11)

Chart funcional de **Sesión 11** en [`practicas/02-kubernetes/15-helm-demo-chart/`](./practicas/02-kubernetes/15-helm-demo-chart/):
- Incluye `Chart.yaml`, `values.yaml` (con clave `replicas`), `values-prod.yaml` y una carpeta **`templates/` completa** (`deployment.yaml` y `service.yaml`) compatible con `helm lint`, `helm template`, `helm install`, `helm upgrade` y `helm rollback`.

---

## 13. `16-pipeline-ci-cd-ejemplo.yml` (Pipeline DevSecOps Completo S10)

Pipeline GitLab CI de referencia en [`practicas/02-kubernetes/16-pipeline-ci-cd-ejemplo.yml`](./practicas/02-kubernetes/16-pipeline-ci-cd-ejemplo.yml):
- Recorre las etapas `build`, `unit_tests`, `quality_lint`, `iac_scan`, `gate_imagen` (`trivy image --exit-code 1`), `secretos_scan` (con **`dependencies: []`** y verificación contra `secret.yaml`), `generar_sbom` (`syft` → `sbom.cdx.json`), `firmar_imagen` (`cosign`) y despliegue declarativo.
