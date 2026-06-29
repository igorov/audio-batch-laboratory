# 03 — Infraestructura GCP

Este paso crea todos los recursos de Google Cloud necesarios para el laboratorio usando el script `gcp_config/configure.sh`.

---

## ¿Qué crea el script?

El script `configure.sh` realiza las siguientes acciones de forma idempotente (si el recurso ya existe, lo omite):

| Paso | Acción |
|------|--------|
| 1 | Fija el proyecto GCP activo |
| 2 | Habilita las APIs requeridas |
| 3 | Crea el repositorio de Artifact Registry |
| 4 | Configura Docker para autenticarse con Artifact Registry |
| 5 | Crea el bucket GCS de audios con las carpetas `files/` y `processing/` |

### APIs habilitadas

- `run.googleapis.com` — Cloud Run
- `artifactregistry.googleapis.com` — Artifact Registry (imágenes Docker)
- `storage.googleapis.com` — Google Cloud Storage
- `generativelanguage.googleapis.com` — Gemini API
- `iam.googleapis.com` — IAM
- `cloudresourcemanager.googleapis.com` — Resource Manager

---

## Paso 1: Editar el script de configuración

Abre `gcp_config/configure.sh` y edita las variables al inicio del archivo:

```bash
# Línea 27 — tu Project ID de GCP
GCP_PROJECT="tu-project-id-aqui"

# Línea 28 — región donde desplegarás (recomendado: us-central1)
GCP_REGION="us-central1"

# Línea 31 — nombre del repositorio Docker (puedes dejarlo como está)
REPO_NAME="repo"

# Líneas 36-37 — nombres de los buckets GCS
# Los nombres deben ser globalmente únicos en GCP
# Por defecto usan el project ID como sufijo, lo cual garantiza unicidad
GCS_AUDIO_BUCKET_NAME="audio-files-${GCP_PROJECT}"
```

> **Nota sobre nombres de buckets:** Los nombres de buckets GCS son **globales en todo GCP**. Dos proyectos no pueden tener el mismo nombre. Usar el Project ID como sufijo asegura unicidad.

---

## Paso 2: Ejecutar el script

Ejecuta desde la **raíz del repositorio**:

```bash
bash gcp_config/configure.sh
```

Verás una salida similar a esta:

```
=============================================
 Configuración de infraestructura GCP
=============================================
 Proyecto : tu-project-id
 Región   : us-central1
=============================================

[1/6] Configurando proyecto GCP activo...
[2/6] Habilitando APIs necesarias...
  -> Habilitando run.googleapis.com...
  -> Habilitando artifactregistry.googleapis.com...
  ...
[3/6] Creando repositorio Artifact Registry...
  -> Repositorio 'repo' creado.
[4/5] Configurando Docker para Artifact Registry...
[5/5] Creando buckets GCS...
  -> Bucket 'audio-files-tu-project-id' creado.
  -> Carpeta 'files/' creada en 'audio-files-tu-project-id'.
  -> Carpeta 'processing/' creada en 'audio-files-tu-project-id'.

=============================================
 Configuración completada exitosamente
=============================================
```

---

## Paso 3: Verificar los recursos creados

### Bucket GCS

```bash
gcloud storage buckets list --project=TU_PROJECT_ID

# Ver carpetas del bucket
gcloud storage ls gs://audio-files-TU_PROJECT_ID/
```

Deberías ver:
```
gs://audio-files-tu-project-id/files/
gs://audio-files-tu-project-id/processing/
```

### Artifact Registry

```bash
gcloud artifacts repositories list \
  --location=us-central1 \
  --project=TU_PROJECT_ID
```

### Docker autenticado

```bash
# Prueba que Docker puede hacer pull/push al registry
docker pull us-central1-docker.pkg.dev/TU_PROJECT_ID/repo/test 2>&1 | grep -i "not found\|denied\|unauthorized"
# Si aparece "not found" → Docker está autenticado correctamente
# Si aparece "unauthorized" → ejecuta: gcloud auth configure-docker us-central1-docker.pkg.dev
```

---

## Recursos de Google Cloud que usará el laboratorio

```mermaid
graph TB
    project["Proyecto GCP: tu-project-id"]
    project --> ar["Artifact Registry"]
    ar --> reg["us-central1-docker.pkg.dev/tu-project-id/repo/"]
    reg --> img1["process-audio-batch:YYYYMMDD-HHMMSS\n(imagen del Job)"]
    reg --> img2["process-audio-results-api:YYYYMMDD-HHMMSS\n(imagen del Service)"]
    project --> cr["Cloud Run"]
    cr --> job["Job: process-audio-results-batch (us-central1)"]
    cr --> svc["Service: process-audio-results-api (us-central1)"]
    project --> gcs["Cloud Storage"]
    gcs --> bucket["gs://audio-files-tu-project-id/"]
    bucket --> filesf["files/\n← audios de entrada"]
    bucket --> proc["processing/\n← audios ya enviados al batch"]
```

---

## Permisos y Service Account

El laboratorio usa la **Compute Engine default Service Account** del proyecto, que ya tiene el rol `Editor`. Esto le da acceso a:
- Leer/escribir en GCS
- Llamar a la Gemini API (con la API key configurada como variable de entorno)
- Publicar logs en Cloud Logging

> En un entorno de producción real se recomienda crear una Service Account dedicada con permisos mínimos necesarios (principio de menor privilegio).
