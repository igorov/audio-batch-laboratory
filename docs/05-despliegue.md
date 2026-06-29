# 05 — Despliegue

Los dos servicios se despliegan de forma independiente. **Siempre despliega primero la API** para obtener la URL del webhook antes de configurar el batch job.

---

## Preparar los scripts de deploy

Cada servicio incluye un archivo `deploy_template.sh` (Linux/Mac) y `deploy_template.ps1` (Windows) con valores de ejemplo que debes reemplazar. **No edites los `deploy.sh` originales** — copia el template y edita la copia.

### Linux / Mac

```bash
# API del webhook
cp process_audio_results_api/deploy/deploy_template.sh \
   process_audio_results_api/deploy/deploy.sh

# Batch job
cp process_audio_batch/deploy/deploy_template.sh \
   process_audio_batch/deploy/deploy.sh
```

### Windows (PowerShell)

```powershell
# API del webhook
Copy-Item process_audio_results_api\deploy\deploy_template.ps1 `
          process_audio_results_api\deploy\deploy.ps1

# Batch job
Copy-Item process_audio_batch\deploy\deploy_template.ps1 `
          process_audio_batch\deploy\deploy.ps1
```

### Variables a editar en cada script copiado

#### `process_audio_results_api/deploy/deploy.sh` (o `.ps1`)

```bash
GCP_PROJECT="your-gcp-project-id"   # ← tu Project ID de GCP
GCP_REGION="us-central1"             # ← región (debe coincidir con configure.sh)
REPO_NAME="your-repo-name"           # ← nombre del repositorio Artifact Registry
```

#### `process_audio_batch/deploy/deploy.sh` (o `.ps1`)

```bash
GCP_PROJECT="your-gcp-project-id"   # ← tu Project ID de GCP
GCP_REGION="us-central1"             # ← región
REPO_NAME="your-repo-name"           # ← nombre del repositorio Artifact Registry
```

---

## Paso 1: Desplegar `process_audio_results_api`

Ejecuta desde la **raíz del repositorio**:

```bash
bash process_audio_results_api/deploy/deploy.sh
```

El script realiza 4 pasos:
1. **Build** — construye la imagen Docker con `docker build`
2. **Push** — sube la imagen a Artifact Registry
3. **Parse .env** — lee las variables del `.env` para pasarlas a Cloud Run
4. **Deploy** — despliega el Cloud Run Service con `gcloud run deploy`

Salida esperada al finalizar:
```
==> Despliegue completado: process-audio-results-api (20260629-030000)
```

### Obtener la URL del webhook

```bash
gcloud run services describe process-audio-results-api \
  --region=us-central1 \
  --project=TU_PROJECT_ID \
  --format="value(status.url)"
```

Resultado:
```
https://process-audio-results-api-1019969755245.us-central1.run.app
```

Tu `WEBHOOK_URL` completa será:
```
https://process-audio-results-api-1019969755245.us-central1.run.app/api/gemini/batch/webhook
```

Agrega esta URL al `process_audio_batch/.env` en la variable `WEBHOOK_URL`.

---

## Paso 2: Desplegar `process_audio_batch`

Una vez configurado el `.env` del batch con la `WEBHOOK_URL`, ejecuta:

```bash
bash process_audio_batch/deploy/deploy.sh
```

El script también realiza 4 pasos:
1. **Valida** que existe el archivo `.env`
2. **Build** — construye la imagen Docker
3. **Push** — sube la imagen a Artifact Registry
4. **Deploy** — despliega el Cloud Run Job con `gcloud run jobs deploy`

Salida esperada:
```
=============================================
 Deploy completado exitosamente
 Imagen : us-central1-docker.pkg.dev/.../process-audio-batch:20260629-030000
 Job    : process-audio-results-batch (us-central1)
=============================================
```

---

## Verificar los despliegues

### Cloud Run Service (API)

```bash
# Ver estado del service
gcloud run services list \
  --region=us-central1 \
  --project=TU_PROJECT_ID

# Probar que responde
curl https://process-audio-results-api-XXXXXXXXXX.us-central1.run.app/docs
```

Si el deploy fue exitoso, la URL `/docs` mostrará la documentación automática de FastAPI.

### Cloud Run Job (Batch)

```bash
# Ver el job registrado
gcloud run jobs list \
  --region=us-central1 \
  --project=TU_PROJECT_ID

# Ver detalle del job
gcloud run jobs describe process-audio-results-batch \
  --region=us-central1 \
  --project=TU_PROJECT_ID
```

---

## Redeployar

Cuando modifiques el código, simplemente vuelve a ejecutar el script correspondiente. Los scripts usan un **tag con timestamp** para cada imagen, por lo que siempre se crea una nueva versión:

```bash
# Formato del tag: YYYYMMDD-HHMMSS
us-central1-docker.pkg.dev/proyecto/repo/process-audio-batch:20260629-030000
```

Cloud Run actualiza automáticamente al nuevo tag durante el deploy.

---

## Troubleshooting de deploy

### Error: `denied: Permission denied on resource`
```bash
# Reautenticar Docker con Artifact Registry
gcloud auth configure-docker us-central1-docker.pkg.dev
```

### Error: `ERROR: (gcloud.run.jobs.deploy) PERMISSION_DENIED`
```bash
# Verificar que las APIs están habilitadas
gcloud services list --enabled --project=TU_PROJECT_ID | grep run
gcloud services list --enabled --project=TU_PROJECT_ID | grep artifactregistry
```

### Error: `No se encontró el archivo .env`
Asegúrate de haber copiado y llenado el `.env`:
```bash
ls -la process_audio_batch/.env
ls -la process_audio_results_api/.env
```
