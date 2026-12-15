# K8s 05 — De Tu Laptop a Producción: Pruebas vs. On-Premise vs. Cloud (`AWS EKS`, `Azure AKS`, `GKE`)

> **La duda del millón cuando terminas `S4–S5`:** *"Ya levanté `minikube` con 3 nodos en mi laptop... ¿eso se usa en producción? ¿Se paga por cada clúster, por el Control Plane, por cada Worker, o es gratis?"*  
> Aquí tienes la respuesta clara para que **tú lo entiendas** y sepas explicarlo en clase cuando un alumno te pregunte por AWS, Azure o servidores propios.

![Pruebas vs On-Premise vs Cloud](./assets/08-pruebas-vs-onpremise-vs-cloud.jpg)

---

## 1. Primera verdad clave: ¿Se paga por usar Kubernetes?

**Kubernetes como software es 100% gratuito y *open-source* (`$0` de licencias).**  
Nadie te cobra por crear `Pods`, `Deployments`, `Namespaces` ni por usar `kubectl`.

Lo que **sí cuesta dinero** en el mundo real son **dos cosas**:
1. **Las computadoras (CPU, RAM, discos y red)** donde corren tus contenedores.
2. **Quién cuida el "cerebro" (`Control Plane`: `apiserver`, `etcd`, `scheduler`)** — o pagas horas de tu equipo de infraestructura en tus servidores propios, o le pagas a AWS/Azure/Google para que lo operen por ti.

> **¿`minikube` se usa en producción?**  
> **JAMÁS.** `minikube` (igual que `kind` o `k3d`) es un simulador para tu laptop o pruebas rápidas. Si apagas tu computadora o reinicias Docker, todo se detiene; no está pensado para atender usuarios reales ni escalar en varios servidores físicos.

---

## 2. Comparativa Completa: Los 3 Escenarios Reales

| Aspecto | 1. Pruebas / Laptop (`minikube`) | 2. Producción On-Premise (`kubeadm` / `k3s`) | 3. Producción en Cloud (`AWS EKS`, `Azure AKS`, `GKE`) |
| --- | --- | --- | --- |
| **¿Para qué sirve?** | Aprender y probar YAML en tu PC. | Correr en el datacenter o servidores propios de tu empresa. | Correr en nube pública delegando el mantenimiento del cerebro. |
| **¿Cómo corre?** | 1 o 3 contenedores Docker fingiendo ser servidores. | Servidores físicos o Máquinas Virtuales reales en tu red. | Máquinas Virtuales (EC2 / Azure VMs / GCE) o modo Serverless. |
| **Control Plane (Cerebro)** | Corre en tu PC; tú ves `/etc/kubernetes/manifests/`. | **Tú** instalas y mantienes mínimo **3 nodos maestros** (quórum `etcd`) con *taint* para que no corran apps ahí. | **Lo opera la nube.** Ellos cuidan `apiserver`, `etcd`, backups y parches. Tú **ni ves** esos nodos maestros. |
| **Workers (Obreros)** | Contenedores Docker en tu laptop. | Tus servidores Workers con `kubelet` + `containerd`. | Tus VMs Workers (EC2 / Azure VM / GCE) o Serverless (Fargate / Autopilot). |
| **LoadBalancer (`Service`)** | Addon **`metallb`** simulando IPs. | **`metallb`** (o balanceador físico tipo F5/HAProxy). | **Nativo:** AWS ELB/ALB, Azure Load Balancer, Cloud LB (sin MetalLB). |
| **Discos (`PVC`)** | `standard` local dentro de minikube. | **Longhorn**, Ceph, NFS o cabina SAN corporativa. | **Nativo:** AWS EBS/EFS, Azure Disk/Files, Persistent Disk. |
| **¿Qué cuesta dinero?** | **$0** (usa la RAM de tu laptop). | **$0 de licencia K8s.** Pagas hardware, luz, datacenter y horas de tu equipo operando *(salvo que compres suite empresarial como OpenShift)*. | **1) Tarifa por Clúster** (Control Plane) + **2) Pago por cada VM Worker** + **3) Discos, IPs y tráfico**. |

---

## 3. Cómo cobra exactamente la Nube (`AWS EKS`, `Azure AKS`, `GKE`)

En la nube, tu factura de Kubernetes se divide siempre en **dos partes independientes**:

### Factura A — El Control Plane (Se cobra POR CLÚSTER, no por cantidad de Pods ni de Workers)

| Proveedor | Tarifa por Clúster (Control Plane) | Aproximado al mes (24/7) | Detalle importante |
| --- | --- | --- | --- |
| **AWS EKS** | **`$0.10 USD / hora`** (Soporte Estándar) | **`~$73 USD / mes`** | Aplica a cada clúster desde que lo creas hasta que lo borras. Si dejas una versión vieja >14 meses (*Extended Support*), sube a `$0.60/h`. |
| **Azure AKS (Free Tier)** | **`$0.00 / hora`** | **`$0 / mes`** | Ideal para dev/pruebas: **no tiene SLA financiero** de disponibilidad en el Control Plane. |
| **Azure AKS (Standard Tier)** | **`$0.10 USD / hora`** | **`~$73 USD / mes`** | Recomendado para producción: incluye **SLA garantizado** (99.9%–99.95% con zonas de disponibilidad). |
| **Google Cloud GKE** | **`$0.10 USD / hora`** | **`~$74.40 USD / mes`** | Google otorga **1 crédito mensual de `$74.40`** por cuenta de facturación que cubre 1 clúster Autopilot o Zonal Standard. |

> **¡Atención a esta trampa de principiante!**  
> Muchas personas creen que *"AKS Free Tier es gratis"*. **FALSO:** lo único gratis en AKS Free es el Control Plane (`$0/h`), **pero los Workers (las máquinas virtuales donde corren tus Pods), los discos y los LoadBalancers SIEMPRE se cobran.**

---

### Factura B — Los Workers, Discos y Red (Aquí está el 80% de tu gasto)

Además de la tarifa fija del clúster (`~$73 USD/mes`), pagas por todo lo que ejecutan tus aplicaciones:
1. **Nodos Workers (VMs):** Si tu clúster tiene 3 máquinas `t3.medium` / `D2s` encendidas 24/7, pagas esas 3 VMs completas estén ocupadas al 10% o al 90%.
   - *(Modo Serverless como **AWS Fargate** o **GKE Autopilot**: no pagas VMs completas, sino que pagas por el CPU y RAM exactos declarados en los **`requests`** de tus Pods).*
2. **Almacenamiento (`PVC`):** Cada disco persistente que pida tu `StatefulSet` (`data-demo-db-0`, `data-demo-db-1`) se cobra por GB al mes (ej. AWS EBS, Azure Managed Disk).
3. **Red / Balanceadores:** Cada `Service` tipo `LoadBalancer` o `Ingress` que pida una IP pública en la nube crea un balanceador real en AWS/Azure que cobra por hora + tráfico saliente.

---

## 4. Ejemplo Real: ¿Conviene crear un clúster por ambiente (`dev`, `qa`, `prod`)?

Aquí es donde **todo lo que viste en la Sesión S5 (`Namespaces`, `ResourceQuota`, `PSS`) cobra sentido financiero**:

- **Escenario Caro (3 clústeres separados en EKS o AKS Standard):**
  - `cluster-dev` (`$73` Control Plane + 2 Workers)
  - `cluster-qa` (`$73` Control Plane + 2 Workers)
  - `cluster-prod` (`$73` Control Plane + 3 Workers)
  - **Solo en Control Planes ya pagaste `~$219 USD/mes`**, más 7 máquinas virtuales subutilizadas.

- **Escenario Inteligente (2 clústeres: 1 compartido No-Prod + 1 aislado Prod):**
  - **`cluster-noprod`** (en AKS Free `$0/h`, o 1 solo EKS `$73/h` compartido): adentro creas **`Namespace demo-dev`** y **`Namespace demo-qa`**, protegidos con `ResourceQuota` y `LimitRange` para que `dev` no se coma la RAM de `qa`.
  - **`cluster-prod`** (EKS o AKS Standard `$73/h` con SLA): completamente aislado para producción, con **`PSS restricted`**, **`PDB`**, `NetworkPolicies` y backups.

**Moraleja para tu clase:**  
> *"Los **`Namespaces`** existen no solo para ordenar nombres (`api.demo-dev` vs `api.demo-qa`), sino para **ahorrar cientos o miles de dólares al mes** compartiendo el mismo clúster de forma segura entre equipos o ambientes de prueba."*

---

## 5. Qué cambia en tus comandos cuando pasas de `minikube` a Producción

La gran magia de Kubernetes es que **el 90% de tus YAML (`Deployment`, `Service`, `ConfigMap`, `Secret`, `PDB`, `PSS`, `StatefulSet`) NO cambian**. Solo cambian 3 cosas alrededor:

1. **Cómo creas el clúster:** ya no corres `minikube start`; lo creas con Terraform / consola de AWS/Azure/GCP, o con `kubeadm` en servidores propios.
2. **Cómo te conectas (`kubectl`):** solo cambias el contexto (`aws eks update-kubeconfig ...` o `az aks get-credentials ...`) y sigues tirando exactamente los mismos `kubectl apply`, `get`, `describe`, `logs`.
3. **Qué pasa si apagas tu laptop:** en `minikube`, el clúster muere contigo. En On-Premise o Cloud, tú cierras tu laptop, te vas a dormir, y el clúster sigue atendiendo usuarios 24/7.

---

## 6. La Regla `3×3` para Alta Disponibilidad (HA) en On-Premise

Cuando diseñas un clúster on-premise real con `kubeadm`, la arquitectura mínima recomendada de producción se conoce como **topología `3×3`** (**3 nodos Control Plane + 3 o más nodos Workers**):

| Parte de la regla | Por qué deben ser `3` (y no `1` ni `2`) | Qué tolera si algo falla |
| --- | --- | --- |
| **Primer `3`: 3 Control Planes** *(con taint para no correr apps)* | **`etcd`** usa consenso **Raft** (`N/2 + 1`): con `1` nodo toleras `0` caídas; con **`2` nodos** también toleras **`0` caídas** (si cae `1`, `1/2` no es mayoría y `etcd` se bloquea); con **`3` nodos**, si cae `1` quedan **`2/3`** y el cerebro sigue vivo. | Soporta que se apague o reinicie **1 servidor maestro completo** sin detener `kubectl`, el scheduler ni los despliegues. |
| **Segundo `3`: 3+ Workers** *(donde viven tus Pods y discos)* | Si solo tuvieras `2` Workers al 60% de uso y muere `1`, tus Pods no cabrían en el único sobreviviente. Además, almacenamientos distribuidos on-premise como **Longhorn** guardan **3 réplicas de disco por defecto** en **3 nodos distintos**. | Permite apagar **1 Worker** para mantenimiento (`kubectl drain`) o por falla de hardware mientras los otros **2 Workers** absorben la carga, mantienen tu `PDB` (`minAvailable`) y conservan réplicas de disco sanas. |

> **Nota sobre los `3` nodos de `minikube` en el curso:** En `minikube --nodes 3` tienes `1 Control Plane + 2 Workers` para simular la separación de papeles en tu laptop (no es HA real); en producción on-premise la regla mínima es **`3` Control Planes + `3+` Workers** (6 nodos totales o más).

