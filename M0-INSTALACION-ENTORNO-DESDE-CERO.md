# M0-B — Instalación Paso a Paso del Entorno desde Cero (Windows + WSL2, Linux y macOS)

> **Para quién es esta guía:** Para ti si estás en una computadora nueva sin Linux, Docker ni Kubernetes instalados. Sigue los pasos en orden y al final ejecuta `bash practicas/00-entorno/verificar-entorno.sh` para confirmar que todo quedó verde.

---

## 0. Qué instalar hoy vs. qué instalar después (No te abrumes)

No necesitas instalar las 12 herramientas el día 1. Instálalas por etapas conforme avances en el curso:

| Etapa del curso | Herramientas obligatorias | Para qué sirven |
| --- | --- | --- |
| **Bloque 1 — Docker (`S1–S3`)** | **WSL2 (Linux)**, **`git`**, **`python3`**, **`curl`**, **`Docker Engine`** (+ Compose v2) | Correr contenedores, construir imágenes y levantar `compose.yaml`. |
| **Bloque 2 — K8s Base (`S4–S7`)** | **`kubectl`**, **`minikube`**, **`kubeseal`** *(en S6)* | Crear el clúster local de 3 nodos y operarlo. |
| **Bloque 2 — Escala, Seguridad y GitOps (`S8–S12`)** | **`helm`**, **`trivy`**, **`cosign`**, **`hey`** *(opcional: `kompose`)* | Instalar Prometheus/Loki/Kyverno, escanear CVEs, firmar imágenes y probar carga. |

---

## 1. Ruta Recomendada en Windows 10/11: WSL2 (`Oracle Linux 9` o `Ubuntu`) + Docker Engine

> **¿Docker Engine en WSL2 vs. Docker Desktop?**  
> - **Opción A (Recomendada para aprender y empresas — Docker Engine nativo en WSL2):** 100% gratuito sin restricciones de licencia corporativa, consume menos RAM y funciona exactamente igual que un servidor Linux real.  
> - **Opción B (Alternativa rápida solo para uso personal/educativo — Docker Desktop):** Si prefieres un instalador gráfico de 1 clic en Windows o macOS, instala Docker Desktop y activa *Settings → Resources → WSL Integration* hacia tu distro Linux; con eso puedes saltar directo al **Paso 3** (`kubectl` y `minikube`).

### Paso 1 — Instalar WSL2 y tu distribución Linux (en **PowerShell como Administrador**)
```powershell
# Ver distribuciones disponibles e instalar Oracle Linux 9.5 (o Ubuntu-24.04 si prefieres)
wsl --list --online
wsl --install -d OracleLinux_9_5

# Si es la primera vez que activas WSL2, reinicia Windows cuando lo pida.
# Luego verifica que esté en versión 2:
wsl -l -v
```
Cuando se abra la ventana de Linux, crea tu usuario y contraseña. A partir de aquí **todos los comandos van dentro de la terminal Linux**, siempre empezando con `cd ~`.

---

### Paso 2 — Activar `systemd`, instalar `git`, `python3` y Docker Engine (dentro de WSL2)

#### A) En **Oracle Linux 9 / RHEL 9**
```bash
# 1. Activar systemd para que Docker arranque como servicio real
echo -e "[boot]\nsystemd=true" | sudo tee /etc/wsl.conf
```
Cierra WSL y reinícialo desde PowerShell (`wsl --terminate OracleLinux_9_5`), luego vuelve a abrir tu terminal Linux y verifica:
```bash
ps -p 1 -o comm=        # Debe responder: systemd

# 2. Paquetes base y enlace simbólico python -> python3
sudo dnf install -y git python3 python3-pip curl wget tar dnf-plugins-core
sudo ln -sf /usr/bin/python3 /usr/local/bin/python

# 3. Instalar Docker Engine + Compose v2
sudo dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo
sudo dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"
```
**Importante:** Cierra y vuelve a abrir tu terminal Linux para aplicar el grupo `docker`, y comprueba:
```bash
docker version
docker run --rm hello-world
```

#### B) En **Ubuntu 22.04 / 24.04** (o Linux nativo basado en Debian)
```bash
echo -e "[boot]\nsystemd=true" | sudo tee /etc/wsl.conf
# (Reinicia WSL desde PowerShell con: wsl --terminate Ubuntu)

sudo apt-get update && sudo apt-get install -y ca-certificates curl git python3 python3-pip
# Si tu red corporativa bloquea HTTP en apt (403 Forbidden), reemplaza http:// por https:// en /etc/apt/sources.list
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker "$USER"
# Cierra y reabre la terminal, luego prueba: docker run --rm hello-world
```

---

### Paso 3 — Instalar `kubectl`, `minikube` y `helm` (para `S4–S12`)
```bash
# 1. kubectl (cliente oficial de Kubernetes)
KVER=$(curl -fsSL https://dl.k8s.io/release/stable.txt)
curl -fsSL "https://dl.k8s.io/release/${KVER}/bin/linux/amd64/kubectl" -o kubectl
sudo install -m 0755 kubectl /usr/local/bin/kubectl && rm -f kubectl

# 2. minikube (clúster local de 3 nodos sobre Docker)
curl -fsSL https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64 -o minikube
sudo install -m 0755 minikube /usr/local/bin/minikube && rm -f minikube

# 3. helm (gestor de paquetes de Kubernetes — S8, S9, S11)
curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

---

### Paso 4 — Instalar herramientas DevSecOps y Carga (`trivy`, `kubeseal`, `cosign`, `hey`)
Instálalas cuando llegues a `S2` (`trivy`), `S6` (`kubeseal`), `S8` (`hey`) y `S9–S10` (`cosign`):
```bash
# 1. Trivy (escáner de vulnerabilidades e IaC)
curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sudo sh -s -- -b /usr/local/bin

# 2. kubeseal (cifrado de SealedSecrets — filtra solo releases numéricos vX.Y.Z)
KSEAL_VER=$(curl -fsSL "https://api.github.com/repos/bitnami-labs/sealed-secrets/releases?per_page=10" \
  | grep -oE '"tag_name":\s*"v[0-9]+\.[0-9]+\.[0-9]+"' | head -n1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+')
curl -fsSL "https://github.com/bitnami-labs/sealed-secrets/releases/download/v${KSEAL_VER}/kubeseal-${KSEAL_VER}-linux-amd64.tar.gz" \
  | sudo tar -xz -C /usr/local/bin kubeseal

# 3. cosign (firma criptográfica de imágenes — S9/S10)
COSIGN_VER=$(curl -fsSL https://api.github.com/repos/sigstore/cosign/releases/latest | grep -oE '"tag_name":\s*"v[^"]+"' | cut -d'"' -f4)
curl -fsSL "https://github.com/sigstore/cosign/releases/download/${COSIGN_VER}/cosign-linux-amd64" -o cosign
sudo install -m 0755 cosign /usr/local/bin/cosign && rm -f cosign

# 4. hey (generador de carga HTTP — compilado limpio con Docker por si tu proxy bloquea S3)
docker run --rm -v /tmp:/out golang:1.24-alpine sh -c \
  "CGO_ENABLED=0 go install github.com/rakyll/hey@v0.1.5 && cp /go/bin/hey /out/hey" \
  && sudo install -m 0755 /tmp/hey /usr/local/bin/hey && rm -f /tmp/hey

# 5. kompose (traductor didáctico Docker Compose -> YAML K8s en S3/Lección 8)
curl -fsSL https://github.com/kubernetes/kompose/releases/latest/download/kompose-linux-amd64 -o kompose \
  && sudo install -m 0755 kompose /usr/local/bin/kompose && rm -f kompose
```

---

## 2. Nota rápida para **macOS**
Si usas Mac (Apple Silicon o Intel) con Homebrew:
```bash
brew install --cask docker       # O Colima / OrbStack + docker cli
brew install git python3 kubectl minikube helm trivy kubeseal cosign hey kompose
```

---

## 3. Verificación Final del Entorno
Clona este repositorio dentro de tu carpeta personal Linux (`~`) y corre el verificador:
```bash
cd ~
git clone https://github.com/GaelRomero28/curso-docker-k8s.git
cd curso-docker-k8s
bash practicas/00-entorno/verificar-entorno.sh
```
Si **Bloque 1 (Base)** sale todo `[OK]` y `Docker Engine` muestra `Client` y `Server`, ¡estás 100% listo para pasar a [`M0-PRERREQUISITOS-LINUX-TERMINAL-Y-REDES.md`](./M0-PRERREQUISITOS-LINUX-TERMINAL-Y-REDES.md) y arrancar la Sesión 1!
