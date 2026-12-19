# Bloque 2 Final (S9–S12) — Seguridad del Clúster, CI/CD Seguro, GitOps y Defensa

> **Requisitos previos:** Haber completado [`S4-S5-KUBERNETES-PULIDO-ALUMNO.md`](./S4-S5-KUBERNETES-PULIDO-ALUMNO.md) y [`S6-S8-KUBERNETES-PULIDO-ALUMNO.md`](./S6-S8-KUBERNETES-PULIDO-ALUMNO.md).  
> **De qué trata este cierre:** Ya sabes desplegar, configurar y monitorear. En estas últimas 4 sesiones blindas el clúster (**S9**), automatizas la cadena de custodia desde Git con escaneos y firma (**S10**), eliminas los YAML repetidos con Helm/Kustomize y GitOps (**S11**) y demuestras todo recuperándose de fallos reales (**S12**).

---

## S9 Pulido — Seguridad del Clúster (`RBAC`, Auditoría, `Kyverno` y `cosign`)

![Sesión 9: Seguridad con RBAC, audit.log, Kyverno y cosign](./assets/14-sesion-9-seguridad-rbac-kyverno-cosign.jpg)

### 1. Analogía rápida: El Edificio con 4 Filtros antes de la Bóveda (`etcd`)
Cada comando `kubectl` atraviesa **4 puertas** antes de guardarse en Kubernetes:
1. **Autenticación:** *"¿Quién eres?"* (el usuario **`system:anonymous`** siempre debe recibir `no`).
2. **Autorización (`RBAC`):** *"¿Qué permisos exactos tienes?"*
   - **`ServiceAccount`:** la credencial del Pod/usuario.
   - **`Role` vs `ClusterRole`:** lista de verbos (`get`, `list`, `delete`) y recursos en **1 namespace** (`Role`) o en **todo el clúster** (`ClusterRole`).
   - **`RoleBinding`:** une quién con qué rol. Regla: **jamás** des `cluster-admin` ni `verbs: ["*"]` a una aplicación.
3. **Admission Controllers (`PSS` + `Kyverno`):** El guardia antes de escribir en `etcd`. Puede **auditar** (registrar el aviso en `Audit`) o **rechazar en seco** (`Enforce` → `denied the request`) si intentas subir imágenes `:latest`, Pods como `root` o sin `limits`.
4. **Auditoría (`audit.log`) + Firma (`verifyImages`):** El `audit.log` en el Control Plane anota en JSON quién tocó qué, mientras **`cosign`** confirma que la imagen fue firmada por tu pipeline.

### 2. Comandos esenciales de S9 (`practicas/02-kubernetes/13-rbac-kyverno-ejemplo.yaml`)
```bash
# 1. Aplicar RBAC de mínimo privilegio y comprobar con can-i
kubectl apply -f practicas/02-kubernetes/13-rbac-kyverno-ejemplo.yaml
kubectl auth can-i get configmaps --as=system:serviceaccount:demo-dev:demo-sa -n demo-dev      # -> yes
kubectl auth can-i delete deployments --as=system:serviceaccount:demo-dev:demo-sa -n demo-dev  # -> no
kubectl auth can-i get secrets --as=system:anonymous -n demo-dev                              # -> no

# 2. Instalar Kyverno (recuerda agregar el repo primero!) y ver políticas
helm repo add kyverno https://kyverno.github.io/kyverno/
helm repo update kyverno
helm install kyverno kyverno/kyverno -n kyverno --create-namespace
kubectl get pods -n kyverno   # Espera 1/1 Ready antes de aplicar ClusterPolicy para evitar webhook timeout

# 3. Probar bloqueo a un contenedor root sin crear archivos extra
kubectl run test-root --image=busybox:1.36 -n demo-dev --restart=Never \
  --overrides='{"spec":{"securityContext":{"runAsUser":0}}}'
```
> **Ojo en clase:** Si aplicas una `ClusterPolicy` global en modo `Enforce`, excluye siempre namespaces de infraestructura (`kube-system`, `kyverno`, `monitoreo`, `keda`, `metallb-system`) para no romper tus herramientas de clúster.

---

## S10 Pulido — CI/CD Seguro (`Trivy`, Gate de Secretos, `SBOM` y `cosign`)

![Sesión 10: CI/CD Seguro con Pipeline, Trivy, SBOM y Cosign](./assets/15-sesion-10-cicd-trivy-sbom-cosign.jpg)

### 1. Analogía rápida: La Fábrica Sellada (Cadena de Custodia)
En una empresa madura **ningún desarrollador sube una imagen hecha en su laptop a producción**. Todo pasa por el pipeline (`practicas/02-kubernetes/16-pipeline-ci-cd-ejemplo.yml`):
1. **`build` + `unit_tests`:** Compila desde Git y corre `pytest`.
2. **`iac_scan` + `gate_imagen` (Trivy):** `trivy image --exit-code 1 --severity HIGH,CRITICAL --ignore-unfixed`. Si hay CVEs remediables, el pipeline **se para en rojo** (se remedia la imagen base, nunca se desactiva el gate).
3. **Gate de secretos (`dependencies: []`):** Analiza solo el código fuente (usa `dependencies: []` para no escanear reportes o `.tar` heredados con falsos positivos). **Cuidado:** nunca dejes `secret.yaml` o llaves temporales al hacer `git add .`.
4. **`SBOM` (`sbom.cdx.json` con `Syft`):** El "etiquetado nutricional" exacto de librerías dentro de tu imagen para saber en minutos si te afecta una nueva vulnerabilidad sin recompilar.
5. **`cosign`:** Estampa su sello criptográfico sobre la imagen; luego **Kyverno (`S9`)** exige esa firma antes de arrancarla en el clúster.

### 2. Pruébalo en local antes de hacer `git push`
```bash
git status -s                                              # Verifica que no haya secret.yaml ni .pem sin ignorar
trivy config --severity HIGH,CRITICAL . --format table     # Escanea tus YAML y Dockerfiles
trivy image --exit-code 1 --severity HIGH,CRITICAL --ignore-unfixed demo-segura:v1
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
  anchore/syft docker:demo-segura:v1 -o cyclonedx-json > /tmp/sbom.cdx.json
```

---

## S11 Pulido — `Helm`, `Kustomize` y `GitOps`

![Sesión 11: Helm, Kustomize y GitOps con GitLab](./assets/16-sesion-11-helm-kustomize-gitops.jpg)

### 1. Cuándo usar cada herramienta (y qué significa GitOps)
- **`Helm`:** Gestor de paquetes (`Chart.yaml` + `templates/` + `values-{env}.yaml`). Excelente para versiones completas (`helm upgrade`, `helm history`, `helm rollback`). *Ojo:* si `templates/` está vacío, instala 0 objetos; revisa nombres de variables con `helm show values`.
- **`Kustomize`:** YAML puro sin llaves `{{ }}` (`base/` + `overlays/dev`, `overlays/prod`). Viene integrado dentro de `kubectl apply -k` y `kubectl diff -k`.
- **`GitOps`:** *"Lo que no está en Git, no existe en el clúster."* Nadie hace `kubectl edit` directo en prod; todo pasa por commit / Merge Request y revertir equivale a **`git revert HEAD`**.

### 2. Trampa mortal en Kustomize (`selector` inmutable) + Kits ejecutables
- Si pones `overlays/dev` y `overlays/prod` apuntando al **mismo namespace** y añades `labels` distintos con **`includeSelectors: true`**, Kubernetes falla al aplicar (`Deployment.spec.selector is immutable`). **Solución:** cada ambiente lleva su **propio `namespace`** (`demo-dev` vs `demo-prod`).
```bash
# Kit Kustomize listo (practicas/02-kubernetes/14-kustomize-base-overlays/)
kubectl kustomize practicas/02-kubernetes/14-kustomize-base-overlays/overlays/dev | head -n 30
kubectl apply -k practicas/02-kubernetes/14-kustomize-base-overlays/overlays/dev

# Kit Helm completo con templates/ (practicas/02-kubernetes/15-helm-demo-chart/)
helm lint practicas/02-kubernetes/15-helm-demo-chart/
helm install demo-app practicas/02-kubernetes/15-helm-demo-chart/ -n demo-dev
helm upgrade demo-app practicas/02-kubernetes/15-helm-demo-chart/ -n demo-dev --set replicas=2
helm rollback demo-app 1 -n demo-dev
```

---

## S12 Pulido — Proyecto Integrador y 4 Pruebas de Recuperación en Vivo

![Sesión 12: Arquitectura Integradora End-to-End y Defensa](./assets/17-sesion-12-arquitectura-integradora-defensa.jpg)

Para cerrar el curso (`40% examen + 60% proyecto`) sin caos ni excusas de última hora:
1. **Homologa en 1 solo directorio:** mismos nombres (`demo-dev`, `demo-qa`, `demo-prod`), etiqueta de imagen fija, los **4 candados `PSS restricted`** en cada Pod y puerto **`name: http`** en tu `Service` para que Prometheus nunca marque `DROPPED`.
2. **Prepara tu defensa (`10–15 min`):** Contexto (2 min) → Recorrido Pipeline + Clúster (5 min) → 3 decisiones técnicas (3 min) → **4 pruebas en vivo** (3 min) → Plan a 30 días (2 min).
   - **Las 4 pruebas:** (a) Matar Pod y ver al `ReplicaSet` recrearlo, (b) Borrar Pod con `PVC` y recuperar el archivo, (c) Lanzar cambio y revertir con `kubectl rollout undo`, (d) Generar carga con `hey` y mostrar métricas + `HPA` subiendo réplicas.

---

## Tu Turno (4 Retos Finales de Graduación)

1. **Reto S9 (RBAC mínimo):** Aplica `13-rbac-kyverno-ejemplo.yaml` y comprueba con `kubectl auth can-i` qué responde para `get configmaps`, `get secrets` y `delete deployments` tanto como `demo-sa` como `system:anonymous`.
2. **Reto S10 (Auditoría local sin Pipeline):** Corre `trivy config` y `trivy image` sobre tu contenedor de Docker (`01-docker/Dockerfile.seguro`), genera `/tmp/sbom.cdx.json` con `syft` y ubica el tamaño y primer paquete Python listado.
3. **Reto S11 (`diff` entre entornos + `helm rollback`):** Compara las salidas de `kubectl kustomize` entre `overlays/dev` y `overlays/prod` (`14-kustomize-base-overlays`), instala `15-helm-demo-chart` en `demo-dev`, súbelo a `replicas=2` y vuelve atrás con `helm rollback`.
4. **Reto S12 (Simulacro cronometrado de 5 min):** Despliega `00-namespaces-cuotas.yaml`, `08-pvc-y-config-montado.yaml` y `12-probes-hpa.yaml`; luego mata un Pod en vivo, verifica que el archivo en disco sobrevive y mide tu tiempo de explicación.

---

## Checkpoint Final (6 Preguntas de Examen y Defensa)

1. **¿En qué se diferencia una política Kyverno en modo `Audit` de una en modo `Enforce`, y por qué conviene excluir `kube-system` al activarla?**
2. **¿Por qué el job de detección de secretos en GitLab CI debe llevar `dependencies: []` y qué pasa si olvidas un `secret.yaml` local antes de `git add .`?**
3. **¿Para qué sirve generar un archivo `sbom.cdx.json` en cada build si el gate de Trivy ya pasó en verde ese día?**
4. **¿Por qué al aplicar dos *overlays* de Kustomize (`dev` y `prod`) con etiquetas distintas (`includeSelectors: true`) en el mismo namespace Kubernetes te rechaza con error?**
5. **Si corres `helm install` sobre un Chart que solo tiene `Chart.yaml` y `values.yaml` (sin carpeta `templates/`), ¿qué ocurre en el clúster?**
6. **En tu defensa S12, si tu `Deployment` pasa `kubectl apply` en `demo-dev` sin errores pero tu compañero dice que Prometheus no grafica nada (`DROPPED`), ¿qué campo exacto revisas primero en el `Service`?**

<details>
<summary>Ver respuestas modelo claras</summary>

1. En `Audit` registra la violación en un reporte sin detener el despliegue; en `Enforce` el webhook rechaza el `kubectl apply` antes de guardar en `etcd` (`denied the request`). Excluir `kube-system`, `kyverno` o monitoreo evita bloquear componentes esenciales del propio clúster si alguno necesita volúmenes o permisos de nodo.
2. `dependencies: []` evita descargar artefactos de etapas anteriores (`imagen.tar` o reportes con hashes largos) que disparan falsos positivos de secretos. Si subes un `secret.yaml` local olvidado, GitLab Secret Detection / `secretos_scan` detendrá el pipeline en rojo al instante.
3. Las vulnerabilidades nuevas (CVEs de día cero) aparecen **después** de compilar la imagen. Tener el `sbom.cdx.json` guardado te permite saber en minutos exactamente qué versión de cada paquete lleva esa imagen sin tener que descargar ni reconstruir contenedores.
4. Porque `includeSelectors: true` altera `spec.selector.matchLabels` del `Deployment`, y en Kubernetes ese selector es **inmutable** tras crearse; intentar sobrescribir `dev` con `prod` en el mismo namespace choca (`field is immutable`). La solución limpia es separar `namespace` por ambiente (`demo-dev` vs `demo-prod`).
5. Helm **no falla**, simplemente crea un *release* vacío con **0 recursos** creados en Kubernetes porque todo objeto real nace de los archivos dentro de `templates/`.
6. Que el puerto dentro de `spec.ports` del `Service` tenga el nombre exacto **`name: http`** (además de que las `labels` del Service coincidan con el `selector` del `ServiceMonitor`). Sin `name: http`, Prometheus descarta todos los endpoints.

</details>
