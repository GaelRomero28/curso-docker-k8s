# K8s 10 — Sesión 10: CI/CD Seguro (`Trivy Gate`, `Secretos`, `SBOM` con `Syft` y Firma con `cosign`)

> **La regla de oro de Sesión 10 (y el puente directo desde S09):**  
> En producción **nadie construye ni sube imágenes a mano desde su laptop**. El pipeline es la **cadena de custodia** del software: mismo commit → mismo build → mismas pruebas → mismos candados de seguridad → lista exacta de ingredientes (**SBOM**) → **firma criptográfica (`cosign`)** que luego tu clúster verifica con Kyverno (`S09`).

![Sesión 10: CI/CD Seguro con Pipeline, Trivy, SBOM y Cosign](./assets/15-sesion-10-cicd-trivy-sbom-cosign.jpg)

---

## 0. Qué construye y protege tu Pipeline (Flujo de 8 etapas)

```mermaid
flowchart LR
    PUSH["git push"] --> BUILD["1. build<br/>(imagen + push registry)"]
    BUILD --> TEST["2. unit_tests (pytest)<br/>+ quality"]
    TEST --> SEC["3. security<br/>iac_scan + gate_imagen (Trivy)<br/>+ gate de secretos"]
    SEC --> SC["4. supplychain<br/>sbom (Syft CycloneDX)<br/>+ sign_image (cosign)"]
    SC --> DEP["5. deploy_lab<br/>(manual en main)"]
    DEP --> OBS["6. post_deploy<br/>observabilidad"]
```

---

## 1. En español simple: ¿por qué existe cada candado del Pipeline?

| Etapa / Job | Qué herramienta usa | Qué demuestra o bloquea | Regla práctica de ingeniería |
| --- | --- | --- | --- |
| **`build` + `unit_tests`** | `docker build` + `pytest` / linter | Compila exactamente lo que está en Git y valida la lógica antes de empacar. | Jamás saltes tests para "subir rápido": solo mueves bugs más adelante. |
| **`iac_scan`** | `trivy config --severity HIGH,CRITICAL .` | Escanea `Dockerfile`, `compose` y manifiestos K8s buscando contenedores `root`, puertos inseguros o falta de límites. | Encuentra errores de configuración **antes** de que lleguen a `PSS restricted` o `Kyverno`. |
| **`gate_imagen` (Gate duro)** | `trivy image --exit-code 1 --severity HIGH,CRITICAL --ignore-unfixed` | Analiza el sistema base y librerías dentro de tu imagen. Con **`--exit-code 1`**, si hay CVEs remediables detiene el pipeline **en rojo**. | **Regla de oro:** Si sale rojo, actualizas la imagen base o librerías; **JAMÁS** relajes `--exit-code` ni ocultes vulnerabilidades críticas. |
| **`secretos_scan`** | `.secrets.baseline` / script detector / GitLab Secret Detection | Evita que subas contraseñas, tokens o llaves privadas al repositorio o al contenedor. | Debe llevar **`dependencies: []`** para analizar **solo el código fuente** (si hereda `imagen.tar` o reportes con hashes largos, dispara **falsos positivos**). |
| **`sbom` (Software Bill of Materials)** | `anchore/syft` (`-o cyclonedx-json` → **`sbom.cdx.json`**) | Genera el inventario completo de todos los paquetes SO y dependencias dentro de la imagen. | Cuando mañana salga un CVE crítico nuevo (como Log4Shell), revisas `sbom.cdx.json` en 10 segundos y sabes exactamente qué servicios lo traen sin recompilar nada. |
| **`sign_image`** | `cosign sign` (Sigstore) | Firma criptográficamente el digest de la imagen en el registry (par efímero en lab o KMS/llave protegida en prod). | Demuestra que la imagen salió de **tu pipeline** tras pasar los gates. Aquí conecta con **`verifyImages`** de la Sesión 9. |

---

## 2. Las 4 Trampas Reales de S10 (Antes de hacer `git push`)

1. **Olvidar archivos temporales locales antes de `git add .`:**  
   Si de sesiones anteriores (como S6 `kubeseal`) dejaste `secret.yaml` o `pub-cert.pem` sin rastrear en la raíz del repo y haces `git add .`, el job de secretos (`secretos_scan` / GitLab Secret Detection) **reprobará tu pipeline en rojo**. Revisa siempre `git status -s` antes de confirmar cambios.
2. **Confundir `dependencies: []` en el job de secretos:**  
   En GitLab CI, por defecto cada etapa descarga los *artifacts* de las etapas previas. Si `secretos_scan` descarga un `.tar` de imagen o reportes JSON previos llenos de hashes `sha256`, creerá que son contraseñas reales. Por eso el job de secretos lleva `dependencies: []`.
3. **Nombre real de artefactos y llaves en el lab vs. teoría:**  
   - En pipelines reales suele generarse **`sbom.cdx.json`** (formato **CycloneDX**, más estándar en auditoría que `sbom.json`).
   - En laboratorio sin bóveda KMS, el propio job `sign_image` suele crear un par de llaves efímero `cosign.key` / `cosign.pub` como artefacto de CI; en producción la llave privada vive en un gestor protegido (KMS, Vault o variable enmascarada protegida en `main`) y la pública en el clúster (`Kyverno verifyImages`).
4. **Error `python: No such file or directory` en scripts locales (Oracle Linux 9 / RHEL):**  
   Al correr `python3 scripts/gate_secretos.py`, si internamente un script llama al comando `"python"`, en OL9 falla hasta crear el enlace simbólico: `sudo ln -sf /usr/bin/python3 /usr/local/bin/python`.

---

## 3. Cómo probar todo en tu terminal ANTES de depender del Runner

Incluso antes de hacer `push` a GitLab (o para demostrar cada etapa en clase paso a paso), puedes validar exactamente los mismos controles en tu WSL2:

```bash
# 1. Revisar archivos sin rastrear (junto a .gitignore — NO subas secret.yaml)
git status -s

# 2. Gate de configuración IaC (equivalente a iac_scan en CI)
trivy config --severity HIGH,CRITICAL . --format table | head -n 40

# 3. Gate duro sobre tu imagen Docker local (equivalente a gate_imagen en CI)
trivy image --exit-code 1 --severity HIGH,CRITICAL --ignore-unfixed demo-segura:v1

# 4. Generar tu SBOM en formato CycloneDX usando Syft en contenedor efímero
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
  anchore/syft docker:demo-segura:v1 -o cyclonedx-json > /tmp/sbom.cdx.json
grep -iE 'alpine|python|flask' /tmp/sbom.cdx.json | head -n 10
```

> **Plantilla comentada lista para estudiar y adaptar:**  
> Revisa [`practicas/02-kubernetes/16-pipeline-ci-cd-ejemplo.yml`](./practicas/02-kubernetes/16-pipeline-ci-cd-ejemplo.yml) para ver paso a paso cómo quedan las 8 etapas, `dependencies: []`, el gate de Trivy, `sbom.cdx.json` y `cosign` listos para GitLab CI.

---

## 4. Checklist y Asignación Asíncrona (S10)

- [ ] Probar `git status -s`, `trivy config`, `trivy image --exit-code 1` y `syft` en local sin errores.
- [ ] Subir un commit limpio en rama propia a GitLab y ver el pipeline completar en verde desde `build` hasta `supplychain`.
- [ ] Provocar o revisar la evidencia de **Gate rojo vs. remediación** + inspeccionar el archivo **`sbom.cdx.json`** generado.
- [ ] Comprobar que la firma de **`cosign`** encaja con la política **`verifyImages`** vista en S09.
- [ ] **Asignación asíncrona:** Dibujar la **cadena de custodia del software** de tu área (`commit → build → producción`) marcando exactamente dónde faltan hoy escaneo, SBOM o firma criptográfica.
