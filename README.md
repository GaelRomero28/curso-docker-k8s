# Curso Completo Docker & Kubernetes (De Cero a Instructor)

> **Página Interactiva en Vivo:** **[https://gaelromero28.github.io/curso-docker-k8s/](https://gaelromero28.github.io/curso-docker-k8s/)** *(se actualiza automáticamente en cada `push` a `main`)*.  
> **Empieza aquí:** Este repositorio reúne todo el curso (**Bloque 1: Docker `S1–S3`** + **Bloque 2: Kubernetes `S4–S9` completo**) unificado, sin saltos y con kit ejecutable en `practicas/`, ideal para **estudiar desde cero** y **proyectar en clase**.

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
   - **☸️ Bloque 2 (Kubernetes):** Mapa de las **17 herramientas por 3 Carriles (`S1–S8`)**, película animada paso a paso de `kubectl apply`, traductor Docker → K8s e Inspector YAML, Workloads + gobernanza S5 (`requests/limits/Quota/LimitRange`) + errores reales en 3 capas, laboratorio S6 (`ConfigMap`, `Secret`, `kubeseal`, rotación), simulador S7 (**Rollbacks, Blue-Green, Canary 90/10, Ingress + MetalLB y PVC/Longhorn**), módulo S8 (**Probes, HPA/VPA/KEDA, 3 Señales, SLO + orden lógico y solución a tropiezos reales en vivo**), adelanto S9 (**Simulador RBAC `can-i`, `audit.log`, políticas Kyverno y firma `cosign`**), calculadora Cloud/On-Premise HA 3×3 y Quiz K8s de **16 preguntas**.
   - **🖼️ Láminas y Guías:** Galería con zoom a pantalla completa (modo proyector) de las 14 infografías y lector integrado de guías y código.

2. **14 Infografías en `./assets/`** (integradas en los documentos y en el proyector de la web):
   - Docker:
     - [`05-docker-engine-y-ciclo-vida.jpg`](./assets/05-docker-engine-y-ciclo-vida.jpg)
     - [`06-dockerfile-multistage-y-seguridad.jpg`](./assets/06-dockerfile-multistage-y-seguridad.jpg)
     - [`07-redes-volumenes-y-compose.jpg`](./assets/07-redes-volumenes-y-compose.jpg)
   - Kubernetes y Ecosistema:
     - [`01-mapa-herramientas-curso.jpg`](./assets/01-mapa-herramientas-curso.jpg)
     - [`02-pelicula-kubectl-apply.jpg`](./assets/02-pelicula-kubectl-apply.jpg)
     - [`03-puente-docker-a-kubernetes.jpg`](./assets/03-puente-docker-a-kubernetes.jpg)
     - [`04-workloads-y-diagnostico-k8s.jpg`](./assets/04-workloads-y-diagnostico-k8s.jpg)
     - [`08-pruebas-vs-onpremise-vs-cloud.jpg`](./assets/08-pruebas-vs-onpremise-vs-cloud.jpg)
     - [`09-sesion-6-config-secrets-kubeseal.jpg`](./assets/09-sesion-6-config-secrets-kubeseal.jpg)
     - [`10-sesion-7-rollbacks-ingress-storage.jpg`](./assets/10-sesion-7-rollbacks-ingress-storage.jpg)
     - [`11-sesion-8-probes-autoescalado-observabilidad.jpg`](./assets/11-sesion-8-probes-autoescalado-observabilidad.jpg)
     - [`12-gobernanza-s5-requests-limits-quota-pss.jpg`](./assets/12-gobernanza-s5-requests-limits-quota-pss.jpg)
     - [`13-onpremise-ha-3x3-y-red-multihost.jpg`](./assets/13-onpremise-ha-3x3-y-red-multihost.jpg)
     - [`14-sesion-9-seguridad-rbac-kyverno-cosign.jpg`](./assets/14-sesion-9-seguridad-rbac-kyverno-cosign.jpg)

---

## 2. Ruta de Lectura Completa (De Principio a Fin)

### Mapa rápido para no perderte: ¿Qué archivo abro según lo que necesite?

| Tipo de archivo | Para quién es | Qué incluye (y qué NO) | Sesiones cubiertas |
| --- | --- | --- | --- |
| **`*-PULIDO-ALUMNO.md`** (`S1-S3`, `S4-S5`, `S6-S8`) + `M0` + `GLOSARIO` | **Para entregar directo al alumno** | Versiones limpias y directas: analogía, comandos esenciales, retos sin copiar/pegar y preguntas con respuesta oculta (`<details>`). **No** trae notas internas ni guion de pizarrón. | `S1–S8` completos + términos S9 *(Nota: **Blue-Green y Canary** están en **`S6-S8`**, no en `S4-S5`)* |
| **`DOCKER-01`, `02`, `04`** y **`K8S-01`, `02`, `04`, `05`, `06`, `07`, `08`, `09`** | **Tu material de estudio a fondo** | Explican el *"por qué"* completo, errores reales de Bitácora, On-Premise HA `3×3` + red multi-host, Cloud (`EKS/AKS/GKE`), YAML comentados `00`–`13`, **Blue-Green/Canary** (`K8S-07`), **Probes/HPA/VPA/KEDA/SLO** (`K8S-08`) y **RBAC/Auditoría/Kyverno/cosign** (`K8S-09`). | `S1–S8` + previa `S9` |
| **`DOCKER-03` y `K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`** | **Tu guion para dar la clase** | Qué decir en 15 segundos, qué dibujar, demos en vivo con salida esperada (incluye Blue-Green `10`, Canary `11`, Probes/HPA `12`, RBAC `13`), preguntas difíciles y acordeón de emergencias. | Lecciones 0 a 22 (`S1–S9`) |
| **`00-DIAGNOSTICO...`** y **`PLAYBOOK-INSTRUCTOR-PULIDO-MEJORAS.md`** | **Respaldo histórico inicial** | Auditoría original del día 1 antes de desdoblar el curso en las guías actuales; consúltalos solo como archivo histórico. | Inicial (`S1–S5`) |

> **Atajo rápido — ¿Dónde están Blue-Green y Canary?**  
> - **Web interactiva:** Botón **`☸️ Bloque 2: Kubernetes (S4–S8)`** → pestaña **`6. Rollbacks, Blue-Green, Canary y S7`** *(haz `Ctrl + F5` si no refresca)* + lámina **`K8s 07`** en Galería.  
> - **Guías y YAML:** [`K8S-07-GUIA-PREVIA-SESION-7.md`](./K8S-07-GUIA-PREVIA-SESION-7.md) (estudio), [`K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`](./K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md) (Lección 19 para impartir), [`S6-S8-KUBERNETES-PULIDO-ALUMNO.md`](./S6-S8-KUBERNETES-PULIDO-ALUMNO.md) (alumnos), [`10-blue-green.yaml`](./practicas/02-kubernetes/10-blue-green.yaml) y [`11-canary.yaml`](./practicas/02-kubernetes/11-canary.yaml).

### Bloque 0 — Bases para Principiantes Absolutos
- [`M0-PRERREQUISITOS-LINUX-TERMINAL-Y-REDES.md`](./M0-PRERREQUISITOS-LINUX-TERMINAL-Y-REDES.md) — WSL2, comandos esenciales de terminal, `127.0.0.1` vs `0.0.0.0`, puertos, YAML y Git.
- [`GLOSARIO-DOCKER-K8S-DESDE-CERO.md`](./GLOSARIO-DOCKER-K8S-DESDE-CERO.md) — Diccionario en español simple de todos los términos del curso.

### Bloque 1 — Docker (`S1–S3` / Lecciones 0–8)
1. **[`DOCKER-01-CONTEXTO-Y-ARQUITECTURA.md`](./DOCKER-01-CONTEXTO-Y-ARQUITECTURA.md)** — VM vs Contenedor, `namespaces` + `cgroups`, qué pasa al correr `docker run` (`CLI → dockerd → containerd+shim → runC`) y los tropiezos reales de WSL2/Oracle Linux 9.
2. **[`DOCKER-02-DE-CERO-A-DOMINAR-S1-S3.md`](./DOCKER-02-DE-CERO-A-DOMINAR-S1-S3.md)** — Capas `overlay2`, ciclo de vida, cómo diseñar un `Dockerfile` (regla de caché, `CMD` *exec* vs *shell*, `EXPOSE` vs `-p`), Multi-stage + `USER 10001` + `trivy`, redes aisladas (`proxy → api → db`), volúmenes, Compose endurecido y puente `kompose`.
3. **[`DOCKER-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`](./DOCKER-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md)** — Guion de clase completo para las Lecciones 0 a 8 (qué decir en voz alta, qué dibujar, demos con salida esperada y retos sin plantilla).
4. **[`DOCKER-04-PLANTILLAS-DOCKERFILE-Y-COMPOSE.md`](./DOCKER-04-PLANTILLAS-DOCKERFILE-Y-COMPOSE.md)** — Código fuente listo y comentado (`app.py`, `requirements.txt`, `.dockerignore`, `Dockerfile.basico`, `Dockerfile.antipatron`, `Dockerfile.seguro`, `compose.basico.yaml`, `compose.endurecido.yaml`).

### Bloque 2 — Kubernetes (`S4–S9`)
1. **[`K8S-01-CONTEXTO-Y-HERRAMIENTAS.md`](./K8S-01-CONTEXTO-Y-HERRAMIENTAS.md)** — Separa las 14+ herramientas en 3 cubetas (qué importa hoy vs qué es para después, incluyendo `floci`, `metallb`, `ingress`, `helm`, `kubeseal`) y desarma `scripts/sandbox_floci.sh` línea por línea.
2. **[`K8S-02-DE-CERO-A-DOMINAR-S4-S5.md`](./K8S-02-DE-CERO-A-DOMINAR-S4-S5.md)** — Reconstrucción en orden lógico de todo `S4` y `S5`: puente Compose→K8s, película en 8 pasos de `kubectl apply`, misterios de `Static Pods` y `kube-scheduler`, `jsonpath` sin miedo, diagnóstico en 3 capas, `ResourceQuota`/`LimitRange`, la trampa de `nginx` vs `PSS restricted`, `PDB`, Workloads y prueba de fuego.
3. **[`K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md`](./K8S-03-PLAYBOOK-COMPLETO-PARA-IMPARTIR.md)** — Guion de clase unificado para Lecciones 9 a 22 (`S4–S9`) y acordeón de **23 emergencias reales en vivo**.
4. **[`K8S-04-PLANTILLAS-YAML-COMENTADAS.md`](./K8S-04-PLANTILLAS-YAML-COMENTADAS.md)** — Manifiestos YAML `00` a `13` comentados línea por línea y compatibles con `PSS restricted` y `ResourceQuota`.
5. **[`K8S-05-PRUEBAS-VS-ONPREMISE-VS-CLOUD.md`](./K8S-05-PRUEBAS-VS-ONPREMISE-VS-CLOUD.md)** — Por qué `minikube` no va a producción, cómo cobra la nube (`AWS EKS`, `Azure AKS`, `GKE`) por Control Plane vs Workers, On-Premise (`kubeadm`), y cómo los `Namespaces` ahorran dinero.
6. **[`K8S-06-GUIA-PREVIA-SESION-6.md`](./K8S-06-GUIA-PREVIA-SESION-6.md)** — **Sesión 6 real:** `ConfigMap`, `Secret` (`base64` ≠ cifrado), `env` vs archivo (`0444` en `tmpfs`), `kubeseal`, rotación con `rollout restart`, y los tropiezos reales resueltos en clase.
7. **[`K8S-07-GUIA-PREVIA-SESION-7.md`](./K8S-07-GUIA-PREVIA-SESION-7.md)** — **Sesión 7 al 100%:** `Rollbacks` (`v2` rota → `rollout undo`), **Blue-Green** (`10-blue-green.yaml`) y **Canary** (`11-canary.yaml`) explicados a detalle, `ClusterIP` → `MetalLB` → `Ingress + TLS`, almacenamiento `StorageClass → PV → PVC / Longhorn` y `NetworkPolicies`.
8. **[`K8S-08-GUIA-PREVIA-SESION-8.md`](./K8S-08-GUIA-PREVIA-SESION-8.md)** — **Sesión 8 aterrizada al 100%:** Orden lógico real (`Probes → Service name: http → Observabilidad → HPA → VPA Off → KEDA`), Probes rotos vs sanos (`12-probes-hpa.yaml`), Autoescalado (`HPA`/`VPA`/`KEDA`), Observabilidad en 3 Señales (`Prometheus`, `Loki` + Promtail PII, `Tempo`), los 7 tropiezos reales resueltos (WSL2 `inotify`, `vpa-up.sh`, `DROPPED`, `curl -sgG`, webhook KEDA), **`SLO` (`43.2 min/mes`)** y puente directo a **S9**.
9. **[`K8S-09-GUIA-PREVIA-SESION-9.md`](./K8S-09-GUIA-PREVIA-SESION-9.md)** — **Adelanto y guía previa Sesión 9:** RBAC de mínimo privilegio (`ServiceAccount`, `Role`, `RoleBinding`, `kubectl auth can-i`), `audit.log` forense en el Control Plane, políticas de admission con **Kyverno** (`Audit` vs `Enforce`, `:latest`, `runAsNonRoot`, `resources`), firma de imágenes con **cosign** (`verifyImages`, puente a S10), trampas clásicas de clase y plantilla lista para la tarea asíncrona (5 reglas de negocio → Kyverno) con [`13-rbac-kyverno-ejemplo.yaml`](./practicas/02-kubernetes/13-rbac-kyverno-ejemplo.yaml).

---

## 3. Kit Directo para Alumnos, Método de Estudio y Respaldo

- **[`METODO-APRENDIZAJE-Y-DISENO-ALUMNOS.md`](./METODO-APRENDIZAJE-Y-DISENO-ALUMNOS.md)** — Rutina de estudio en 4 pasos (5 días × 30 min) y guía de diseño por **"3 Carriles"** para armar tu futura capacitación sin abrumar.
- **[`S1-S3-DOCKER-PULIDO-ALUMNO.md`](./S1-S3-DOCKER-PULIDO-ALUMNO.md)** — Cuadernillo limpio del Bloque 1 para entregar a alumnos (`S1–S3`).
- **[`S4-S5-KUBERNETES-PULIDO-ALUMNO.md`](./S4-S5-KUBERNETES-PULIDO-ALUMNO.md)** — Cuadernillo limpio de K8s Base para entregar a alumnos (`S4–S5`).
- **[`S6-S8-KUBERNETES-PULIDO-ALUMNO.md`](./S6-S8-KUBERNETES-PULIDO-ALUMNO.md)** — Cuadernillo limpio de K8s Avanzado para alumnos (`S6–S8`: Secrets/kubeseal, Blue-Green/Canary/Ingress/PVC, Probes/HPA/VPA/KEDA/3 Señales/SLO + 3 retos + 6 preguntas).
- [`00-DIAGNOSTICO-Y-PLAN-DE-MEJORA.md`](./00-DIAGNOSTICO-Y-PLAN-DE-MEJORA.md) — Auditoría pedagógica original del curso.
- [`PLAYBOOK-INSTRUCTOR-PULIDO-MEJORAS.md`](./PLAYBOOK-INSTRUCTOR-PULIDO-MEJORAS.md) — Notas iniciales de mejora al Playbook.
