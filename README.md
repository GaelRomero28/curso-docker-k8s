# Curso Completo Docker & Kubernetes (De Cero a Instructor)

> **Página Interactiva en Vivo:** **[https://gaelromero28.github.io/curso-docker-k8s/](https://gaelromero28.github.io/curso-docker-k8s/)** *(se actualiza automáticamente en cada `push` a `main`)*.  
> **Empieza aquí:** Este repositorio reúne todo el curso (**Bloque 1: Docker `S1–S3`** + **Bloque 2: Kubernetes `S4–S12` completo**) unificado, sin saltos y con kit ejecutable en `practicas/`, ideal para **estudiar desde cero** y **proyectar en clase**.

---

## 0. Cómo usar este repo en vivo (WSL2 / Linux)

```bash
cd ~ && git clone https://github.com/GaelRomero28/curso-docker-k8s.git
cd curso-docker-k8s

# 1. Verificar tu entorno (WSL2, systemd, Docker, kubectl, minikube)
bash practicas/00-entorno/verificar-entorno.sh

# 2. Prácticas de Docker (Bloque 1)
cd practicas/01-docker
docker build -f Dockerfile.seguro -t demo-segura:v1 .
docker compose -f compose.endurecido.yaml up -d --build

# 3. Prácticas de Kubernetes (Bloque 2)
cd ../00-entorno && bash crear-cluster.sh mi-cluster
cd ../02-kubernetes
kubectl apply -f 00-namespaces-cuotas.yaml
kubectl apply -f 01-deployment-service.yaml
```

---

## 1. Lo Visual Primero (Para Estudiar y Proyectar en Clase)

1. **[`CURSO-VISUAL-INTERACTIVO.html`](./CURSO-VISUAL-INTERACTIVO.html)** (publicado en **[GitHub Pages](https://gaelromero28.github.io/curso-docker-k8s/)** y 100% funcional offline):
   - **🐳 Bloque 1 (Docker):** Simulador animado de `docker run` y ciclo de vida, Inspector de `Dockerfile` multi-stage + simulador de caché de capas, topología interactiva de redes/volúmenes/`Compose`, y Quiz Docker.
   - **☸️ Bloque 2 (Kubernetes):** Mapa de las **22 herramientas por 3 Carriles (`S1–S12`)**, película animada paso a paso de `kubectl apply`, traductor Docker → K8s e Inspector YAML, Workloads + gobernanza S5 (`requests/limits/Quota/LimitRange`) + errores reales en 3 capas, laboratorio S6 (`ConfigMap`, `Secret`, `kubeseal`, rotación), simulador S7 (**Rollbacks, Blue-Green, Canary 90/10, Ingress + MetalLB y PVC/Longhorn**), módulo S8 (**Probes, HPA/VPA/KEDA, 3 Señales, SLO + Promtail `logs-loki:3100`**), seguridad S9 (**RBAC `can-i`, `audit.log`, Kyverno y `cosign`**), **CI/CD Seguro S10 (Trivy Gate, Secretos `dependencies: []`, SBOM CycloneDX y Cosign)**, **Helm/Kustomize/GitOps S11 (trampa del `selector` inmutable y `git revert`)**, **Proyecto Integrador y Defensa S12 (Rúbrica 40%/60% y 4 pruebas en vivo)**, calculadora Cloud/On-Premise HA 3×3 y Quiz K8s de **20 preguntas**.
   - **🖼️ Láminas y Guías:** Galería con zoom a pantalla completa (modo proyector) de las **19 infografías** y lector integrado de guías y código.

2. **19 Infografías en `./assets/`** (integradas en los documentos y en el proyector de la web):
   - Bases y Docker:
     - [`18-m0-wsl2-redes-puertos-yaml.jpg`](./assets/18-m0-wsl2-redes-puertos-yaml.jpg)
     - [`05-docker-engine-y-ciclo-vida.jpg`](./assets/05-docker-engine-y-ciclo-vida.jpg)
     - [`06-dockerfile-multistage-y-seguridad.jpg`](./assets/06-dockerfile-multistage-y-seguridad.jpg)
     - [`07-redes-volumenes-y-compose.jpg`](./assets/07-redes-volumenes-y-compose.jpg)
   - Kubernetes y Ecosistema:
     - [`01-mapa-herramientas-curso.jpg`](./assets/01-mapa-herramientas-curso.jpg)
     - [`02-pelicula-kubectl-apply.jpg`](./assets/02-pelicula-kubectl-apply.jpg)
     - [`03-puente-docker-a-kubernetes.jpg`](./assets/03-puente-docker-a-kubernetes.jpg)
     - [`19-anatomia-yaml-k8s-labels-pss.jpg`](./assets/19-anatomia-yaml-k8s-labels-pss.jpg)
     - [`04-workloads-y-diagnostico-k8s.jpg`](./assets/04-workloads-y-diagnostico-k8s.jpg)
     - [`08-pruebas-vs-onpremise-vs-cloud.jpg`](./assets/08-pruebas-vs-onpremise-vs-cloud.jpg)
     - [`09-sesion-6-config-secrets-kubeseal.jpg`](./assets/09-sesion-6-config-secrets-kubeseal.jpg)
     - [`10-sesion-7-rollbacks-ingress-storage.jpg`](./assets/10-sesion-7-rollbacks-ingress-storage.jpg)
     - [`11-sesion-8-probes-autoescalado-observabilidad.jpg`](./assets/11-sesion-8-probes-autoescalado-observabilidad.jpg)
     - [`12-gobernanza-s5-requests-limits-quota-pss.jpg`](./assets/12-gobernanza-s5-requests-limits-quota-pss.jpg)
     - [`13-onpremise-ha-3x3-y-red-multihost.jpg`](./assets/13-onpremise-ha-3x3-y-red-multihost.jpg)
     - [`14-sesion-9-seguridad-rbac-kyverno-cosign.jpg`](./assets/14-sesion-9-seguridad-rbac-kyverno-cosign.jpg)
     - [`15-sesion-10-cicd-trivy-sbom-cosign.jpg`](./assets/15-sesion-10-cicd-trivy-sbom-cosign.jpg)
     - [`16-sesion-11-helm-kustomize-gitops.jpg`](./assets/16-sesion-11-helm-kustomize-gitops.jpg)
     - [`17-sesion-12-arquitectura-integradora-defensa.jpg`](./assets/17-sesion-12-arquitectura-integradora-defensa.jpg)

---

## 2. Ruta de Lectura Completa (De Principio a Fin)

### Mapa rápido para no perderte: ¿Qué archivo abro según lo que necesite?

| Tipo de archivo | Para quién es | Qué incluye (y qué NO) | Sesiones cubiertas |
| --- | --- | --- | --- |
| **`*-PULIDO-ALUMNO.md`** (`S1-S3`, `S4-S5`, `S6-S8`, `S9-S12`) + `M0*` + `GLOSARIO` + `CHEATSHEET` | **Para entregar directo al alumno** | Instalación desde cero, versiones limpias y directas: analogía, infografías, comandos ejecutables en este repo, acordeón de 1 página, retos y preguntas ocultas (`<details>`). | `M0` y `S1–S12` completos |
| **`DOCKER-01`, `02`, `04`** y **`K8S-01`..`K8S-12`** | **Tu material de estudio a fondo** | Explican el *"por qué"* completo, errores reales (#1–#17), On-Premise HA `3×3`, Cloud (`EKS/AKS/GKE`), kits YAML/Helm/Kustomize/CI `00`–`16`, y guías profundas desde S4 hasta S12. | `S1–S12` al 100% |
| **`DOCKER-03` y `K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`** | **Tu guion para dar la clase** | Qué decir en 15 segundos, qué dibujar, demos en vivo con rutas exactas (`00`–`16`), preguntas difíciles en las 25 lecciones, retos y acordeón de **27 emergencias**. | Lecciones 0 a 25 (`S1–S12`) |
| **`archivo-historico/`** (`00-DIAGNOSTICO...`, `PLAYBOOK-INSTRUCTOR-PULIDO-MEJORAS.md`) | **Respaldo histórico inicial** | Auditoría original del día 1 movida fuera de la raíz para mantener limpio el curso para alumnos. | Inicial (`S1–S5`) |

### Tabla Maestra Única (`M0` y `S1–S12`: qué abrir en cada sesión sin confundir numeraciones)

| Sesión | Lecciones Playbook | Cuadernillo Alumno | Guía de Estudio | Plantillas `practicas/` | Infografía (`assets/`) | Pestaña Web |
| --- | --- | --- | --- | --- | --- | --- |
| **`M0`** | `L0` | `M0-INSTALACION`, `M0-PRERREQUISITOS`, `CHEATSHEET` | — | `00-entorno/verificar-entorno.sh` | `18` | `Láminas y Guías` |
| **`S1–S3`** | `L1–L8` (`DOCKER-03`) | `S1-S3-DOCKER-PULIDO-ALUMNO.md` | `DOCKER-01`, `02`, `04` | `01-docker/*` (`app.py`, `test_app.py`) | `05`, `06`, `07` | `Bloque 1 (1–4)` |
| **`S4–S5`** | `L9–L16` (`K8S-03`) | `S4-S5-KUBERNETES-PULIDO-ALUMNO.md` | `K8S-01`, `02`, `04` | `00-entorno/crear-cluster.sh`, `00`–`03`, `06` | `01`, `02`, `03`, `19`, `04`, `12` | `K8s: 1–4` |
| **`S6`** | `L17` (`K8S-03`) | `S6-S8-KUBERNETES-PULIDO-ALUMNO.md` | `K8S-06` | `04-configmap-secret.yaml`, `09-s6-env-y-volumen.yaml` | `09` | `K8s: 5` |
| **`S7`** | `L18–L20` (`K8S-03`) | `S6-S8-KUBERNETES-PULIDO-ALUMNO.md` | `K8S-07` | `05`, `07`, `08`, `10-blue-green`, `11-canary` | `10` | `K8s: 6` |
| **`S8`** | `L21` (`K8S-03`) | `S6-S8-KUBERNETES-PULIDO-ALUMNO.md` | `K8S-08` | `12-probes-hpa.yaml` + `app.py` (`/metrics`) | `11` | `K8s: 7` |
| **`S9`** | `L22` (`K8S-03`) | `S9-S12-KUBERNETES-PULIDO-ALUMNO.md` | `K8S-09` | `13-rbac-kyverno-ejemplo.yaml` | `14` | `K8s: 8` |
| **`S10`** | `L23` (`K8S-03`) | `S9-S12-KUBERNETES-PULIDO-ALUMNO.md` | `K8S-10` | `16-pipeline-ci-cd-ejemplo.yml`, `test_app.py` | `15` | `K8s: 9` |
| **`S11`** | `L24` (`K8S-03`) | `S9-S12-KUBERNETES-PULIDO-ALUMNO.md` | `K8S-11` | `14-kustomize-base-overlays/`, `15-helm-demo-chart/` | `16` | `K8s: 10` |
| **`S12`** | `L25` (`K8S-03`) | `S9-S12-KUBERNETES-PULIDO-ALUMNO.md` | `K8S-12`, `K8S-05` | Todos los kits `00`–`16` homologados | `17`, `08`, `13` | `K8s: 11–13` |

> **Atajo rápido — ¿Dónde están Blue-Green y Canary?**  
> - **Web interactiva:** Botón **`☸️ Bloque 2: Kubernetes (S4–S12)`** → pestaña **`6. Blue-Green y Canary (S7)`** *(haz `Ctrl + F5` si no refresca)* + lámina **`K8s 07`** en Galería.  
> - **Guías y YAML:** [`K8S-07-GUIA-PREVIA-SESION-7.md`](./K8S-07-GUIA-PREVIA-SESION-7.md) (estudio), [`K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`](./K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md) (Lección 19 para impartir), [`S6-S8-KUBERNETES-PULIDO-ALUMNO.md`](./S6-S8-KUBERNETES-PULIDO-ALUMNO.md) (alumnos), [`10-blue-green.yaml`](./practicas/02-kubernetes/10-blue-green.yaml) y [`11-canary.yaml`](./practicas/02-kubernetes/11-canary.yaml).

### Bloque 0 — Bases para Principiantes Absolutos
- [`M0-INSTALACION-ENTORNO-DESDE-CERO.md`](./M0-INSTALACION-ENTORNO-DESDE-CERO.md) — Instalación paso a paso en Windows + WSL2 (`Oracle Linux 9` / `Ubuntu`) + Docker Engine, alternativa Docker Desktop, Linux y macOS.
- [`M0-PRERREQUISITOS-LINUX-TERMINAL-Y-REDES.md`](./M0-PRERREQUISITOS-LINUX-TERMINAL-Y-REDES.md) — WSL2, comandos esenciales de terminal, `127.0.0.1` vs `0.0.0.0`, puertos, YAML y Git esencial (con lámina `18`).
- [`GLOSARIO-DOCKER-K8S-DESDE-CERO.md`](./GLOSARIO-DOCKER-K8S-DESDE-CERO.md) — Diccionario en español simple de todos los términos del curso.
- [`CHEATSHEET-COMANDOS-ALUMNO.md`](./CHEATSHEET-COMANDOS-ALUMNO.md) — Acordeón rápido imprimible de 1 página (`M0–S12`).

### Bloque 1 — Docker (`S1–S3` / Lecciones 0–8)
1. **[`DOCKER-01-CONTEXTO-Y-ARQUITECTURA.md`](./DOCKER-01-CONTEXTO-Y-ARQUITECTURA.md)** — VM vs Contenedor, `namespaces` + `cgroups`, qué pasa al correr `docker run` (`CLI → dockerd → containerd+shim → runC`) y los tropiezos reales de WSL2/Oracle Linux 9.
2. **[`DOCKER-02-DE-CERO-A-DOMINAR-S1-S3.md`](./DOCKER-02-DE-CERO-A-DOMINAR-S1-S3.md)** — Capas `overlay2`, ciclo de vida, cómo diseñar un `Dockerfile` (regla de caché, `CMD` *exec* vs *shell*, `EXPOSE` vs `-p`), Multi-stage + `USER 10001` + `trivy`, redes aisladas (`proxy → api → db`), volúmenes, Compose endurecido y puente `kompose`.
3. **[`DOCKER-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`](./DOCKER-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md)** — Guion de clase completo para las Lecciones 0 a 8 (qué decir en voz alta, qué dibujar, demos con salida esperada y retos sin plantilla).
4. **[`DOCKER-04-PLANTILLAS-DOCKERFILE-Y-COMPOSE.md`](./DOCKER-04-PLANTILLAS-DOCKERFILE-Y-COMPOSE.md)** — Código fuente listo y comentado (`app.py`, `requirements.txt`, `.dockerignore`, `Dockerfile.basico`, `Dockerfile.antipatron`, `Dockerfile.seguro`, `compose.basico.yaml`, `compose.endurecido.yaml`).

### Bloque 2 — Kubernetes (`S4–S12`)
1. **[`K8S-01-CONTEXTO-Y-HERRAMIENTAS.md`](./K8S-01-CONTEXTO-Y-HERRAMIENTAS.md)** — Separa las 17+ herramientas en 3 cubetas (`minikube`/`kubectl`, addons `S6–S8`, y `S9–S12` incluyendo `trivy`, `syft`, `cosign`, `helm`, `kustomize`, `floci`) y desarma `scripts/sandbox_floci.sh` línea por línea.
2. **[`K8S-02-DE-CERO-A-DOMINAR-S4-S5.md`](./K8S-02-DE-CERO-A-DOMINAR-S4-S5.md)** — Reconstrucción en orden lógico de todo `S4` y `S5`: puente Compose→K8s, película en 8 pasos de `kubectl apply`, misterios de `Static Pods` y `kube-scheduler`, `jsonpath` sin miedo, diagnóstico en 3 capas, `ResourceQuota`/`LimitRange`, la trampa de `nginx` vs `PSS restricted`, `PDB`, Workloads y prueba de fuego.
3. **[`K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`](./K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md)** — Guion de clase unificado para Lecciones 9 a 25 (`S4–S12`) y acordeón de **27 emergencias reales en vivo**.
4. **[`K8S-04-PLANTILLAS-YAML-COMENTADAS.md`](./K8S-04-PLANTILLAS-YAML-COMENTADAS.md)** — Manifiestos y kits **`00` a `16`** comentados línea por línea (incluye Kustomize `14`, Helm Chart completo `15` y Pipeline CI/CD `16`).
5. **[`K8S-05-PRUEBAS-VS-ONPREMISE-VS-CLOUD.md`](./K8S-05-PRUEBAS-VS-ONPREMISE-VS-CLOUD.md)** — Por qué `minikube` no va a producción, cómo cobra la nube (`AWS EKS`, `Azure AKS`, `GKE`) por Control Plane vs Workers, On-Premise (`kubeadm`), y cómo los `Namespaces` ahorran dinero.
6. **[`K8S-06-GUIA-PREVIA-SESION-6.md`](./K8S-06-GUIA-PREVIA-SESION-6.md)** — **Sesión 6 real:** `ConfigMap`, `Secret` (`base64` ≠ cifrado), `env` vs archivo (`0444` en `tmpfs`), `kubeseal`, rotación con `rollout restart`, y los tropiezos reales resueltos en clase.
7. **[`K8S-07-GUIA-PREVIA-SESION-7.md`](./K8S-07-GUIA-PREVIA-SESION-7.md)** — **Sesión 7 al 100%:** `Rollbacks` (`v2` rota → `rollout undo`), **Blue-Green** (`10-blue-green.yaml`) y **Canary** (`11-canary.yaml`) explicados a detalle, `ClusterIP` → `MetalLB` → `Ingress + TLS`, almacenamiento `StorageClass → PV → PVC / Longhorn` y `NetworkPolicies`.
8. **[`K8S-08-GUIA-PREVIA-SESION-8.md`](./K8S-08-GUIA-PREVIA-SESION-8.md)** — **Sesión 8 aterrizada al 100%:** Orden lógico real (`Probes → Service name: http → Observabilidad → HPA → VPA Off → KEDA`), Probes rotos vs sanos (`12-probes-hpa.yaml`), Autoescalado (`HPA`/`VPA`/`KEDA`), Observabilidad en 3 Señales (`Prometheus`, `Loki` + Promtail `logs-loki:3100`, `Tempo`), todos los tropiezos reales resueltos (WSL2 `inotify`, `vpa-up.sh`, `DROPPED`, `curl -sgG`, webhook KEDA), **`SLO` (`43.2 min/mes`)** y puente a **S9**.
9. **[`K8S-09-GUIA-PREVIA-SESION-9.md`](./K8S-09-GUIA-PREVIA-SESION-9.md)** — **Sesión 9:** RBAC de mínimo privilegio (`can-i`), `audit.log` forense en el Control Plane, políticas de admission con **Kyverno** (`helm repo add`, exclusión de namespaces de sistema en `Enforce`, test `kubectl run --overrides`), firma de imágenes con **cosign** (`verifyImages`, puente a S10) y plantilla [`13-rbac-kyverno-ejemplo.yaml`](./practicas/02-kubernetes/13-rbac-kyverno-ejemplo.yaml).
10. **[`K8S-10-CICD-SEGURO-SBOM-FIRMA.md`](./K8S-10-CICD-SEGURO-SBOM-FIRMA.md)** — **Sesión 10 (CI/CD Seguro):** Cadena de custodia en 8 etapas, gate duro `Trivy` (`--exit-code 1`), gate de secretos con `dependencies: []` (y cuidado con `secret.yaml`/`.pem` locales), **SBOM CycloneDX (`sbom.cdx.json`)** con `Syft`, firma **`cosign`**, comandos pre-push locales y plantilla [`16-pipeline-ci-cd-ejemplo.yml`](./practicas/02-kubernetes/16-pipeline-ci-cd-ejemplo.yml).
11. **[`K8S-11-HELM-KUSTOMIZE-GITOPS.md`](./K8S-11-HELM-KUSTOMIZE-GITOPS.md)** — **Sesión 11 (Helm, Kustomize y GitOps):** Cuándo usar cada uno, regla de oro GitOps (*"lo que no está en Git no existe"* / `git revert HEAD`), la **trampa del `selector` inmutable** en Kustomize, trampa de Charts sin `templates/`, y kits completos en [`14-kustomize-base-overlays/`](./practicas/02-kubernetes/14-kustomize-base-overlays/) y [`15-helm-demo-chart/`](./practicas/02-kubernetes/15-helm-demo-chart/).
12. **[`K8S-12-PROYECTO-INTEGRADOR-Y-DEFENSA.md`](./K8S-12-PROYECTO-INTEGRADOR-Y-DEFENSA.md)** — **Sesión 12 (Proyecto Integrador End-to-End):** Rúbrica oficial (`40% examen + 60% proyecto`, 9 criterios), Plan de Homologación (`PSS restricted` + `name: http`), guion cronometrado de **defensa (10–15 min)**, las **4 pruebas obligatorias de caída y recuperación en vivo**, y plan de adopción a 30 días.

---

## 3. Kit Directo para Alumnos, Método de Estudio y Respaldo

- **[`METODO-APRENDIZAJE-Y-DISENO-ALUMNOS.md`](./METODO-APRENDIZAJE-Y-DISENO-ALUMNOS.md)** — Rutina de estudio en 4 pasos (7 días × 30 min para `S1–S12`) y guía de diseño por **"3 Carriles"** para armar tu futura capacitación sin abrumar.
- **[`CHEATSHEET-COMANDOS-ALUMNO.md`](./CHEATSHEET-COMANDOS-ALUMNO.md)** — Acordeón rápido imprimible de 1 página para tener junto a la terminal.
- **[`S1-S3-DOCKER-PULIDO-ALUMNO.md`](./S1-S3-DOCKER-PULIDO-ALUMNO.md)** — Cuadernillo limpio del Bloque 1 para entregar a alumnos (`S1–S3`, con infografías `05`–`07`).
- **[`S4-S5-KUBERNETES-PULIDO-ALUMNO.md`](./S4-S5-KUBERNETES-PULIDO-ALUMNO.md)** — Cuadernillo limpio de K8s Base para entregar a alumnos (`S4–S5`, con infografías `01`–`04`, `12` y `19`).
- **[`S6-S8-KUBERNETES-PULIDO-ALUMNO.md`](./S6-S8-KUBERNETES-PULIDO-ALUMNO.md)** — Cuadernillo limpio de K8s Avanzado para alumnos (`S6–S8`: Secrets/kubeseal, Blue-Green/Canary/Ingress/PVC, Probes/HPA/VPA/KEDA/3 Señales/SLO + 3 retos + 6 preguntas).
- **[`S9-S12-KUBERNETES-PULIDO-ALUMNO.md`](./S9-S12-KUBERNETES-PULIDO-ALUMNO.md)** — Cuadernillo limpio de K8s Final para entregar a alumnos (`S9–S12`: RBAC/Kyverno, CI/CD Trivy/SBOM/Cosign, Helm/Kustomize/GitOps, Defensa End-to-End + 4 retos + 6 preguntas).
- [`archivo-historico/00-DIAGNOSTICO-Y-PLAN-DE-MEJORA.md`](./archivo-historico/00-DIAGNOSTICO-Y-PLAN-DE-MEJORA.md) — Auditoría pedagógica original del curso (archivo histórico).
- [`archivo-historico/PLAYBOOK-INSTRUCTOR-PULIDO-MEJORAS.md`](./archivo-historico/PLAYBOOK-INSTRUCTOR-PULIDO-MEJORAS.md) — Notas iniciales de mejora al Playbook (archivo histórico).
