# K8s 07 — Guía Previa para Tu Sesión 7 (`Rollbacks`, `Ingress` y Almacenamiento Persistente)

> **Para qué sirve esta guía:** Adelantarte al cierre del Bloque 2 (**Sesión 7:** *Despliegues reversibles, Ingress y almacenamiento persistente*). Si lees estos 4 puntos antes de entrar a clase, entenderás al instante todo lo que muestre el instructor.

![Sesión 7: Rollbacks, Ingress, Storage y NetworkPolicy](./assets/10-sesion-7-rollbacks-ingress-storage.jpg)

---

## 1. Despliegues Reversibles (`RollingUpdate`, `Rollback`, `Blue/Green`, `Canary`)

Cuando actualizas una aplicación de `v1` a `v2` en un `Deployment`, Kubernetes guarda el historial de revisiones (`ReplicaSets` antiguos en 0 réplicas) para que puedas regresar en segundos si algo falla:

- **`RollingUpdate` (estrategia por defecto):** Crea Pods nuevos `v2` gradualmente y, solo cuando pasan su `readinessProbe`, apaga los `v1`.
  - `maxSurge`: cuántos Pods extra temporales pueden existir durante el cambio.
  - `maxUnavailable`: cuántos Pods pueden estar apagados a la vez (`0` = cero pérdida de capacidad).
- **Comandos clave de Rollback:**
  - `kubectl rollout status deployment/demo-api -n demo-dev` → vigila el avance en vivo.
  - `kubectl rollout history deployment/demo-api -n demo-dev` → lista revisiones (`1`, `2`, `3`) y su anotación `kubernetes.io/change-cause`.
  - `kubectl rollout undo deployment/demo-api -n demo-dev` → regresa a la versión anterior (o `--to-revision=1`).
- **Estrategias avanzadas (mención a Argo Rollouts):**
  - **Blue/Green:** Corres `v1` (Blue) y `v2` (Green) completas al mismo tiempo; pruebas `v2` y cambias el `Service` de golpe hacia Green (si falla, regresas el switch en 1s).
  - **Canary (`90/10`):** Mandas solo 10% de usuarios reales a `v2` mientras 90% sigue en `v1`. Si las métricas (`error rate`, latencia) son sanas, promueves al 100%.

---

## 2. Cómo Entra Tráfico Real (`ClusterIP` → `NodePort` → `MetalLB` → `Ingress` + `cert-manager`)

En `S4`, el script inicial encendió los addons **`ingress`** y **`metallb`**. En esta sesión por fin los conectas:

```mermaid
flowchart LR
    USR["Usuario (HTTPS)"] -->|"demo.local (TLS)"| ING["Ingress NGINX + cert-manager"]
    ING -->|"/ -> puerto 80"| SVC["Service (ClusterIP)"]
    SVC -->|"selector: app=demo-api"| POD["Pods (8080)"]
```

| Tipo / Pieza | Cómo funciona | Para qué se usa |
| --- | --- | --- |
| **`ClusterIP`** (default) | IP interna privada solo visible dentro del clúster. | Comunicación interna (`api → postgres`). |
| **`NodePort`** | Abre un puerto fijo (`30000–32767`) en todos los nodos. | Pruebas rápidas (`IP_NODO:31200`), no usuarios finales. |
| **`LoadBalancer` + `MetalLB`** | Pide una IP dedicada externa. En nube te la da AWS/Azure; on-premise la entrega **MetalLB** desde un *pool* de IPs locales. | Exponer servicios TCP/UDP o al propio controlador `Ingress`. |
| **`Ingress` (NGINX) + `cert-manager`** | 1 solo recepcionista HTTP/HTTPS que enruta por dominio/ruta (`demo.local/api` vs `demo.local/web`). **`cert-manager`** emite y renueva certificados TLS (`HTTPS`) automáticamente. | Exponer aplicaciones web/APIs en producción con TLS. |

---

## 3. Almacenamiento Persistente (`PV`, `PVC`, `StorageClass` y `Longhorn`)

Conecta directo con los **Named Volumes** de Docker (`S3`):
1. **`PersistentVolume (PV)`:** El disco físico/virtual real disponible en el clúster.
2. **`PersistentVolumeClaim (PVC)`:** El ticket donde tu Pod pide espacio (`256Mi`, `ReadWriteOnce`).
3. **`StorageClass`:** La "fábrica automática" (*provisioner*) que crea el `PV` al instante cuando alguien entrega un `PVC`.
4. **¿Qué es `Longhorn` en on-premise?** En `minikube`, los discos viven en una carpeta local (`standard`) de 1 solo nodo. En producción on-premise, **Longhorn** agrupa el disco libre de varios Workers y replica tus bloques entre servidores (si muere el Worker 2, tus datos siguen sanos en otro nodo, y además permite sacar *snapshots* y restaurarlos).

---

## 4. `NetworkPolicies` (El Firewall Interno Real)

En `S5` viste que un **`Namespace` NO aísla tráfico de red**. Para proteger una base de datos como hiciste en Docker (`red-frontend` vs `red-backend`), usas una **`NetworkPolicy`**:
- Ejemplo listo para practicar en [`07-networkpolicy-aislamiento.yaml`](./practicas/02-kubernetes/07-networkpolicy-aislamiento.yaml): bloquea tráfico entrante a `demo-db` excepto desde Pods con etiqueta `app=demo-api` en el puerto `5432`.
- *Tip clave de laboratorio:* El driver de red sencillo de `minikube` por defecto no siempre aplica `NetworkPolicies` a menos que se inicie con un CNI compatible (como Calico o Cilium); el YAML se valida sin error, pero en producción el CNI es quien hace cumplir las reglas en iptables/eBPF.

---

## 5. Plantillas Listas Para Practicar (`practicas/02-kubernetes/`)

- [`05-ingress.yaml`](./practicas/02-kubernetes/05-ingress.yaml) — Regla `Ingress` NGINX apuntando a `demo-api`.
- [`07-networkpolicy-aislamiento.yaml`](./practicas/02-kubernetes/07-networkpolicy-aislamiento.yaml) — Firewall `Ingress` hacia `demo-db:5432`.
- [`08-pvc-y-config-montado.yaml`](./practicas/02-kubernetes/08-pvc-y-config-montado.yaml) — `PVC` montado en `/data` junto a `Deployment` endurecido (`PSS restricted`).
