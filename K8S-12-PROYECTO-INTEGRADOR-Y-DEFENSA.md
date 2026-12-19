# K8s 12 — Sesión 12: Proyecto Integrador End-to-End, Homologación y Defensa en Vivo

> **El cierre del programa (`S1 → S12`):**  
> Ya no se trata de comandos sueltos ni sesiones aisladas. En la **Sesión 12** conectas **todo el ciclo de vida** en una sola aplicación limpia, segura, observable y reversible — y la defiendes en vivo con evidencia real y 4 pruebas de recuperación ante fallos.

![Sesión 12: Arquitectura Integradora End-to-End y Defensa](./assets/17-sesion-12-arquitectura-integradora-defensa.jpg)

---

## 0. Tu Mapa Maestro End-to-End (`S1 → S12` en un solo flujo)

```mermaid
flowchart LR
    S2["1. Dockerfile (S2)<br/>Multi-stage + USER no-root"] --> S10["2. GitLab CI/CD (S10)<br/>pytest + Trivy Gate + Syft SBOM + cosign"]
    S10 --> S11["3. Empaquetado (S11)<br/>Helm / Kustomize (dev / qa / prod)"]
    S11 --> S67["4. Config, Red y Disco (S6–S7)<br/>ConfigMap + SealedSecret + Ingress TLS + PVC"]
    S67 --> S89["5. Operación y Blindaje (S8–S9)<br/>Probes + HPA/KEDA + Prom/Grafana/Loki + RBAC/PSS/Kyverno"]
    S89 --> S12["6. Defensa S12<br/>Narrativa 10–15 min + Caos controlado"]
```

---

## 1. Modelo de Evaluación y Rúbrica Oficial (`100%` del Proyecto)

Ponderación del programa completo: **40% Examen de bloque + 60% Proyecto Integrador**. Dentro de tu proyecto, los puntos se ganan demostrando evidencia viva en **9 criterios**:

| Criterio evaluado | Peso | Sesión base | Qué verifican los evaluadores en vivo |
| --- | --- | --- | --- |
| **1. Imagen segura multi-stage no-root** | **15%** | `S2` | Dockerfile optimizado, `USER` sin privilegios (`10001`), sin secretos y con `trivy image` limpio. |
| **2. Pipeline CI/CD: Gate + SBOM + Firma** | **20%** | `S10` | `.gitlab-ci.yml` en verde: pruebas, gate duro `Trivy`, `sbom.cdx.json` (`Syft`) y firma `cosign`. |
| **3. Despliegue declarativo (`Helm` / `Kustomize`)** | **15%** | `S11` | Estructura limpia (`templates/` completo en Helm o `base/`+`overlays/` en Kustomize) separando `dev`/`qa`/`prod`. |
| **4. Configuración y Secretos** | **10%** | `S6` | Separación de `ConfigMap` y `Secret`/`SealedSecret` (nunca secretos en claro en Git). |
| **5. Red y Persistencia correctas** | **10%** | `S7` | `Service` estable + `Ingress` (+ TLS) y `PVC` en estado `Bound` con persistencia real. |
| **6. Probes y Autoescalado** | **10%** | `S8` | `startup`/`liveness`/`readiness` diferenciados + `requests` declarados + `HPA` (o `KEDA`) escalando con carga. |
| **7. Observabilidad mínima** | **10%** | `S8` | `ServiceMonitor` `ACTIVE` (`up == 1`) + Dashboard en Grafana + logs filtrables en Loki (`{namespace="..."}`). |
| **8. Seguridad del Clúster aplicada** | **5%** | `S5 / S9` | `RBAC` mínimo (`can-i`), anónimo bloqueado, `PSS restricted` compatible y políticas `Kyverno`. |
| **9. Defensa y Criterio Técnico** | **5%** | `S12` | Claridad al justificar decisiones y ejecutar las **4 pruebas de recuperación** en tiempo real. |

---

## 2. Plan de Homologación en Directorio Único (Cero Caos Antes de Defender)

El error número uno el día de la defensa es tener manifiestos regados en 4 carpetas con nombres distintos de app, puertos cambiados o namespaces con errores tipográficos. Antes de ensayar, concentra todo en **un directorio único limpio** siguiendo estas **4 reglas**:

1. **Namespaces limpios y coherentes (`demo-dev`, `demo-qa`, `demo-prod`):**  
   Sin typos ni mezcla de nombres antiguos. Misma estructura en todo el repo.
2. **Misma imagen fija y ya cargada (nunca `:latest`):**  
   Si trabajas offline o en sandbox `minikube`, valida antes con `minikube image ls -p mi-cluster` que tu versión exacta esté dentro de los nodos.
3. **Los 4 candados de `PSS restricted` en TODOS tus Pods/Deployments:**  
   ```yaml
   securityContext:          # En el Pod (spec.template.spec.securityContext)
     runAsNonRoot: true
     seccompProfile:
       type: RuntimeDefault
   containers:
     - securityContext:      # En el Contenedor
         allowPrivilegeEscalation: false
         capabilities:
           drop: ["ALL"]
   ```
4. **Puerto nombrado `name: http` en el `Service`:**  
   Si olvidas `name: http`, el `ServiceMonitor` marca `DROPPED` el día de la defensa y tu gráfica de Grafana quedará vacía.

---

## 3. Guion de Defensa Cronometrado (`10–15 min`) y 4 Pruebas en Vivo

> **Regla de oro ante evaluadores:** *"La honestidad técnica respaldada con evidencia en vivo vale infinitamente más que prometer que 'funciona en otro archivo'."* Si algo quedó pendiente o en modo `Audit`, dilo claro y explícalo en tu plan a 30 días.

| Bloque de la defensa | Tiempo | Qué muestras y explicas |
| --- | --- | --- |
| **1. Contexto de negocio** | `2 min` | Qué servicio homologaste, qué problema operativo resuelve y cómo encaja en los ambientes `dev/qa/prod`. |
| **2. Recorrido DevSecOps** | `5 min` | Enseñas el pipeline (`Git push → Trivy gate → sbom.cdx.json → cosign`) y cómo llega por Helm/Kustomize con `ConfigMap/SealedSecret`, `Ingress` y `Grafana/Loki`. |
| **3. 3 Decisiones Técnicas** | `3 min` | Por qué elegiste estrategia de despliegue (Rolling/Blue-Green/Canary), tus umbrales de `HPA`/Probes/SLO, y tu blindaje (`RBAC` + `PSS restricted`). |
| **4. Demostración de Caos y Recuperación** | `3 min` | Ejecutas las **4 pruebas obligatorias en vivo** (comandos abajo). |
| **5. Plan de adopción a 30 días** | `2 min` | Qué se adopta en la semana 1, 2, 3 y 4 dentro de tu equipo real, dependencias y riesgos. |

### Las 4 Pruebas de Recuperación Obligatorias en Vivo
```bash
# Prueba 1: Autocuración (matar un Pod y ver el ReplicaSet recrearlo al instante)
kubectl delete pod -l app=demo-api -n demo-dev
kubectl get pods -l app=demo-api -n demo-dev -w

# Prueba 2: Persistencia real (escribir en volumen -> borrar Pod -> confirmar que sobrevive)
kubectl exec deploy/demo-db -n demo-dev -- sh -c 'echo "defensa-ok" > /data/test.txt'
kubectl delete pod -l app=demo-db -n demo-dev
kubectl wait --for=condition=ready pod -l app=demo-db -n demo-dev --timeout=90s
kubectl exec deploy/demo-db -n demo-dev -- cat /data/test.txt

# Prueba 3: Rollback garantizado (subir cambio -> revertir con rollout undo en segundos)
kubectl set image deploy/demo-api web=nginxinc/nginx-unprivileged:1.27.3-alpine -n demo-dev
kubectl rollout undo deploy/demo-api -n demo-dev
kubectl rollout status deploy/demo-api -n demo-dev

# Prueba 4: Escalado y Observabilidad bajo carga
hey -z 30s -c 20 http://<IP-O-SERVICE>/
kubectl get hpa -n demo-dev
```

---

## 4. Plantilla de Plan de Adopción a 30 Días y Checklist Final

| Semana | Meta realista para llevarlo a tu oficina sin romper producción |
| --- | --- |
| **Semana 1 (Contenedores limpios)** | Estandarizar `Dockerfile` multi-stage no-root + `.dockerignore` + `trivy image` en pipelines existentes. |
| **Semana 2 (Gobernanza base)** | Ordenar namespaces `dev/qa/prod`, declarar `requests`/`limits`, `Probes` reales (`startup/liveness/readiness`) y `PSS` empezando en modo `warn`/`audit`. |
| **Semana 3 (Observabilidad y Secretos)** | Centralizar métricas (`Prometheus` + `ServiceMonitor` con `name: http`), logs (`Loki` sin PII) y migrar secretos de Git a `SealedSecrets` o gestor externo. |
| **Semana 4 (Empaquetado y Blindaje)** | Empaquetar servicios en `Helm` / `Kustomize`, activar `Kyverno` progresivo (`Audit → Enforce`), `cosign` y definir el primer `SLO` formal (`99.9%`). |

### Checklist antes de presentar
- [ ] Directorio único homologado desplegado limpio en `demo-dev` / `demo-qa` / `demo-prod`.
- [ ] Evidencia capturada (comando + salida real) de cada uno de los **9 criterios** de la rúbrica.
- [ ] Ensayo completo cronometrado entre **10 y 15 minutos** pasando las 4 pruebas de recuperación sin improvisar comandos.
- [ ] Plan de adopción a **30 días** redactado para presentar al cierre.
