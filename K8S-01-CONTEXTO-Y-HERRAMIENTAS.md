# K8s 01 — El Mapa Completo de Herramientas y Contexto (Sin Cajas Negras)

> **Para qué sirve esta guía:** Antes de intentar memorizar comandos de Kubernetes, necesitas quitar el ruido mental. En clase instalaron más de **14 herramientas** y las empezaron a usar sin explicar en qué capítulo entra cada una. Aquí tienes el mapa exacto de **qué es cada cosa, por qué existe y cuáles puedes ignorar hoy**.

![Mapa de Herramientas del Curso](./assets/01-mapa-herramientas-curso.jpg)

---

## 1. La regla de oro para dejar de sentirte perdido

Si vienes saliendo de Docker (`S1–S3`), todo el ecosistema de la sesión `S4` se siente abrumador porque de golpe aparecen palabras como `minikube`, `kubectl`, `floci`, `metallb`, `ingress`, `metrics-server`, `kompose`, `kubeseal` y `helm`.

**Separa mentalmente todo en 3 cubetas:**

1. **Lo ÚNICO que necesitas dominar hoy (`S4–S5`):** `minikube` y `kubectl`. Nada más.
2. **Addons que el script prendió "por adelantado" (`S6–S8`):** `metrics-server`, `ingress` y `metallb`. No los usas a fondo todavía; el script los dejó prendidos para no tener que activarlos después.
3. **Herramientas de Bloque 3 y Seguridad/GitOps (`S9–S12`):** `floci` (simulador AWS), `kyverno`, `kubeseal`, `trivy` (`iac_scan`), `syft` (SBOM), `cosign` (firma), `helm`, `kustomize`, `hey`, `glab`, `kubectx`, `stern`, `kube-bench`.

```mermaid
flowchart LR
    subgraph C0["Base (Ya la tienes)"]
        WSL["WSL2 + Oracle Linux 9.5"] --> DOC["Docker Engine + Compose"]
    end
    subgraph C1["ENFÓCATE AQUÍ HOY (S4–S5)"]
        MINI["minikube (Crea 3 nodos locales)"]
        KCTL["kubectl (Tu control remoto CLI)"]
    end
    subgraph C2["Prendidos pero para después (S6–S8)"]
        MET["metrics-server"]
        ING["ingress (NGINX)"]
        MLB["metallb"]
    end
    subgraph C3["Bloque 3 y Extras (S9–S12)"]
        SEC["helm + kubeseal + cosign"]
        EXT["floci + hey + glab + kompose"]
    end
    C0 --> C1 --> C2 --> C3
```

---

## 2. Catálogo Explicado: ¿Para qué existe cada herramienta?

### A. Las 2 herramientas que SÍ mandan en `S4` y `S5`

| Herramienta | Qué es en español simple | Qué analogía usar en clase | Sin ella qué pasaría |
| --- | --- | --- | --- |
| **`minikube`** | Un simulador de servidores para tu laptop. Con `--nodes 3 --driver=docker` levanta **3 contenedores Docker** fingiendo ser **3 servidores reales** (1 Control Plane + 2 Workers). | *"La maqueta de 3 edificios en tu escritorio"*: te deja probar qué pasa si muere un servidor sin pagar AWS/GCP. | Tendrías que comprar 3 máquinas virtuales o un clúster en la nube para practicar. |
| **`kubectl`** | La herramienta de línea de comandos para hablar con Kubernetes. Se conecta por HTTPS al puerto `6443` del `kube-apiserver`. | *"El control remoto universal"*: reemplaza a los comandos `docker` y `docker compose` cuando ya estás dentro de Kubernetes. | No podrías desplegar apps, ver logs ni inspeccionar qué falló en el clúster. |

> **Relación clave entre Docker, `minikube` y `kubectl`:**  
> `Docker` crea los 3 contenedores que fingen ser nodos. Adentro de esos contenedores corre **Kubernetes** (el clúster). Cuando corres `docker ps`, ves los **3 nodos desde afuera**. Cuando corres `kubectl get nodes`, ves los **3 nodos desde adentro**.

---

### B. Addons que encendió `sandbox_floci.sh` en S4 (sin explicarte para qué eran)

En la sesión `S4`, el script inicial activó 3 complementos (*addons*) dentro de `minikube`. No te preocupes si no los entendiste el día 1: **los vas a usar de verdad en las sesiones siguientes (`S6–S8`)**.

| Addon | Qué es | Para qué sirve en la vida real | Cuándo entra en acción |
| --- | --- | --- | --- |
| **`metrics-server`** | Un recolector ligero de consumo de CPU y RAM de cada Nodo y cada Pod. | Sin él, el comando `kubectl top nodes` o `kubectl top pods` falla, y Kubernetes tampoco puede autoescalar Pods (HPA). | Desde S5 (`kubectl top`) y luego en autoescalado. |
| **`ingress` (NGINX)** | Un servidor NGINX que vive dentro del clúster actuando como recepcionista web (capa HTTP/HTTPS). | Permite entrar a tus apps por URL bonita (ej. `http://api.local/unidades`) en lugar de abrir túneles temporales con `port-forward`. | Bloque 2 avanzado (`S6–S8`, Lección 18). |
| **`metallb`** | Un emulador de **LoadBalancer** para entornos locales / on-premise (sin nube pública). | En AWS o Azure, cuando creas un `Service` tipo `LoadBalancer`, la nube te da una IP pública automática. En tu servidor propio (on-premise) nadie te regala IPs; **MetalLB** hace ese trabajo. | Bloque 2 avanzado (`S6–S8`, Lección 18). |

---

### C. Herramientas de Docker / Puente (que ya viste en `S1–S3`)

| Herramienta | Qué es | Por qué se mencionó al pasar a K8s | Cuidado importante |
| --- | --- | --- | --- |
| **`trivy`** | Escáner de seguridad (busca CVEs conocidos, secretos y malas configuraciones). | En S1–S2 escanea imágenes antes de subirlas al registro; en K8s también puede auditar manifiestos YAML. | Nunca relajes el filtro `HIGH,CRITICAL`: se corrige la base de la imagen. |
| **`kompose`** | Traductor automático de `docker-compose.yml` → archivos YAML de Kubernetes. | Sirve como **"rueditas de entrenamiento"** para ver cómo un `service` de Compose se vuelve `Deployment` + `Service` + `PVC`. | **No se usa tal cual en producción:** convierte BDs en `Deployment` (deberían ser `StatefulSet`), deja contraseñas planas y omite medidas de seguridad (`PSS`, `PDB`). |

---

### D. La misteriosa **`floci`** y las herramientas del Bloque 3 (`S9–S12`)

Una de las cosas que más confunde en este curso es que **`floci` aparece desde el día 1**, pero casi nadie explica qué pinta ahí.

| Herramienta | Qué es exactamente | ¿Es parte de Kubernetes? | En qué momento real se usa |
| --- | --- | --- | --- |
| **`floci` (`floci-cli`)** | Emulador ligero de servicios de nube (AWS, Azure, GCP, OCI) que corre en local (similar a *LocalStack*). | **No.** Es una herramienta externa. | En el curso sirve para simular servicios cloud locales (como un registry privado o buckets S3 / secretos en nube) **sin gastar dinero ni requerir cuenta real de AWS**. Si estás practicando K8s puro, puedes ignorar qué hace por debajo. |
| **`helm`** | Gestor de paquetes de Kubernetes (como `apt`, `npm` o `pip`, pero para clústeres). Usa `Chart.yaml` + `templates/` + `values-{env}.yaml`. | Herramienta del ecosistema K8s. | Permite instalar stacks completos (Prometheus, Kyverno) y publicar versiones propias con `helm upgrade`, `helm history` y `helm rollback` (**S11**). |
| **`kustomize`** | Personalizador declarativo de YAML puro (`base/` + `overlays/{dev,qa,prod}`) integrado nativamente en **`kubectl`** (`apply -k`, `diff -k`). | Core nativo de `kubectl`. | Cambia réplicas, recursos o namespace por ambiente sin usar plantillas `{{ }}`, evitando tocar el YAML base (**S11**). |
| **`syft`** | Generador de inventario de paquetes de software (**SBOM**, archivo `sbom.cdx.json` en formato CycloneDX). | Supply Chain / DevSecOps. | Documenta qué librerías y paquetes trae cada imagen para ubicar vulnerabilidades futuras en segundos (**S10**). |
| **`kubeseal`** | CLI de *Bitnami Sealed Secrets*. Cifra secretos de Kubernetes. | Seguridad K8s. | Un `Secret` normal de K8s solo usa **Base64** (cualquiera lo decodifica en 1 segundo). `kubeseal` lo convierte en un `SealedSecret` cifrado que **sí puedes subir a Git** con tranquilidad (**S6**). |
| **`cosign`** | Firma criptográfica de imágenes de contenedores (Sigstore). | Seguridad / Supply Chain. | Demuestra matemáticamente en **S10** que la imagen salió de tu pipeline y permite que **Kyverno `verifyImages` (`S9`)** bloquee imágenes no firmadas. |
| **`hey` / `k6`** | Generadores de tráfico HTTP falso (pruebas de carga). | Pruebas de rendimiento. | Lanzan miles de peticiones por segundo a tu API para medir latencia y comprobar que Kubernetes crea réplicas nuevas cuando sube la carga (HPA). |
| **`glab`** | CLI oficial de GitLab. | CI/CD y GitOps. | Permite lanzar y vigilar pipelines de GitLab y Merge Requests desde tu terminal. |

**Otras herramientas mencionadas en el temario (`03 Mapa del Curso`) que aparecerán más adelante:**
- **`dive`:** te deja abrir una imagen Docker capa por capa para ver qué archivo pesó de más.
- **`kubectx` y `kubens`:** atajos para cambiar de clúster (`ctx`) o de namespace (`ns`) sin escribir `-n flota-dev` en cada comando.
- **`stern`:** muestra logs en tiempo real de varios Pods al mismo tiempo con colores.
- **`syft` / `gitleaks` / `semgrep` / `kube-bench`:** herramientas de auditoría DevSecOps (lista de componentes SBOM, fugas de secretos en Git, análisis de código y auditoría CIS de seguridad del clúster).

---

## 3. Desarmando la "caja negra": `scripts/sandbox_floci.sh` línea por línea

En la sesión `S4`, el primer paso fue correr `./scripts/sandbox_floci.sh`. Cuando un instructor te dice *"corre este script"* sin explicarte qué hace, te quedas sin entender cómo nació tu clúster. Aquí tienes cada línea traducida:

```bash
#!/usr/bin/env bash
set -euo pipefail
```
- **`#!/usr/bin/env bash`:** Le dice a Linux que lea este archivo usando `bash`.
- **`set -euo pipefail` (modo estricto):**
  - `-e`: si cualquier línea falla, detiene el script al instante (no sigue a ciegas).
  - `-u`: si escribiste mal el nombre de una variable, aborta en vez de asumir valor vacío.
  - `-o pipefail`: si falla un comando antes de un pipe `|`, también cuenta como error.

```bash
floci aws start --detach 2>/dev/null || true
floci aws wait --timeout 2m
```
- Arranca el emulador local `floci` en segundo plano (`--detach`).
- `2>/dev/null || true` es un truco de Bash: *"si ya estaba encendido y marca error, oculta el mensaje (`2>/dev/null`) y no abortes el script (`|| true`)"*.
- Luego espera hasta 2 minutos a que responda listo.

```bash
minikube start --nodes 3 --driver=docker --profile flota-lab
```
- Crea un clúster Kubernetes llamado **`flota-lab`** con **3 nodos** (1 Control Plane + 2 Workers), usando **Docker** como motor para simular esos 3 servidores.

```bash
minikube addons enable metrics-server --profile flota-lab
minikube addons enable ingress --profile flota-lab
minikube addons enable metallb --profile flota-lab
```
- Enciende los 3 complementos (medidor de CPU/RAM, recepcionista HTTP NGINX y balanceador local MetalLB). *(Nota: si el script omite `--profile flota-lab`, funciona si `flota-lab` ya quedó como perfil activo, pero poner `-p` o `--profile` explícito evita accidentes).*

```bash
kubectl config use-context flota-lab
kubectl create namespace flota-lab --dry-run=client -o yaml | kubectl apply -f -
```
- **`kubectl config use-context flota-lab`:** Apunta tu control remoto `kubectl` hacia ese clúster específico (por si luego tienes otro clúster de pruebas o de oficina).
- **`--dry-run=client -o yaml | kubectl apply -f -`:** Este patrón se llama **idempotencia**.
  - Si corres `kubectl create namespace flota-lab` dos veces seguidas, la segunda vez **falla** (`AlreadyExists`).
  - Con `--dry-run=client -o yaml` le pides que **no lo cree todavía, solo imprima el YAML en pantalla**, y con `| kubectl apply -f -` se lo pasas a `apply`, que dice: *"si no existe, créalo; si ya existe, no marques error"*.

---

## 4. Aclaración de nombres (para que no choques entre tus notas de clase y tu futuro Playbook)

Si revisaste los documentos originales de tu carpeta, habrás notado que había **dos nombres distintos para todo**:

| Concepto | En tus notas de clase (`S1–S5`) | En tu `Playbook Propio` original | Qué usaremos en esta guía unificada |
| --- | --- | --- | --- |
| **Nombre del perfil Minikube** | `flota-lab` | `mi-cluster` | Usaremos **`mi-cluster`** en el Playbook para impartir (con nota equivalente a `flota-lab` para tu oficina). |
| **Namespaces de trabajo** | `flota-dev`, `flota-qa`, `flota-prod` | `demo-dev` | **`demo-dev` / `demo-qa` / `demo-prod`** en tu curso (equivalente a `flota-*`). |
| **Nombre de la app de ejemplo** | `flota-api:segura` (puerto `8080`) | `demo-segura:v1` (puerto `8000`) | **`demo-api` / `demo-segura:v1`** (puerto `8000`) o imagen pública no-root `nginxinc/nginx-unprivileged:1.27-alpine` (puerto `8080`) para que cualquier alumno pueda correr los ejemplos sin depender de un repo privado. |
| **Carpetas de ejercicios** | `ejercicios/s04`..`s09` (del temario viejo de 2 h) | `00-entorno`..`04-kubernetes-base` | Mapeo claro y plantillas YAML listas en [`K8S-04-PLANTILLAS-YAML-COMENTADAS.md`](./K8S-04-PLANTILLAS-YAML-COMENTADAS.md). |

---

## Siguiente paso

Ahora que ya sabes **qué es cada herramienta y qué puedes ignorar hoy**, pasa a [`K8S-02-DE-CERO-A-DOMINAR-S4-S5.md`](./K8S-02-DE-CERO-A-DOMINAR-S4-S5.md) para entender **toda la película de Kubernetes paso a paso (sin saltos)** y dominar al 100% lo que vieron en `S4` y `S5`.
