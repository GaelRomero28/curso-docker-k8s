# K8s 06 — Guía Previa para Tu Sesión 6 (Cómo Entender Todo Antes de Entrar a Clase)

> **Para qué sirve esta guía:** En tu curso adaptado a **12 sesiones de 3 horas** (36 h totales), ya completaste `S1–S5` y **mañana entras a la Sesión 6** (que cierra el Bloque 2 de Kubernetes). Aquí tienes **por adelantado y en español simple** los 5 temas que verás mañana, para que cuando el instructor tire comandos ya sepas exactamente qué está pasando.

![Sesión 6: Configuración, Redes, Rollbacks y Almacenamiento](./assets/09-sesion-6-redes-config-storage.jpg)

---

## 1. Dónde estás parado en el programa (Mapa de 18 sesiones de 2 h → 12 sesiones de 3 h)

El temario original se diseñó en 18 módulos de 2 h, pero en tu oficina se adaptó a **12 sesiones de 3 h** (cada sesión de 3 h cubre ~1.5 módulos originales):

| Tu Sesión Real (3 h) | Módulos equivalentes | Qué cubre |
| --- | --- | --- |
| **S1 – S3** *(Completado)* | Bloque 1 (Docker) | Engine, ciclo de vida, `Dockerfile` multi-stage, `trivy`, redes, volúmenes, `Compose`, `kompose`. |
| **S4** *(Completado)* | Arquitectura + `kubectl` | Control Plane, `etcd`, `Static Pods`, experimento `scheduler`, debug 3 capas, `jsonpath`. |
| **S5** *(Completado)* | `Namespaces` + Workloads | `ResourceQuota`, `LimitRange`, `PDB`, `PSS restricted`, `StatefulSet`, `DaemonSet`, `Job/CronJob`. |
| **🎯 S6 (Mañana)** | **Cierre Bloque 2** | **`ConfigMap`/`Secret` (`kubeseal`), `Rollouts/Rollbacks` (Blue/Green, Canary), `Ingress` + `MetalLB` + `TLS`, `PV`/`PVC`/`Longhorn` y `NetworkPolicies`.** |
| **S7 – S12** *(Próximas)* | Bloque 3 (DevSecOps & GitOps) | `Probes`, `HPA`/`VPA`/`KEDA`, Observabilidad (`Prometheus`, `Grafana`, `Loki`, `Tempo`), `RBAC`, `Audit Logs`, `Kyverno`, `CI/CD`, `Helm`, `ArgoCD` y Proyecto Final. |

---

## 2. Los 5 Temas de Mañana Explicados Sin Humo

### Tema 1 — `ConfigMap`, `Secret` y `kubeseal` (Configuración sin reempacar la imagen)

En Docker aprendiste a no meter contraseñas ni URLs fijas dentro del `Dockerfile`, sino a pasarlas en un `.env` o con `-e`. En Kubernetes eso se divide en dos objetos:

1. **`ConfigMap`:** Guarda configuración **no sensible** (`APP_ENV=prod`, `API_TIMEOUT=30s` o archivos enteros como `nginx.conf`).
2. **`Secret`:** Guarda credenciales (`DB_PASSWORD`, certificados `TLS`, credenciales `docker-registry` para bajar imágenes privadas).
   - **Trampa clave que debes recordar:** Un `Secret` normal de Kubernetes **NO está cifrado**; solo está codificado en **Base64** (cualquiera corre `base64 -d` y ve la contraseña).
   - **Por qué entra `kubeseal` (Sealed Secrets):** Para poder subir archivos a Git (GitOps) sin filtrar contraseñas, `kubeseal` cifra tu `Secret` usando la llave pública de un controlador dentro del clúster y genera un **`SealedSecret`** que solo el clúster puede descifrar.
   - *(En clase también mencionarán `EncryptionConfiguration` para cifrar `etcd` en reposo, y herramientas empresariales como `SOPS` o HashiCorp `Vault`).*

**Dos formas de inyectarlos al Pod (pregunta clásica en clase):**
- **Como variables de entorno (`env` / `envFrom`):** Fáciles de leer, pero si editas el `ConfigMap`/`Secret` después, **el Pod vivo NO se entera** hasta que lo reinicies (`kubectl rollout restart`).
- **Como archivo montado (`volumeMounts`):** Aparece como archivo dentro del contenedor (ej. `/etc/config/app.properties`). En `ConfigMap`/`Secret` normal se actualiza solo tras unos segundos, pero igual la mayoría de apps no releen archivos hasta reiniciar.

---

### Tema 2 — `Rollbacks` y Estrategias de Despliegue (`RollingUpdate` vs `Blue/Green` vs `Canary`)

Cuando actualizas una app de `v1` a `v2` en Kubernetes, no apagas todo junto; puedes elegir cómo cambiar los Pods:

1. **`RollingUpdate` (el default de `Deployment`):** Va encendiendo Pods de `v2` uno por uno y, solo cuando pasan su prueba de salud (`readinessProbe`), va apagando los de `v1`.
   - `maxSurge`: cuántos Pods extra temporales permite crear arriba del total durante la actualización.
   - `maxUnavailable`: cuántos Pods permite tener apagados al mismo tiempo (en `0`, nunca pierdes capacidad).
2. **`Recreate`:** Mata todos los `v1` primero y luego levanta `v2` (hay corte de servicio; solo se usa si dos versiones no pueden convivir tocando el mismo disco).
3. **Comandos de marcha atrás que verás mañana:**
   - `kubectl rollout history deployment/<nombre>`: lista revisiones (`1`, `2`, `3`) y su anotación `kubernetes.io/change-cause`.
   - `kubectl rollout undo deployment/<nombre>`: regresa instantáneamente a la versión anterior (o `--to-revision=1`).
4. **Estrategias avanzadas (`Blue/Green` y `Canary` — mención a Argo Rollouts):**
   - **Blue/Green:** Tienes `v1` (Blue) atendiendo el 100%, levantas `v2` (Green) completa en paralelo, pruebas que funciona, y cambias el `Service` de golpe hacia Green (si falla, regresas el switch en 1 segundo).
   - **Canary (`90/10`):** Mandas solo el **10%** del tráfico real a `v2` y dejas el **90%** en `v1`. Si las métricas (`error rate`, latencia) salen sanas, subes a 50% y luego 100%.

---

### Tema 3 — Cómo Entra Tráfico Real (`ClusterIP`, `NodePort`, `LoadBalancer/MetalLB`, `Ingress` + `cert-manager`)

En `S4`, el script inicial activó los addons `ingress` y `metallb` sin explicarlos. **Mañana es cuando por fin los vas a usar:**

```mermaid
flowchart LR
    USR["Usuario (HTTPS)"] -->|"demo.local (TLS)"| ING["Ingress NGINX + cert-manager"]
    ING -->|"/api -> puerto 80"| SVC["Service (ClusterIP)"]
    SVC -->|"selector: app=demo-api"| POD["Pods (8080)"]
```

- **`ClusterIP`:** IP interna privada. Nadie desde afuera entra directo (ideal para bases de datos o APIs internas).
- **`NodePort`:** Abre el mismo puerto (`30000–32767`) en todos los nodos. Sirve para pruebas rápidas (`IP_NODO:31200`), no para usuarios finales.
- **`LoadBalancer` + `MetalLB`:** Pide una IP dedicada externa. En AWS/Azure te la da la nube; en servidores propios (y en `minikube`), **MetalLB** entrega IPs de un rango (*pool*) local.
- **`Ingress` (NGINX) + `cert-manager`:**
  - En lugar de gastar 1 IP pública por cada microservicio, pones **1 solo `Ingress`** que lee la URL y ruta (`/facturacion` → `svc-fact`, `/boletos` → `svc-boletos`).
  - **`cert-manager`** es un controlador dentro del clúster que emite y renueva automáticamente los **certificados TLS (`HTTPS`)** para que ese `Ingress` no use certificados caducados ni manuales.

---

### Tema 4 — Persistencia Productiva (`PV`, `PVC`, `StorageClass` y `Longhorn`)

Ya viste en `S5` que un `StatefulSet` pide su propio disco. Mañana verás las 3 piezas completas:
- **`PersistentVolume (PV)`:** El disco real disponible.
- **`PersistentVolumeClaim (PVC)`:** El ticket donde tu Pod pide *"quiero 256Mi en modo `ReadWriteOnce`"*.
- **`StorageClass`:** El aprovisionador automático que fabrica el `PV` al instante cuando alguien entrega un `PVC`.
- **¿Qué es `Longhorn` en on-premise?** En `minikube` los discos viven en una carpeta dentro de 1 nodo (`standard`). Si en producción on-premise muere el Servidor 2, perderías ese disco local. **Longhorn** convierte el disco libre de varios Workers en **almacenamiento distribuido y replicado** (si muere un servidor, otra copia del bloque sigue intacta en otro servidor, y además permite sacar *snapshots* y restaurarlos).

---

### Tema 5 — `NetworkPolicies` (El Firewall Interno Real)

En `S5` aprendiste que un **`Namespace` NO bloquea tráfico de red**. Cualquier Pod en `demo-dev` puede hacer `curl` a la base de datos de `demo-prod` por defecto.
- **`NetworkPolicy`** es la pieza equivalente a lo que hiciste en Docker (`S3`) separando `red-frontend` y `red-backend`:
  - Puedes aplicar una política **"Default Deny"** (nadie entra ni sale) y luego abrir reglas exactas por etiquetas: *"Solo los Pods con `app: demo-api` pueden hablarle al puerto `5432` de los Pods con `app: demo-db`"* (y restringir también tráfico saliente `egress`).
  - *(Nota técnica para no tropezar en `minikube`: el driver de red por defecto de algunos clústeres locales básicos ignora `NetworkPolicies` si no se arrancó con CNI tipo Calico/Cilium; el YAML se aplica sin error, pero para que bloquee de verdad en producción o lab requiere un CNI que soporte NetworkPolicy).*

---

## 3. Plantillas nuevas listas para mañana (`practicas/02-kubernetes/`)

Además de `04-configmap-secret.yaml` y `05-ingress.yaml` que ya tienes en la carpeta, acabo de agregar dos archivos más listos para practicar mañana:
- **`07-networkpolicy-aislamiento.yaml`:** Ejemplo comentado de firewall interno (*solo `demo-api` puede tocar el puerto `5432` de `demo-db`*).
- **`08-pvc-y-config-montado.yaml`:** Un `PVC` + `Deployment` que inyecta `ConfigMap` como variable de entorno, monta `Secret` como archivo en `/etc/secreto` y monta el disco `PVC` en `/data` (100% compatible con `PSS restricted`).

---

## 4. Tres preguntas estratégicas que puedes hacer mañana en clase (si algo queda en el aire)

1. *"Cuando cambiamos un valor en el `ConfigMap` o `Secret`, ¿el Pod lo toma en automático o tenemos que disparar un `kubectl rollout restart`?"*
2. *"¿Nuestro clúster `minikube` actual tiene CNI (como Calico) para que la `NetworkPolicy` bloquee tráfico de verdad, o solo validamos el manifiesto?"*
3. *"En producción on-premise con Longhorn, si un Pod se mueve a otro Worker, ¿el `PVC` se mueve con él porque los bloques están replicados?"*
