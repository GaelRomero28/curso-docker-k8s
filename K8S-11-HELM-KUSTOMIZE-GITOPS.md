# K8s 11 — Sesión 11: Empaquetado y Despliegue Declarativo (`Helm`, `Kustomize` y `GitOps`)

> **El problema que resuelve Sesión 11:**  
> Si tienes 6 archivos YAML (`Deployment`, `Service`, `ConfigMap`, `Ingress`, `PVC`, `HPA`) y los copias y pegas en carpetas para `dev`, `qa` y `prod`, a las tres semanas nadie sabe qué versión está en producción ni qué cambió a mano alguien de madrugada. **Helm**, **Kustomize** y **GitOps** eliminan el *copy-paste* y la edición manual en el clúster.

![Sesión 11: Helm, Kustomize y GitOps con GitLab](./assets/16-sesion-11-helm-kustomize-gitops.jpg)

---

## 0. Panorama General: ¿Cuándo usar Helm, Kustomize o ambos?

```mermaid
flowchart TD
    GIT["Repositorio Git (Única Fuente de Verdad)"] --> HELM["Helm: Chart.yaml + templates/ + values-{env}.yaml<br/>Ideal: paquetes versionados y software de terceros"]
    GIT --> KUST["Kustomize: base/ + overlays/{dev,qa,prod}<br/>Ideal: YAML puro + parches por entorno (nativo en kubectl)"]
    HELM -->|Commit / MR + Pipeline| CL["Clúster Kubernetes (dev / qa / prod)"]
    KUST -->|kubectl apply -k| CL
```

| Característica | **Helm** | **Kustomize** |
| --- | --- | --- |
| **Cómo trabaja** | Motor de **plantillas Go** (`{{ .Values.replicas }}`) rellenadas con archivos `values.yaml`. | **Sin plantillas:** toma YAML puros en `base/` y les aplica capas de parches (*overlays*) por entorno. |
| **Dónde vive en CLI** | Binario propio (`helm install`, `helm upgrade`, `helm rollback`). | **Integrado dentro de `kubectl`** (`kubectl kustomize`, `kubectl diff -k`, `kubectl apply -k`). |
| **Ventaja estrella** | Maneja **releases versionados** con historial (`helm history`) y empaqueta stacks gigantes (Prometheus, Kyverno) en 1 comando. | Todo el YAML base sigue siendo válido por sí solo; no peleas con llaves `{{ ... }}` ni indentación rota en plantillas. |
| **Reversión (`Rollback`)** | `helm rollback <release> <revision>` (o vía GitOps con `git revert`). | En GitOps: **`git revert HEAD --no-edit`** + pipeline aplicando `kubectl apply -k`. |

---

## 1. GitOps: *"Lo que no está en Git, no existe en el clúster"*

Las **3 reglas de oro de GitOps** (ya sea con GitLab CI/CD Agent, ArgoCD o Flux):
1. **Declarativo:** Todo el estado deseado vive en archivos dentro de Git.
2. **Versionado e inmutable:** Prohibido correr `kubectl edit` o `kubectl patch` a mano en producción (a la siguiente sincronización, el cambio manual se borra y queda rastro de *drift*).
3. **Trazabilidad total:** ¿Quién subió réplicas de 2 a 8 el martes a las 11:00 p. m.? Lo ves en `git log`. ¿Salió mal? **`git revert HEAD`** dispara el pipeline y devuelve el clúster exactamente al estado anterior.

---

## 2. Los 3 Tropiezos Reales de Sesión 11 (Evítalos en tu Lab y Proyecto)

### ⚠️ Trampa #1: La colisión del **`selector` inmutable** en Kustomize
En Kubernetes, el campo `spec.selector.matchLabels` de un `Deployment` **NO puede modificarse una vez creado**.
- **Qué pasa en muchos laboratorios:** Pones tanto `overlays/dev` como `overlays/prod` apuntando al **mismo namespace**, y además usas `labels:` con **`includeSelectors: true`** añadiendo `ambiente: dev` en un overlay y `ambiente: prod` en otro.
- **Resultado al aplicar `prod` encima de `dev`:** Kubernetes responde error `spec.selector: Invalid value ... field is immutable`.
- **Las 2 soluciones correctas:**
  1. **La mejor práctica real:** Separa cada overlay en su **propio `namespace`** (`namespace: demo-dev`, `namespace: demo-qa`, `namespace: demo-prod`), como ya hace nuestro kit [`practicas/02-kubernetes/14-kustomize-base-overlays/`](./practicas/02-kubernetes/14-kustomize-base-overlays/).
  2. Si alguna etiqueta es solo informativa (`ambiente`, `owner`), pon **`includeSelectors: false`** (solo etiqueta metadatos, sin tocar el selector).

### ⚠️ Trampa #2: Chart de Helm sin carpeta `templates/` o clave de `values` equivocada
- Si creas `Chart.yaml` y `values.yaml`, pero olvidas crear los manifiestos dentro de **`templates/`**, `helm install` **no marca error de sintaxis**: simplemente instala un *release* vacío con **0 Pods**.
- Además, cada Chart nombra sus llaves en `values.yaml` a su manera (ej. `replicas: 3` vs `replicaCount: 3`). Antes de pasar `--set`, ejecuta siempre:
  ```bash
  helm show values <ruta-chart>
  ```

### ⚠️ Trampa #3: Aplicar cambios de golpe sin previsualizar el `diff`
Antes de tocar el clúster con `apply -k` o `helm upgrade`, SIEMPRE inspecciona qué se va a generar y compara entornos en local:
```bash
# 1. Ver exactamente qué YAML finales construye Kustomize sin tocar el clúster
kubectl kustomize practicas/02-kubernetes/14-kustomize-base-overlays/overlays/dev

# 2. Comparar diferencias exactas entre Dev y Prod (Bash / WSL2)
diff -u \
  <(kubectl kustomize practicas/02-kubernetes/14-kustomize-base-overlays/overlays/dev) \
  <(kubectl kustomize practicas/02-kubernetes/14-kustomize-base-overlays/overlays/prod) || true

# 3. Ver diferencias contra lo que ya vive en el clúster antes de aplicar
kubectl diff -k practicas/02-kubernetes/14-kustomize-base-overlays/overlays/dev
```

---

## 3. Kits Ejecutables Listos para Tu Laboratorio (`14` y `15`)

Hemos creado dos ejemplos completos, mínimos y compatibles con `PSS restricted` para que no choques con carpetas vacías ni selectores rotos:

1. **Kustomize (`base` + `overlays/dev` + `overlays/prod`):**  
   Carpeta [`practicas/02-kubernetes/14-kustomize-base-overlays/`](./practicas/02-kubernetes/14-kustomize-base-overlays/).
   ```bash
   kubectl apply -k practicas/02-kubernetes/14-kustomize-base-overlays/overlays/dev
   kubectl apply -k practicas/02-kubernetes/14-kustomize-base-overlays/overlays/prod
   kubectl get deploy,svc -n demo-dev -n demo-prod
   ```

2. **Helm Chart completo (incluye `templates/deployment.yaml` y `service.yaml`):**  
   Carpeta [`practicas/02-kubernetes/15-helm-demo-chart/`](./practicas/02-kubernetes/15-helm-demo-chart/).
   ```bash
   # Validar sintaxis y renderizado antes de instalar
   helm lint practicas/02-kubernetes/15-helm-demo-chart/
   helm template demo-app practicas/02-kubernetes/15-helm-demo-chart/ --values practicas/02-kubernetes/15-helm-demo-chart/values-prod.yaml

   # Instalar, actualizar, ver historial y revertir en 1 orden
   helm install demo-app practicas/02-kubernetes/15-helm-demo-chart/ -n demo-dev
   helm upgrade demo-app practicas/02-kubernetes/15-helm-demo-chart/ -n demo-dev --set replicas=2
   helm history demo-app -n demo-dev
   helm rollback demo-app 1 -n demo-dev
   ```

---

## 4. Checklist y Asignación Asíncrona (S11)

- [ ] Previsualizar `kubectl kustomize` y comparar `overlays/dev` vs `overlays/prod` con `diff -u`.
- [ ] Validar nuestro Helm Chart con `helm lint` + `helm template`, instalar, hacer `upgrade --set replicas=...`, revisar `helm history` y ejecutar `helm rollback`.
- [ ] Practicar un ciclo GitOps real: cambio en Git → commit/push → verificar en clúster → **`git revert HEAD --no-edit`** → confirmar vuelta atrás automática.
- [ ] **Asignación asíncrona:** Diseñar la estrategia de entornos con GitLab para tu equipo: ¿ramas por entorno o carpetas `overlays/`?, qué ramas van protegidas y quién aprueba el paso a `prod`.
