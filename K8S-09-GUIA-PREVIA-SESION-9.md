# K8s 09 — Guía Previa para Tu Sesión 9 (`RBAC`, Auditoría Forense, `Kyverno` Admission y `cosign`)

> **Para qué sirve esta guía:** Llegar a la **Sesión 9** (*Seguridad del clúster: RBAC, auditoría, estándares y admission*) con el mapa mental clarísimo para no perderte ni trabarte con los webhooks o certificados. Como viste al cierre de S8 (avisos de `PSS`, el webhook de KEDA y permisos entre namespaces), aquí es donde **aseguras el clúster en serio**.

![Sesión 9: RBAC, Auditoría, Kyverno y verifyImages](./assets/14-sesion-9-seguridad-rbac-kyverno-cosign.jpg)

---

## 1. Los 4 Pilares de S9 en Español Simple

```mermaid
flowchart LR
    U["Usuario / ServiceAccount<br/>(¿Quién eres?)"] -->|"1. RBAC: Role + RoleBinding"| API["kube-apiserver (:6443)"]
    API -->|"2. Auditoría: graba JSON"| LOG[("audit.log<br/>(Huella forense)")]
    API -->|"3. Admission: PodSecurity + Kyverno"| KYV{"¿Cumple reglas y<br/>4. verifyImages (cosign)?"}
    KYV -->|"NO (Enforce)"| DENY["denied the request ❌"]
    KYV -->|"SÍ"| ETCD[("Se guarda en etcd ✅")]
```

### Pilar 1 — `RBAC` (Mínimo privilegio real)
En un edificio corporativo, **RBAC** responde 3 preguntas exactas:
1. **¿QUIÉN eres?** → Un humano o una app (**`ServiceAccount`**, abreviado `SA`: es el "gafete" de tu Pod, ej. `system:serviceaccount:demo-dev:demo-sa`).
2. **¿QUÉ puedes hacer y SOBRE QUÉ?** → Un **`Role`** (en **1 Namespace**) o **`ClusterRole`** (en **todo el clúster**): lista los recursos (`configmaps`, `pods`) y verbos exactos (`get`, `list`, `watch`). **Regla de oro:** nunca pongas `*` ni `cluster-admin` *"por si acaso"*.
3. **¿DÓNDE aplicas el gafete?** → Un **`RoleBinding`** (o `ClusterRoleBinding`) une el `ServiceAccount` con su `Role`.

**Comprobación instantánea con `kubectl auth can-i`:**
```bash
# Prueba nuestra plantilla lista en practicas/02-kubernetes/13-rbac-kyverno-ejemplo.yaml:
kubectl apply -f practicas/02-kubernetes/13-rbac-kyverno-ejemplo.yaml

# 1. La app SÍ puede leer ConfigMaps en su namespace (yes):
kubectl auth can-i get configmaps --as=system:serviceaccount:demo-dev:demo-sa -n demo-dev

# 2. La app NO puede borrar Deployments (no):
kubectl auth can-i delete deployments --as=system:serviceaccount:demo-dev:demo-sa -n demo-dev

# 3. Un usuario anónimo JAMÁS debe leer Secretos (debe responder "no"):
kubectl auth can-i get secrets --as=system:anonymous -n demo-dev
```

---

### Pilar 2 — Auditoría Forense (`audit.log`)
Si alguien borra un `Deployment` o consulta `Secrets` a las 3 a.m., `kubectl get events` no te dice *quién* fue. Para eso sirve el **Audit Log** del `kube-apiserver`, que escribe eventos JSON con `user`, `verb`, `resource`, `requestURI` y `responseStatus`.

> **⚠️ Aviso preventivo antes del Paso 3 en `minikube`:**  
> - El archivo `/var/log/kubernetes/audit/audit.log` vive dentro del **nodo Control Plane** (por defecto `minikube ssh -p mi-cluster` entra ahí; si entras a un Worker con `-n ...m02` no estará).  
> - **Ojo:** Si creaste un clúster estándar de `minikube` sin las banderas `--extra-config=apiserver.audit-log-path=...` y `--audit-policy-file=...`, ese archivo **no existirá** hasta habilitarlo en el arranque o en la configuración del `kube-apiserver`. En el sandbox del curso ya suele venir preconfigurado; si no aparece en la ruta esperada, búscalo dentro del Control Plane con `sudo find /var/log -name "audit*" 2>/dev/null`.

---

### Pilar 3 — `Admission Control` con `Kyverno` (`Validate` vs `Mutate`, `Audit` vs `Enforce`)
Mientras que `RBAC` revisa *"¿tienes permiso de presentar este papel?"*, un **Admission Controller** revisa **qué dice el contenido del YAML** justo antes de guardarlo en `etcd`.

- Ya conociste **Pod Security Standards (`PSS`)** en `S5` (vía etiquetas del Namespace) y viste el webhook de KEDA rechazar en `S8`.
- **`Kyverno`** te permite escribir políticas empresariales en YAML (`ClusterPolicy`) sin programar código:
  - **`Validate`:** rechaza o audita si el YAML incumple (prohibir `:latest`, prohibir `root`, exigir `requests`/`limits`).
  - **`Mutate`:** modifica el YAML automáticamente al entrar (ej. inyectar una etiqueta corporativa si falta).
  - **Diferencia vital — `Audit` vs `Enforce`:**
    - `validationFailureAction: Audit` → **deja entrar** el Pod y solo anota un reporte de incumplimiento.
    - `validationFailureAction: Enforce` → **bloquea en la puerta** devolviendo `denied the request` antes de crear el objeto.

> **3 Tropiezos clásicos con Kyverno para no atorarte en clase:**  
> 1. **`webhook timeout` tras instalar Kyverno:** espera a que TODOS los Pods en `kube-system`/`kyverno` estén `1/1 Running` y `Ready` antes de lanzar `kubectl apply`. Si tu WSL2 anda corto de descriptores, recuerda subir `fs.inotify`.  
> 2. **Si un manifiesto "malo" sí pasa sin error:** revisa si la `ClusterPolicy` está en `Audit` en lugar de `Enforce`, o si el Namespace tiene una excepción.  
> 3. **`PodSecurity` vs `Kyverno`:** si tu namespace ya tiene `PSS enforce=restricted` (`S5`), un Pod con `runAsUser: 0` puede ser rechazado primero por `PodSecurity "restricted"` antes que por el webhook de Kyverno; ambos bloquean la entrada, pero lee qué componente firmó el rechazo.

---

### Pilar 4 — Imágenes Firmadas (`cosign` + `verifyImages` → Puente a `S10`)
Incluso si prohíbes `:latest` y `root`, ¿cómo sabes que la imagen `mi-api:1.0.0` realmente la compiló tu pipeline y nadie la alteró en el registro?
- **Ciclo completo `S10` + `S9`:**
  1. En **Sesión 10 (CI/CD)**, el pipeline construye la imagen, la escanea con `trivy`, genera el **SBOM**, y la firma con **`cosign sign`** usando su **llave privada**.
  2. En **Sesión 9**, la política **`verifyImages`** de Kyverno en el clúster verifica la firma con la **llave pública** del laboratorio antes de permitir correr el Pod.
- **Tip de comando `cosign` en sandbox local:** cuando firmas con llaves locales sin registro público Rekor, se verifica con `cosign verify --insecure-ignore-tlog --key <clave-publica> <imagen>:<tag-exacto>`. Si dice **`no matching signatures`**, revisa que estés apuntando al **tag exacto** firmado (no a otro) y con la llave pública correcta.

---

## 2. Plantilla de Referencia para Tu Asignación Asincrónica (5 Reglas → Kyverno)

La tarea asincrónica pide **5 reglas en lenguaje de negocio y su traducción a políticas Kyverno**. Aquí tienes un mapa claro para diseñar las tuyas sin batallar:

| # | Regla en lenguaje de negocio | Qué valida Kyverno (`ClusterPolicy`) | Por qué importa |
| --- | --- | --- | --- |
| **1** | *"Ningún servicio en producción usa versiones mutables (`:latest`)."* | `validate`: la imagen debe traer tag explícito y distinto de `:latest`. | Garantiza despliegues reproducibles y rollbacks confiables. |
| **2** | *"Ningún contenedor corre con privilegios de administrador (`root`)."* | `validate`: `runAsNonRoot: true`, `allowPrivilegeEscalation: false`. | Limita daños si un atacante logra escapar de la aplicación. |
| **3** | *"Toda aplicación debe declarar cuánto CPU y RAM necesita y su techo."* | `validate`: `resources.requests` y `limits` obligatorios en todo contenedor. | Evita que un Pod sin tope deje sin memoria a todo el Worker. |
| **4** | *"Todo despliegue debe identificar dueño y entorno para soporte/costos."* | `validate`: exigir etiquetas `metadata.labels.team` y `env`. | Facilita alertas, dashboards por equipo y auditoría interna. |
| **5** | *"Solo corren imágenes compiladas y firmadas por nuestro pipeline oficial."* | `verifyImages`: validar firma **`cosign`** contra llave pública + registro aprobado. | Bloquea imágenes piratas, manuales o manipuladas (*Supply Chain Security*). |

---

## 3. Plantilla Práctica y Checklist S9

- Plantilla `RBAC` + `ClusterPolicy` de referencia lista en [`practicas/02-kubernetes/13-rbac-kyverno-ejemplo.yaml`](./practicas/02-kubernetes/13-rbac-kyverno-ejemplo.yaml).
- [ ] Demostrado mínimo privilegio con `kubectl auth can-i`: **`yes`** en lectura permitida, **`no`** en borrado y **`no`** para `system:anonymous`.
- [ ] Ubicado tu propio rastro JSON (`user`, `verb`, `resource`, `responseStatus`) en el `audit.log` del Control Plane.
- [ ] Instalado `Kyverno` (`Ready`), aplicadas las 3 políticas en modo `Enforce` y comprobados los 3 rechazos (`denied the request`).
- [ ] Validada la verificación de imagen con `cosign verify` + política `verifyImages` conectando S9 con el pipeline de S10.
