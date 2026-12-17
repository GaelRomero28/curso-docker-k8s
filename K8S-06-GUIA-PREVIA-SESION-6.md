# K8s 06 — ConfigMaps, Secrets, `kubeseal` y Rotación (Sesión 6 Real · Análisis y Guía Pulida)

> **Para qué sirve esta guía:** Alinea tu curso exactamente con la **Sesión 6 real** (*ConfigMaps, Secrets y gestión de configuración*) y deja claro tanto **qué viste hoy en clase** como **qué huecos debes rellenar cuando tú impartas este tema**.

![Sesión 6: ConfigMaps, Secrets, kubeseal y Rotación](./assets/09-sesion-6-config-secrets-kubeseal.jpg)

---

## 1. Mapa Actualizado de Sesiones (Dónde vas hoy)

- **S1–S3:** Docker, Multi-stage, `trivy`, redes, volúmenes, `Compose` y `kompose`.
- **S4:** Arquitectura Control Plane/Workers, `etcd`, experimento `scheduler`, `kubectl` y debug en 3 capas.
- **S5:** `Namespaces`, `ResourceQuota`, `LimitRange`, `PDB`, `PSS restricted` y Workloads (`StatefulSet`, `DaemonSet`, `Job/CronJob`).
- **✅ S6 (Esta sesión):** **`ConfigMap`, `Secret` (`base64` ≠ cifrado), inyección `env` vs archivo (`0444` en `tmpfs`), `Sealed Secrets` (`kubeseal`) y rotación (`kubectl rollout restart`).**
- **🎯 S7 (Siguiente sesión):** **`Rollbacks` / despliegues reversibles, `Ingress` (+ `MetalLB` / `TLS`) y almacenamiento persistente (`PV`/`PVC`/`Longhorn`).** *(Ya tienes tu guía previa en [`K8S-07-GUIA-PREVIA-SESION-7.md`](./K8S-07-GUIA-PREVIA-SESION-7.md)).*

---

## 2. Auditoría Rápida: Qué estuvo muy bien en S6 y qué 5 huecos debes cubrir al enseñar

A diferencia de `S4` y `S5`, esta sesión tiene un hilo lógico excelente (`ConfigMap` → `Secret` con ojos de atacante → `env` vs volumen → `kubeseal` → rotación). Sin embargo, para alguien que aprende desde cero (y para que no te agarren en curva como instructor), **hay 5 cosas que faltó explicar con contexto**:

1. **Precisión sobre `kubectl describe` vs `printenv`:**
   - Un **`ConfigMap`** muestra su texto en claro al correr `kubectl describe configmap`.
   - Un **`Secret`** inyectado como variable de entorno **NO** muestra el valor en `kubectl describe pod` (sale `<set to the key 'DB_PASS' in secret ...>`), **pero SÍ queda expuesto dentro del contenedor** (`printenv`), en procesos hijos o en volcados de error si tu app falla.
2. **Por qué montar como archivo (`0444`) vive en RAM (`tmpfs`) y cómo se comporta al actualizar:**
   - `0444` significa **solo lectura para dueño, grupo y otros** (nadie dentro del contenedor puede sobreescribirlo).
   - Kubernetes monta los `Secrets` en **`tmpfs` (memoria RAM)**, nunca en disco físico del nodo Worker: si el Pod muere, desaparece de memoria.
   - **Dato clave de operación:** Si actualizas un `ConfigMap` o `Secret` montado como **volumen** (sin `subPath`), `kubelet` sincroniza el archivo en ~60 s sin reiniciar el Pod *(aunque tu app solo lo verá si sabe releer archivos)*. En cambio, las **variables de entorno (`env`) jamás cambian en un Pod vivo**: siempre obligan a reiniciar (`rollout restart`).
3. **Qué es realmente el controlador de `SealedSecrets` (por qué `kubeseal` no es magia):**
   - Si aparece `no matches for kind "SealedSecret"` es porque Kubernetes nativo no conoce ese objeto. Se instala un **CRD (*CustomResourceDefinition*)** + un **Controlador** (usando `helm` o YAML) dentro del clúster.
   - **Cómo funciona el cifrado asimétrico:** El controlador guarda una **llave privada** dentro del clúster. Tu CLI `kubeseal` descarga la **llave pública**, cifra el YAML en tu laptop y produce un `SealedSecret` seguro para Git. Cuando aplicas ese YAML, el controlador lo descifra y crea el `Secret` normal en tu namespace.
4. **Cuidado con nombres inconsistentes al rotar secretos:**
   - En guías rápidas a veces aplican `secret.yaml` con un nombre (ej. `demo-secreto`) y luego en el paso de rotación crean otro nombre (`db-cred` con clave `password`). Si el `Deployment` no apunta exactamente a **ese mismo nombre de Secret y esa misma clave**, tras `kubectl rollout restart` el `printenv` seguirá mostrando el valor viejo.
5. **Qué NO debe vivir ni en `ConfigMap` ni en `Secret` (respuesta a la tarea de inventario):**
   - Secretos dinámicos con rotación automática cada hora/día, llaves maestras compartidas entre decenas de clústeres, tokens con auditoría estricta de quién lo leyó y cuándo: esos viven en un **gestor externo** (HashiCorp **Vault**, **AWS Secrets Manager**, **Azure Key Vault**) sincronizados hacia Kubernetes con **External Secrets Operator**.

---

## 3. Guía Comparativa Para Tu Clase

### A. ¿Qué herramienta uso para cada dato?

| Tipo de dato | Ejemplo real | Dónde guardarlo | ¿Seguro subirlo tal cual a Git? |
| --- | --- | --- | --- |
| **Ajuste normal por ambiente** | `LOG_LEVEL=debug`, `DB_HOST=postgres` | **`ConfigMap`** | ✅ Sí |
| **Credencial local / laboratorio** | `DB_PASS` en pruebas | **`Secret`** (`Base64`, **NO cifrado**) | ❌ **JAMÁS** |
| **Credencial declarativa en GitOps** | `DB_PASS` en repo Git del equipo | **`SealedSecret` (`kubeseal`)** | ✅ Sí (cifrado con llave pública del clúster) |
| **Credencial crítica / rotativa en prod** | Claves bancarias, API keys con auditoría | **Vault / AWS Secrets Manager + ESO** | ✅ Solo referencias externas, nunca el valor |

### B. ¿Cómo lo inyecto dentro del Pod (`env` vs Volumen)?

| Criterio | Variables de Entorno (`envFrom` / `valueFrom`) | Volumen Montado (`volumeMounts` → `/etc/secrets`) |
| --- | --- | --- |
| **Facilidad en la app** | Muy fácil (`os.getenv("DB_PASS")`). | La app debe leer un archivo (`/etc/secrets/DB_PASS`). |
| **Exposición accidental** | Visible con `printenv`, en debuggers o crash dumps. | Fuera de `printenv`; vive en RAM (`tmpfs`) con permisos `0444`. |
| **Mejor uso** | Variables de `ConfigMap` y apps simples 12-Factor. | Certificados TLS, llaves SSH/JSON de nube y credenciales críticas. |
| **Al cambiar el Secret** | **No se actualiza solo** hasta `kubectl rollout restart`. | `kubelet` actualiza el archivo en ~60 s *(si no usaste `subPath`)*. |

---

## 4. Laboratorio Paso a Paso Corregido (Compatible con `PSS restricted`)

Usa las plantillas listas en [`./practicas/02-kubernetes/`](./practicas/02-kubernetes/) dentro del namespace `demo-dev`:

### Paso 1: Crear `ConfigMap` y verificar que es texto claro
```bash
kubectl apply -f practicas/02-kubernetes/00-namespaces-cuotas.yaml
kubectl apply -f practicas/02-kubernetes/04-configmap-secret.yaml
kubectl get cm -n demo-dev
kubectl describe configmap demo-config -n demo-dev
```

### Paso 2: Ver el `Secret` con ojos de atacante (`Base64` ≠ cifrado)
```bash
kubectl get secret demo-secreto -n demo-dev -o yaml | grep DB_PASS
# Copia el valor codificado en Base64 y decodifícalo en 1 segundo:
kubectl get secret demo-secreto -n demo-dev -o jsonpath='{.data.DB_PASS}' | base64 -d; echo
```
- **Lección grabada en clase:** Cualquiera con permiso de lectura (`get secrets`) en el namespace puede ver la contraseña al instante. La seguridad real depende de **RBAC** + cifrado de **`etcd`**.

### Paso 3 y 4: Comparar inyección por `env` (`printenv`) vs archivo (`0444` en `/etc/secrets`)
Despliega [`09-s6-env-y-volumen.yaml`](./practicas/02-kubernetes/09-s6-env-y-volumen.yaml) (compatible con `PSS restricted` y `ResourceQuota`):
```bash
kubectl apply -f practicas/02-kubernetes/09-s6-env-y-volumen.yaml

# Paso 3: Ver que ConfigMap (APP_ENV, LOG_LEVEL) SÍ aparece en printenv, pero DB_PASS NO se mezcló en env:
kubectl exec deploy/demo-s6-app -n demo-dev -- printenv | grep -E 'APP_ENV|LOG_LEVEL|DB_PASS' || true

# Paso 4: Ver que el Secret montado como volumen SÍ vive en /etc/secrets con permisos de solo lectura:
kubectl exec deploy/demo-s6-app -n demo-dev -- ls -la /etc/secrets/
kubectl exec deploy/demo-s6-app -n demo-dev -- cat /etc/secrets/DB_PASS; echo
```

### Paso 5: Cifrar con `kubeseal` para poder subirlo a Git
```bash
# 1. Tomar el Secret y cifrarlo con la llave pública del controlador del clúster:
kubectl get secret demo-secreto -n demo-dev -o yaml | kubeseal --format yaml > /tmp/mi-sealedsecret.yaml
head -20 /tmp/mi-sealedsecret.yaml   # Verás encryptedData ilegible

# 2. Aplicarlo (el controlador lo descifra y recrea demo-secreto adentro del clúster):
kubectl apply -f /tmp/mi-sealedsecret.yaml
```
- *Si aparece `no matches for kind "SealedSecret"`:* falta instalar el controlador de Bitnami Sealed Secrets en el clúster (`controller.yaml` en `kube-system` o vía Helm).

#### Tropiezos reales de S6 en clase (y cómo resolverlos al instante)
1. **`kubeseal` con archivo `PLACEHOLDER`, `DATA: 0` o salida vacía:**
   - **Orden estricto:** 1) Verifica que el pod controlador en `kube-system` esté `1/1 Running` → 2) descarga el certificado público (`kubeseal --fetch-cert --controller-namespace kube-system > pub-cert.pem`) → 3) genera `secret.yaml` con `--dry-run=client` → 4) sella **siempre encadenando con `&&`** (`kubeseal --cert pub-cert.pem --format yaml < secret.yaml > mi-sealedsecret.yaml && rm secret.yaml`). Si falla sin `&&`, el operador `>` deja el archivo destino en 0 bytes y podrías borrar el origen!
   - **Si el `Secret` quedó en `DATA: 0` o al reaplicar sale `unchanged`:** `SealedSecrets` no sobrescribe un `Secret` viejo ajeno, y si solo borras el `Secret` pero dejas vivo el `SealedSecret`, el controlador no reintenta. **Solución:** borra el `SealedSecret` completo (`kubectl delete sealedsecret <nombre> -n <ns>`) y vuelve a aplicar.
2. **Por qué `printenv` no mostraba nada al aplicar el archivo de volúmenes:**
   - Montar ConfigMap/Secret con `volumeMounts` (`/etc/config`, `/etc/secrets`) existe **justamente para que NO aparezcan en `printenv`**. Si tu Deployment usa archivos montados, valida con `cat /etc/secrets/DB_PASS`; si usa `envFrom`, valida con `printenv`.
3. **`ImagePullBackOff` en imagen local de `minikube` y por qué tarda hasta 5 minutos:**
   - `minikube` con 3 nodos tiene su runtime interno aislado del Docker de tu host: debes cargar imágenes locales con `minikube image load <imagen:tag> -p mi-cluster` (siempre usando tag fijo, **nunca `:latest`**).
   - Como el reloj de reintento (`BackOff`) crece exponencialmente (`10s → 20s → 40s → 80s → 160s → 300s`), tras cargar la imagen borra el Pod atorado o corre `kubectl rollout restart` para reiniciar el reloj a `0s` y que levante en segundos.
4. **Error `dial tcp ...:10250: connect: connection refused` en `kubectl exec` (tras suspender WSL2):**
   - El puerto `10250` pertenece al `kubelet` de ese Worker. Al suspender o reiniciar WSL2, un nodo puede pasar a `NotReady`, dejando Pods congelados en `Terminating`.
   - **Solución:** reinicia el `kubelet` dentro del nodo afectado (`minikube ssh -p mi-cluster -n <nombre-nodo> -- 'sudo systemctl restart kubelet'`) y ejecuta `exec` apuntando al Deployment vivo (`kubectl exec deploy/<nombre> ...`) en vez de un Pod viejo en `Terminating`.

### Paso 6: Rotación de secreto sin perder servicio (`rollout restart`)
Demostración exacta usando **el mismo Secret `demo-secreto`** y la **misma llave `DB_PASS`**:
```bash
# 1. Actualizar el Secret de forma idempotente (sin cambiar de nombre!)
kubectl create secret generic demo-secreto \
  --from-literal=DB_USER=appuser \
  --from-literal=DB_PASS=ClaveRotada2026 \
  -n demo-dev --dry-run=client -o yaml | kubectl apply -f -

# 2. Si tu app usa envFrom, un Pod viejo NO cambia hasta reiniciar:
kubectl rollout restart deploy/demo-s6-app -n demo-dev
kubectl rollout status deploy/demo-s6-app -n demo-dev

# 3. Confirmar el nuevo valor en el Pod nuevo:
kubectl exec deploy/demo-s6-app -n demo-dev -- cat /etc/secrets/DB_PASS; echo
```

---

## 5. Prueba de Fuego (5 Preguntas de S6 para Validar Dominio)

1. ¿Por qué `kubectl get secret ... -o jsonpath='...' | base64 -d` muestra tu contraseña si Kubernetes dice que es un `Secret`?
2. ¿Qué diferencia práctica existe entre inyectar un `Secret` como variable de entorno (`env`) vs montarlo como archivo (`volumeMounts`)?
3. Si cambias el valor de un `ConfigMap` o `Secret` en el clúster, ¿por qué tu aplicación que usa variables de entorno sigue viendo el valor viejo?
4. ¿Cómo logra `kubeseal` que puedas subir un archivo con contraseñas a un repositorio público o corporativo de Git sin filtrarlas?
5. ¿Qué tipo de credenciales **no** deberían vivir ni siquiera en un `Secret` simple de Kubernetes?

<details>
<summary>Ver respuestas modelo listas para explicar en clase</summary>

1. Porque **Base64 no es cifrado**, es solo una codificación de texto. Un `Secret` protege el dato mediante control de acceso (**RBAC**) y cifrado en reposo de **`etcd`**, no por el Base64.
2. En `env`, cualquier `printenv` o volcado de entorno expone la clave y nunca se actualiza en caliente. Como volumen, no aparece en `printenv`, vive en RAM (`tmpfs`) con permisos `0444` y `kubelet` puede refrescar el archivo tras ~60 s.
3. Porque Linux entrega las variables de entorno al proceso únicamente cuando arranca (`PID 1`). Debes recrear los Pods con `kubectl rollout restart deploy/<nombre>`.
4. Usando criptografía asimétrica: `kubeseal` cifra el contenido en tu PC con la **llave pública** del controlador. Nadie en Git puede leerlo; solo el controlador dentro del clúster tiene la **llave privada** para descifrarlo y generar el `Secret` real.
5. Secretos que exigen rotación automática periódica, auditoría por acceso o acceso dinámico (como credenciales temporales de base de datos o llaves maestras); esos van en gestores externos (**Vault**, **AWS Secrets Manager**, **Azure Key Vault**).

</details>
