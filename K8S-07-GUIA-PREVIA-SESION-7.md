# K8s 07 — Sesión 7 al 100%: `Rollbacks`, `Blue-Green`, `Canary`, `Ingress + TLS` y Almacenamiento Persistente

> **Para qué sirve esta guía:** Dominar de punta a punta la **Sesión 7** (*Despliegues reversibles, tráfico HTTP/S con MetalLB + Ingress + TLS y persistencia con PV/PVC*). Incluye la explicación **paso a paso y con ejemplos ejecutables** de **Blue-Green** y **Canary** (justo lo que sigue después del primer *rollback* de la API rota).

![Sesión 7: Rollbacks, Ingress, Storage y NetworkPolicy](./assets/10-sesion-7-rollbacks-ingress-storage.jpg)

---

## 1. Rolling Update y Rollback (`v2` rota → `kubectl rollout undo`)

Cuando actualizas la imagen de un `Deployment` de `v1` a `v2`, Kubernetes **no borra la versión anterior de memoria**: conserva el historial de `ReplicaSets` antiguos (escalados a `0` réplicas) para poder regresar en segundos.

- **`RollingUpdate` (estrategia por defecto):** Crea Pods `v2` gradualmente y, **solo cuando pasan su `readinessProbe`**, apaga los Pods `v1`.
  - `maxSurge`: cuántos Pods extra temporales pueden existir durante el cambio.
  - `maxUnavailable`: cuántos Pods pueden estar apagados a la vez (`0` = cero pérdida de capacidad).
  - `revisionHistoryLimit`: por defecto Kubernetes conserva **`10` `ReplicaSets`** anteriores para permitir `rollout undo`.
- **Por qué la "`v2` rota" no tumbó toda la app:** Si `v2` falla (`CrashLoopBackOff`, `ImagePullBackOff` o falla `/healthz`), su `readinessProbe` jamás marca `Ready`, Kubernetes detiene el avance y **tus Pods `v1` viejos siguen vivos atendiendo usuarios**.
- **Si aparece `deployment is paused`:** alguien detuvo los rollouts con `kubectl rollout pause`; reanuda con **`kubectl rollout resume deploy/demo-api -n demo-dev`** y repite el `undo`.

```bash
# 1. Ver imagen actual e historial de revisiones
kubectl get deploy demo-api -n demo-dev -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'
kubectl rollout history deploy/demo-api -n demo-dev

# 2. Desplegar una v2 rota (ej. tag inexistente) y vigilar cómo se detiene el rollout
kubectl set image deploy/demo-api nginx=nginxinc/nginx-unprivileged:v2-rota -n demo-dev
kubectl rollout status deploy/demo-api -n demo-dev --timeout=45s
kubectl get pods -n demo-dev   # Verás Pods v1 todavía Running + Pod v2 atorado sin Ready

# 3. Revertir al instante a la versión sana previa
kubectl rollout undo deploy/demo-api -n demo-dev
kubectl rollout status deploy/demo-api -n demo-dev
```

---

## 2. Despliegue **Blue-Green** a detalle (Corte instantáneo con doble entorno)

### Analogía para explicarlo en 20 segundos
Imagina un restaurante con **dos cocinas idénticas**:
- **Cocina Blue (`v1`):** es la que está atendiendo a todos los clientes hoy.
- **Cocina Green (`v2`):** la construyes al lado con la versión nueva, **sin meter clientes reales todavía**. Entras tú por la puerta trasera (`kubectl port-forward`) a probar que el platillo salga perfecto.
- Cuando estás 100% seguro, cambias el letrero de la entrada principal (**el `selector` del `Service`**) de `"blue"` a `"green"`. En **menos de 1 segundo**, el 100% de los clientes entra a `Green`. Si a los 30 segundos ves un bug inesperado, regresas el letrero a `"blue"` al instante.

### Cómo se arma técnicamente en Kubernetes

Necesitas **3 objetos en tu YAML** (tienes el ejemplo listo y endurecido en [`10-blue-green.yaml`](./practicas/02-kubernetes/10-blue-green.yaml)):

```mermaid
flowchart LR
    SVC["Service: demo-bg<br/>(selector activo: color=blue)"]
    BLUE["Deployment demo-bg-blue (v1)<br/>labels: app=demo-bg, color=blue"]
    GREEN["Deployment demo-bg-green (v2)<br/>labels: app=demo-bg, color=green"]
    DEV["Tú por port-forward :8081"] -.->|"Prueba privada ANTES del corte"| GREEN
    SVC ==>|"Tráfico 100% actual"| BLUE
    SVC -.->|"patch selector color=green"| GREEN
```

1. **Dos `Deployments` independientes:**
   - `demo-bg-blue` con etiquetas `app: demo-bg` y **`color: blue`**.
   - `demo-bg-green` con etiquetas `app: demo-bg` y **`color: green`**.
2. **Un solo `Service` (`demo-bg`)** cuyo `selector` exige **dos coincidencias**: `app: demo-bg` **y** `color: blue` (o `green`).
   - Gracias al `color`, aunque ambos Deployments estén `Running`, **solo recibe tráfico aquel cuyo color coincida con el del `Service`**.

### Laboratorio paso a paso (usando `practicas/02-kubernetes/10-blue-green.yaml`)

```bash
# 1. Desplegar Blue (v1), Green (v2) y el Service apuntando primero a "blue"
kubectl apply -f practicas/02-kubernetes/10-blue-green.yaml
kubectl get pods -n demo-dev -l app=demo-bg -L color

# 2. Comprobar qué responde el Service principal hoy (en una terminal o en background)
kubectl port-forward svc/demo-bg 8081:80 -n demo-dev &
curl -s http://localhost:8081/version   # Salida esperada: blue-v1

# 3. Probar GREEN EN PRIVADO antes de mover usuarios reales
kubectl port-forward deploy/demo-bg-green 8082:8080 -n demo-dev &
curl -s http://localhost:8082/version   # Salida esperada: green-v2

# 4. ¡CORTE EN VIVO! Cambiar el selector del Service de "blue" -> "green"
kubectl patch svc demo-bg -n demo-dev -p '{"spec":{"selector":{"color":"green"}}}'
curl -s http://localhost:8081/version   # ¡Al instante ya responde green-v2!

# 5. Simulacro de emergencia: revertir en 1 segundo hacia "blue"
kubectl patch svc demo-bg -n demo-dev -p '{"spec":{"selector":{"color":"blue"}}}'
curl -s http://localhost:8081/version   # Vuelve a blue-v1 de inmediato
```

### Lo bueno y las trampas reales de Blue-Green (para responder en clase)
- ✅ **Ventajas:** Rollback en 1 segundo; **cero mezcla de versiones** (ningún usuario ve mitad `v1` y mitad `v2`); pruebas reales completas antes del corte.
- ⚠️ **Desventaja 1 — Cuesta el doble de CPU y RAM mientras coexisten:** Si tu `Deployment` consume 4 GB de RAM, al levantar `Blue + Green` necesitas **8 GB** temporales (revisa siempre tu `ResourceQuota` o capacidad de nodos). Cuando confirmas que `Green` quedó estable, escalas `Blue` a `0` réplicas para liberar recursos.
- ⚠️ **Desventaja 2 — Bases de datos (regla *Expand & Contract*):** Si `Green (v2)` borra o renombra una columna en Postgres que `Blue (v1)` todavía consulta, **ya no puedes hacer rollback rápido** sin romper `Blue`. Siempre haz migraciones compatibles con ambas versiones antes de borrar columnas viejas.

---

## 3. Despliegue **Canary** a detalle (Probar con un % pequeño de tráfico real)

### Analogía para explicarlo en 20 segundos
Su nombre viene de los mineros que bajaban **un canario en jaula** a la mina: si había gas tóxico, el ave avisaba antes de que entrara toda la cuadrilla.  
En software, en lugar de cambiar al 100% de golpe (Blue-Green), mandas solo un **10% de usuarios reales** a `v2 (Canary)` mientras el **90%** sigue en `v1 (Stable)`. Observas logs, latencia y errores `500` durante 15–30 minutos: si todo está sano, promueves al 100%; si falla, solo afectaste a una minoría.

### El truco clave en Kubernetes nativo (El secreto está en las etiquetas)

A diferencia de Blue-Green, en **Canary nativo** el `Service` **NO distingue versiones**; se aprovecha de que Kubernetes balancea tráfico entre **todos** los Pods que coincidan con su `selector`:

```mermaid
flowchart TD
    SVC["Service: demo-canary<br/>(selector SOLO pide: app=demo-canary)"]
    STABLE["Deployment stable (9 réplicas / ~90%)<br/>labels: app=demo-canary, track=stable"]
    CAN["Deployment canary (1 réplica / ~10%)<br/>labels: app=demo-canary, track=canary"]
    SVC -->|"9 de cada 10 peticiones"| STABLE
    SVC -->|"1 de cada 10 peticiones"| CAN
```

- **Deployment `stable`:** tiene etiquetas `app: demo-canary` y `track: stable` (`9` réplicas → o `4` réplicas en laboratorio con cuota ajustada = 80%).
- **Deployment `canary`:** tiene etiquetas `app: demo-canary` y `track: canary` (`1` réplica).
- **Service `demo-canary`:** su `selector` pide **únicamente `app: demo-canary`**.
- **Resultado matemático:** El `Service` mete las **10 IP de Pods** (`9 stable + 1 canary`) en la misma lista de `Endpoints` y `kube-proxy` reparte peticiones entre los 10 Pods → **~90% cae en `v1` y ~10% cae en `v2`**.

### Laboratorio paso a paso (usando `practicas/02-kubernetes/11-canary.yaml`)

> **Ojo con la `ResourceQuota` del lab (`15 Pods` en `demo-dev`):**  
> Si aún tienes Pods de `blue-green` corriendo, límpialos primero (`kubectl delete -f practicas/02-kubernetes/10-blue-green.yaml`) antes de subir Canary a `9+1`, o usa el preset `4+1` (80%/20%) incluido por defecto en `11-canary.yaml` para nunca rebasar la cuota de 15 Pods en tu laptop.

```bash
# 1. Desplegar Canary (por defecto 4 stable + 1 canary = 80%/20% seguro para quota-dev)
kubectl apply -f practicas/02-kubernetes/11-canary.yaml
kubectl get pods -n demo-dev -l app=demo-canary -L track

# (Opcional: si quieres proporción exacta 90/10 y tienes cuota libre, escala stable a 9):
# kubectl scale deploy/demo-canary-stable --replicas=9 -n demo-dev

# 2. Probar cómo se reparte el tráfico lanzando 20 peticiones seguidas
kubectl port-forward svc/demo-canary 8083:80 -n demo-dev &
for i in $(seq 1 20); do curl -s http://localhost:8083/version; done | sort | uniq -c
# Salida esperada aprox (con 4+1): 16 stable-v1  y  4 canary-v2
# Salida esperada aprox (con 9+1): 18 stable-v1  y  2 canary-v2

# 3A. SI CANARY VA BIEN (Promoción y limpieza sin doble tráfico parcial):
# Opción A: escalas stable=0 y promueves la nueva versión como única con réplicas > 0 (luego normalizas imagen/labels)
# Opción B: actualizas la imagen de stable a v2 y apagas canary (--replicas=0) para volver a 1 solo Deployment limpio
kubectl scale deploy/demo-canary-canary --replicas=0 -n demo-dev

# 3B. SI CANARY DA ERRORES (Abortar en 2 segundos):
kubectl scale deploy/demo-canary-canary --replicas=0 -n demo-dev
# Al instante el 100% del tráfico queda únicamente en stable-v1

# Falla clásica: Canary no recibe tráfico -> revisa si labels del Pod coinciden con el selector del Service:
kubectl get svc demo-canary -n demo-dev -o yaml | grep -A3 selector
```

### Limitación del Canary "nativo" vs Producción real (`Ingress` / `Argo Rollouts`)
Esta es una pregunta de entrevista senior que conviene saber:
- **Con `Service` nativo de K8s**, el porcentaje depende de **contar réplicas**: si quieres mandar exactamente **1%** a Canary necesitas **`99` Pods `stable` + `1` Pod `canary`** (= 100 Pods), lo cual es carísimo en RAM.
- **Cómo se hace en producción real:** usando un **Ingress Controller** con pesos (`nginx.ingress.kubernetes.io/canary-weight: "5"`), **Gateway API (`HTTPRoute` weights)**, un Service Mesh (**Istio/Linkerd**) o **`Argo Rollouts`**: el balanceador manda exactamente `5%` aunque solo tengas 2 Pods `stable` y 1 Pod `canary`, y además puede **auto-revertirse solo** si Prometheus detecta errores `5xx`.

---

## 4. Comparativa Rápida: ¿Cuál Estrategia Elijo?

| Estrategia | Cómo cambia el tráfico | Costo extra de CPU/RAM | Velocidad de Rollback | Riesgo si `v2` trae bug | Cuándo usarla |
| --- | --- | --- | --- | --- | --- |
| **`RollingUpdate`** *(default)* | Pod por Pod (`maxSurge` / `maxUnavailable`) | Mínimo (1–2 Pods extra) | Rápido (`rollout undo`, segundos) | Medio (si pasa `readinessProbe` avanza al 100%) | Apps web/APIs normales del día a día. |
| **`Blue-Green`** | De `0% → 100%` al cambiar `selector` del `Service` | **Alto (2× recursos mientras conviven)** | **Instantáneo (< 1 s)** | Bajo si probaste `green` antes por `port-forward` | Cortes críticos donde no pueden convivir 2 versiones a la vez. |
| **`Canary`** | Progresivo (`10% → 25% → 50% → 100%`) | Bajo-Medio (+1 o pocos Pods extra) | **Muy rápido (escalar `canary` a `0`)** | **Mínimo (solo impacta al % pequeño inicial)** | Cambios arriesgados, flujos de pago/login con monitoreo de errores. |

---

## 5. Cómo Entra Tráfico Real (`ClusterIP` → `NodePort` → `MetalLB` → `Ingress + TLS`)

En `S4`, el script inicial encendió los addons **`ingress`** y **`metallb`**. Aquí ves cómo se conectan:

```mermaid
flowchart LR
    USR["Usuario (HTTPS)"] -->|"demo.local (TLS)"| ING["Ingress NGINX + cert-manager"]
    ING -->|"/ -> puerto 80"| SVC["Service (ClusterIP)"]
    SVC -->|"selector: app=demo-api"| POD["Pods (8080)"]
```

| Tipo / Pieza | Cómo funciona | Para qué se usa |
| --- | --- | --- |
| **`ClusterIP`** *(default)* | IP interna privada solo visible dentro del clúster. | Comunicación interna (`api → postgres`, caché, microservicios). |
| **`NodePort`** | Abre un puerto fijo (`30000–32767`) en todos los nodos. | Pruebas rápidas (`IP_NODO:31200`), nunca para usuarios finales. |
| **`LoadBalancer` + `MetalLB`** | Pide una IP externa dedicada. En nube la da AWS/Azure/GCP; on-premise la entrega **MetalLB** desde un *pool* de tu VLAN. | Exponer tráfico **no-HTTP** (TCP/UDP) o al propio `Ingress Controller`. |
| **`Ingress` (NGINX) + `cert-manager`** | 1 solo recepcionista HTTP/HTTPS que enruta por dominio/ruta (`demo.local/api` vs `demo.local/`). **`cert-manager`** emite y renueva certificados **TLS (`HTTPS`)**. | Apps/APIs HTTP(S) públicas sin gastar 1 IP externa por cada servicio. |

```bash
# 1. Validar que MetalLB está activo y tiene su pool de IPs
kubectl get pods -n metallb-system
kubectl get ipaddresspool -A   # Si EXTERNAL-IP queda <pending>, falta pool o el Service no es type: LoadBalancer

# 2. Exponer Ingress y probar con TLS (certificado autofirmado en lab o cert-manager en prod)
kubectl create secret tls demo-tls --cert=tls.crt --key=tls.key -n demo-dev   # Opcional si agregas bloque tls:
kubectl apply -f practicas/02-kubernetes/05-ingress.yaml
kubectl get ingress -n demo-dev
kubectl describe ingress -n demo-dev | tail -10

# Probar usando header Host o dominio nip.io (sin editar /etc/hosts):
curl -i -H "Host: demo.local" http://$(minikube ip -p mi-cluster)/
# Con HTTPS y certificado autofirmado (-k acepta cert de lab: "unknown authority" es normal en pruebas):
# curl -vk https://<IP-o-dominio.nip.io>/ 2>&1 | grep -E 'SSL|subject|HTTP/'
```

> **Fallas típicas de exposición:**  
> - **`EXTERNAL-IP` se queda en `<pending>`:** MetalLB no tiene un `IPAddressPool` / `L2Advertisement` configurado, o el `Service` es `ClusterIP` en lugar de `LoadBalancer`.  
> - **`Ingress` sin columna `ADDRESS`:** falta el controlador `ingress-nginx` (`kubectl get pods -n ingress-nginx` o `minikube addons enable ingress`).  
> - **Con `port-forward`, `address already in use`:** cambia el puerto local (`8082:8080`) o detén el proceso previo.  
> - **`strategic merge patch` en Blue-Green mal formado:** valida las comillas simples/dobles en tu shell o edita el YAML declarativo y aplica con `kubectl apply`.

---

## 6. Almacenamiento Persistente (`StorageClass` → `PV` → `PVC` → `Longhorn`)

Conecta directo con los **Named Volumes** de Docker (`S3`):
1. **`PersistentVolume (PV)`:** El disco físico/virtual real disponible en el clúster.
2. **`PersistentVolumeClaim (PVC)`:** El ticket donde tu Pod pide espacio (`128Mi`, `ReadWriteOnce`).
3. **`StorageClass`:** La "fábrica automática" (*provisioner*) que crea el `PV` al instante cuando alguien entrega un `PVC`.
4. **¿Qué es `Longhorn` en on-premise (y el peligro de `local-path`/`standard` en varios nodos)?**  
   - En `minikube` o en `local-path`, los discos viven en una carpeta física de **1 solo nodo**. Si el Pod muere y Kubernetes lo vuelve a agendar en **ese mismo servidor**, el dato sigue ahí; pero si renace en **OTRO Worker distinto**, **no verá los datos** porque quedaron atrapados en el disco local del servidor anterior!
   - En producción on-premise multi-nodo, **Longhorn** (o Ceph/NFS) agrupa almacenamiento y guarda **3 réplicas de tus bloques** en varios Workers a la vez: aunque muera el Worker 2 y tu Pod renazca en el Worker 3, sigue montando su disco intacto (además de permitir *snapshots*).
   - *Si el `PVC` queda en `Pending` para siempre:* corre `kubectl get storageclass` (`sc`) para comprobar que exista una clase por defecto o coincide exactamente con `storageClassName`.

```bash
# Prueba de persistencia real con practicas/02-kubernetes/08-pvc-y-config-montado.yaml:
kubectl get storageclass
kubectl apply -f practicas/02-kubernetes/08-pvc-y-config-montado.yaml
kubectl get pvc,pv -n demo-dev   # STATUS debe decir Bound

# Escribir un archivo en /data, MATAR el Pod y verificar que el Pod nuevo conserva el dato:
POD=$(kubectl get pod -n demo-dev -l app=demo-app-config -o jsonpath='{.items[0].metadata.name}')
kubectl exec "$POD" -n demo-dev -- sh -c 'echo dato-persistente-ok > /data/prueba.txt'
kubectl delete pod "$POD" -n demo-dev
kubectl wait --for=condition=Ready pod -l app=demo-app-config -n demo-dev --timeout=60s
POD2=$(kubectl get pod -n demo-dev -l app=demo-app-config -o jsonpath='{.items[0].metadata.name}')
kubectl exec "$POD2" -n demo-dev -- cat /data/prueba.txt
```

---

## 7. `NetworkPolicies` (El Firewall Interno Real)

En `S5` viste que un **`Namespace` NO aísla tráfico de red**. Para proteger una base de datos como hiciste en Docker (`red-frontend` vs `red-backend`), usas una **`NetworkPolicy`**:
- Ejemplo listo para practicar en [`07-networkpolicy-aislamiento.yaml`](./practicas/02-kubernetes/07-networkpolicy-aislamiento.yaml): bloquea tráfico entrante a `demo-db` excepto desde Pods con etiqueta `app=demo-api` en el puerto `5432`.
- *Tip clave de laboratorio:* El driver de red sencillo de `minikube` por defecto no siempre aplica `NetworkPolicies` a menos que se inicie con un CNI compatible (como **Calico** o **Cilium**); el YAML se valida sin error, pero en producción el **CNI** es quien hace cumplir las reglas en iptables/eBPF.

---

## 8. Plantillas Listas Para Practicar (`practicas/02-kubernetes/`)

- [`05-ingress.yaml`](./practicas/02-kubernetes/05-ingress.yaml) — Regla `Ingress` NGINX apuntando a `demo-api`.
- [`07-networkpolicy-aislamiento.yaml`](./practicas/02-kubernetes/07-networkpolicy-aislamiento.yaml) — Firewall `Ingress` hacia `demo-db:5432`.
- [`08-pvc-y-config-montado.yaml`](./practicas/02-kubernetes/08-pvc-y-config-montado.yaml) — `PVC` montado en `/data` junto a `Deployment` endurecido (`PSS restricted`).
- [`10-blue-green.yaml`](./practicas/02-kubernetes/10-blue-green.yaml) — Despliegue completo **Blue (`v1`) + Green (`v2`) + Service conmutable** (compatible `PSS restricted`).
- [`11-canary.yaml`](./practicas/02-kubernetes/11-canary.yaml) — Despliegue **Canary (`stable-v1` + `canary-v2`) + Service único** (compatible `PSS restricted` y `quota-dev`).

---

## 9. Checklist de Verificación y Reto Práctico (S7)

- [ ] Hiciste rollback de una `v2` rota con `kubectl rollout undo` y comprobaste que `v1` nunca dejó de responder.
- [ ] Probaste **Blue-Green** validando `green` en privado por `port-forward`, conmutaste el `selector` del `Service` y revertiste a `blue`.
- [ ] Probaste **Canary** verificando el reparto proporcional con `curl ... | sort | uniq -c` y sabes cómo abortar (`replicas=0`) o promover sin dejar doble tráfico parcial.
- [ ] Validaste un `Service LoadBalancer` con `IP` de **MetalLB**, un **Ingress** con dominio (`Host:` / `nip.io`) + secreto **TLS** (`curl -vk`).
- [ ] Creaste un **`PVC` en estado `Bound`**, escribiste en `/data`, borraste el Pod, recuperaste el archivo y puedes explicar por qué **`local-path`/`standard`** no protege contra cambio de nodo mientras **`Longhorn`** sí.
- **Reto de diseño (45 min):** Toma 3 servicios reales de tu equipo y justifica: (1) qué estrategia de despliegue usaría cada uno (`RollingUpdate`, `Blue-Green` o `Canary`), y (2) cómo debería exponerse (`ClusterIP`, `NodePort`, `LoadBalancer` o `Ingress`). *(Siguiente tema natural tras dominar S7: **S8 — Escalabilidad y Observabilidad**: HPA/autoescalado, métricas, logs y trazas).*
