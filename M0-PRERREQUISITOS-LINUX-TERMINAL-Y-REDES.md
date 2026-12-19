# M0 — Prerrequisitos desde Cero: Terminal Linux, Redes, YAML y Git

> **Para quién es este módulo:** Para ti si **nunca has usado Linux, Git, Docker ni Kubernetes**. Si todavía no has instalado WSL2, Docker o `kubectl`, completa primero [`M0-INSTALACION-ENTORNO-DESDE-CERO.md`](./M0-INSTALACION-ENTORNO-DESDE-CERO.md). Luego lee este módulo y practica los ejercicios de 10 minutos **antes de la Sesión 1**.

![M0 desde cero: Windows, WSL2, Puertos y Redes Docker](./assets/18-m0-wsl2-redes-puertos-yaml.jpg)

---

## 1. Dónde estás parado: Windows vs. WSL2 (Linux)

En Windows no corres contenedores Linux directamente sobre CMD o PowerShell; usas **WSL2** (*Windows Subsystem for Linux 2*), que es un Linux real (`Oracle Linux 9.5`) corriendo dentro de tu Windows.

- **Regla #1:** Todos los comandos del curso (`docker`, `kubectl`, `git`, `trivy`) se escriben en la **terminal de Oracle Linux 9.5**, **NO** en PowerShell ni CMD (PowerShell solo se usó al principio para instalar WSL).
- **Regla #2 (`cd ~`):** Al abrir WSL, a veces caes en `/mnt/c/Windows/System32` o `/mnt/c/Users/...`. **Siempre** muévete primero a tu carpeta personal de Linux (`~`):

```bash
cd ~          # Te lleva a /home/tu-usuario
pwd           # "Print Working Directory": muestra en qué carpeta estás
```

> **¿Por qué importa esto?** Dentro de `/home/tu-usuario` Linux es rápido y los permisos funcionan bien; dentro de `/mnt/c/...` (disco de Windows) todo va lento y comandos como `git clone` o volúmenes de Docker suelen fallar con `Permission denied`.

---

## 2. Los 12 comandos y símbolos de Linux que verás todos los días

No necesitas memorizar Linux completo. Solo necesitas reconocer estas piezas cuando aparezcan en clase:

### Navegación y archivos
| Comando | Qué hace en español | Ejemplo |
| --- | --- | --- |
| `pwd` | Muestra tu ruta actual | `pwd` |
| `cd <carpeta>` | Cambia de carpeta (`cd ..` sube un nivel, `cd ~` va a tu inicio) | `cd ~/curso-docker-k8s` |
| `ls` / `ls -la` | Lista archivos (`-l` muestra permisos y tamaño, `-a` incluye ocultos como `.env`) | `ls -la practicas/01-docker/` |
| `cat <archivo>` | Imprime todo el archivo en pantalla | `cat practicas/01-docker/Dockerfile.seguro` |
| `less <archivo>` | Muestra archivo largo página por página (salir presionando **`q`**) | `less practicas/00-entorno/crear-cluster.sh` |
| `mkdir -p <ruta>` | Crea una carpeta (y subcarpetas si faltan, sin fallar si ya existe) | `mkdir -p /tmp/salida` |
| `rm -f` / `rm -rf` | Borra archivos o carpetas (¡cuidado con `rm -rf`, no va a la papelera!) | `rm -f prueba.txt` |

### Permisos, sistema y búsqueda
| Comando / Símbolo | Qué significa | Ejemplo |
| --- | --- | --- |
| `sudo` | Ejecuta el comando con permisos de administrador (`root`) | `sudo systemctl start docker` |
| `grep <texto>` | Filtra líneas que contienen una palabra | `docker images \| grep demo` |
| `head -n 10` / `tail -n 10` | Muestra solo las primeras 10 o las últimas 10 líneas | `docker logs api \| tail -20` |
| `echo $?` | Muestra si el comando anterior salió bien (`0`) o falló (cualquier número `!= 0`) | `echo $?` |

### Los 4 símbolos que más confunden al principio
1. **`|` (pipe / tubería):** Toma la salida del comando de la izquierda y se la entrega al de la derecha.
   - `docker ps | grep api` → lista contenedores y filtra solo los que dicen `api`.
2. **`>` y `>>` (redirección):** Guarda la salida en un archivo (`>` sobrescribe; `>>` agrega al final).
   - `echo "hola" > nota.txt`
3. **`2>/dev/null`:** Silencia los mensajes de error en pantalla (*"si falla este chequeo, no me llenes la terminal de texto rojo"*).
4. **`&&`:** Ejecuta el segundo comando **solo si el primero terminó bien** (`exit 0`).
   - `cd ~ && pwd`

### Variables de entorno y `$(...)`
- Una **variable** guarda texto para reutilizarlo: `NOMBRE="demo"` y luego se lee con `$NOMBRE`.
- **`$USER`** es una variable automática con tu nombre de usuario actual.
- **`$(comando)`** ejecuta lo que está adentro y pega su resultado en el texto. Por ejemplo: `echo "IP del clúster: $(minikube ip -p mi-cluster)"` inserta la IP real directamente dentro del mensaje.

### ¿Qué es `systemd`, `PID 1`, un `socket` y un `enlace simbólico`?
- **`PID 1`:** Todo programa en ejecución en Linux tiene un número llamado **PID** (*Process ID*). El proceso **`PID 1`** es el "jefe raíz". En tu WSL2 debe ser `systemd` (arranca servicios como Docker). Dentro de un contenedor, el `PID 1` es tu propia aplicación.
- **Socket Unix (`/var/run/docker.sock`):** Es como un enchufe local en forma de archivo por donde el comando `docker` le habla al servicio `dockerd`. No es una carpeta ni un texto normal; si ves permisos `srw-rw---- root docker`, la `s` significa *socket*.
- **Enlace simbólico (`ln -s`):** Es un acceso directo en Linux. Si un script busca `python` y Oracle Linux solo trae `python3`, `sudo ln -s /usr/bin/python3 /usr/local/bin/python` crea un acceso directo para que ambos funcionen igual.

---

## 3. Redes y Web en 5 minutos (`IP`, `localhost`, `0.0.0.0`, `Puertos` y `DNS`)

La mitad de los errores en Docker y Kubernetes no son de contenedores, sino de red. Grábate estas 4 ideas:

1. **IP vs. DNS:**
   - La **IP** es el número telefónico de una máquina o contenedor (ej. `172.17.0.2`).
   - El **DNS** es la agenda de contactos: te permite llamar por nombre (`http://api:8000`) en vez de memorizar IPs que cambian todo el tiempo.
2. **`localhost` (`127.0.0.1`) vs. `0.0.0.0` (¡EL ERROR #1 DEL CURSO!):**
   - **`127.0.0.1` (`localhost`):** Significa **"solo yo mismo"**.
     - *Trampa clásica:* Si tu app Python dentro de un contenedor escucha en `127.0.0.1:8000`, **nadie desde fuera del contenedor podrá entrar**, porque `127.0.0.1` dentro del contenedor es privado del contenedor, no de tu Windows.
   - **`0.0.0.0`:** Significa **"escucha en todas las tarjetas de red"**.
     - Por eso en el `Dockerfile` verás `gunicorn -b 0.0.0.0:8000`: para aceptar peticiones que llegan desde fuera del contenedor.
3. **Puertos (`-p HOST:CONTENEDOR`):**
   - Una computadora puede tener miles de programas hablando por red al mismo tiempo; el **puerto** es el "número de extensión" (ej. `80` web, `5432` Postgres, `8000` API).
   - En Docker escribes `-p PUERTO_TU_PC:PUERTO_DENTRO_CONTENEDOR`, ej. `-p 18080:8000`:
     - Tú entras en tu navegador a `http://localhost:18080`.
     - Docker redirige ese tráfico al puerto `8000` donde escucha tu app adentro.
4. **Probar servicios desde terminal con `curl`:**
   - `curl http://localhost:18080/healthz` hace una petición HTTP y muestra la respuesta.
   - `curl -I http://localhost:18080` muestra solo los encabezados (`HTTP/1.1 200 OK`).

---

## 4. YAML y JSON sin morir por un espacio

Docker Compose y Kubernetes se configuran con archivos **YAML** (`.yaml` o `.yml`).

### Las 3 reglas de oro de YAML
1. **La indentación es con ESPACIOS (normalmente 2 espacios), NUNCA con `Tab`.** Un solo espacio de más o de menos rompe todo el archivo.
2. **`clave: valor` lleva un espacio después de los dos puntos `:`** (`replicas: 2`, NO `replicas:2`).
3. **El guion `- ` indica un elemento de una lista.**

```yaml
# Ejemplo válido:
services:              # Mapa / diccionario (tiene hijos indentados)
  api:
    image: python:3.12-alpine
    ports:             # Lista (cada renglón inicia con "- ")
      - "18080:8000"
```

---

## 5. Git Esencial para DevOps (Los 7 Comandos que Usarás en `S1–S12`)

En este curso **todo vive en Git** (desde tu `Dockerfile` hasta GitOps en S11). Si nunca has usado Git, estos 7 comandos cubren el 95% de lo que harás:

| Comando | Qué hace en español simple | Cuándo lo usas |
| --- | --- | --- |
| `git clone <url>` | Descarga una copia completa de un repositorio remoto en tu carpeta actual. | Al empezar (`cd ~ && git clone ...`). |
| `git status -s` | Muestra qué archivos editaste o dejaste sin rastrear (`??`). | **SIEMPRE** antes de hacer `git add` (evita subir `secret.yaml` o `.env` por error!). |
| `git checkout -b <rama>` | Crea una rama nueva para trabajar sin romper `main`. | Antes de subir cambios a un pipeline CI/CD (S10). |
| `git add <archivo>` | Prepara archivos específicos para guardar una foto (*commit*). | Mejor elegir archivos puntuales que abusar de `git add .`. |
| `git commit -m "mensaje"` | Guarda la foto en tu historial local con una descripción clara. | Cada cambio lógico completo. |
| `git push -u origin <rama>` | Sube tus commits al servidor (GitHub / GitLab). | Si pide clave por HTTPS, usa **Personal Access Token (PAT)**, no tu contraseña web. |
| `git revert HEAD --no-edit` | Crea un commit nuevo que **deshace** exactamente el último cambio sin borrar historial. | Rollback seguro en GitOps (S11). |

> **Regla de oro con `.gitignore`:** Crea siempre un archivo `.gitignore` listando `.env`, `secret.yaml`, `*.pem` y `*.key` para que Git nunca te deje filtrar credenciales a un repositorio.

---

## 6. Python del host vs. Python del contenedor (duda clásica)

En tu sistema Linux puedes tener instalado `python3` versión `3.9` o `3.11`, mientras que en el `Dockerfile` verás `FROM python:3.12-alpine`.
- **No hay error ni conflicto:** el Python del host corre tus utilidades locales; el Python `3.12` vive **aislado dentro de la imagen del contenedor**. Cada uno vive en su propio mundo.

---

## 7. Mini-Lab de Comprobación (10 minutos antes de la Sesión 1)

Ejecuta esto en tu terminal de **Oracle Linux 9.5** y verifica que todo responde como se espera:

```bash
# 1. Confirmar que estás en Linux dentro de tu carpeta personal
cd ~ && pwd
# Esperado: /home/<tu-usuario> (NO /mnt/c/...)

# 2. Confirmar que systemd es PID 1
ps -p 1 -o comm=
# Esperado: systemd

# 3. Confirmar que Docker responde tanto Client como Server (sin sudo)
docker version
# Si dice "permission denied", ejecuta: sudo usermod -aG docker $USER
# Luego CIERRA la terminal de WSL y ábrela de nuevo.

# 4. Probar pipes, variables y código de salida
echo "Prueba exitosa en $(hostname)" | grep -i "exitosa"
echo "Código de salida: $?"
# Esperado: Código de salida: 0
```

### Checklist antes de pasar a S1
- [ ] Sé abrir mi terminal Linux (WSL2) y ubicarme con `cd ~ && pwd`.
- [ ] Entiendo qué hace `|`, `sudo`, `echo $?`, `git status -s` y la diferencia entre `127.0.0.1` y `0.0.0.0`.
- [ ] Comprendo que en `-p A:B`, `A` es el puerto de mi PC y `B` el puerto real dentro del contenedor.
- [ ] `bash practicas/00-entorno/verificar-entorno.sh` confirma Docker `Client` y `Server` activos sin `sudo`.
