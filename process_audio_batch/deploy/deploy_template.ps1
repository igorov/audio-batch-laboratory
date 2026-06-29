# =============================================================================
# deploy.ps1 — Build Docker image y deploy como Cloud Run Job
# Uso: .\deploy\deploy.ps1   (ejecutar desde la raíz del proyecto)
#
# Prerequisitos:
#   - gcloud CLI autenticado: gcloud auth login
#   - Docker configurado para Artifact Registry: gcloud auth configure-docker $REGION-docker.pkg.dev
#   - Artifact Registry API habilitada en el proyecto GCP
#   - Archivo .env presente en la raíz del proyecto
# =============================================================================

$ErrorActionPreference = "Stop"

# =============================================================================
# VARIABLES DE CONFIGURACIÓN — editar según el entorno
# =============================================================================
$GCP_PROJECT_ID  = "your-gcp-project-id"
$REGION          = "us-central1"
$AR_REPO         = "$REGION-docker.pkg.dev/$GCP_PROJECT_ID/your-repo-name"
$IMAGE_NAME      = "process-audio-batch"
$JOB_NAME        = "process-audio-results-batch"
$SERVICE_ACCOUNT = ""        # Dejar vacío para usar la SA por defecto del proyecto
# =============================================================================

# Directorio raíz del proyecto (un nivel arriba de deploy/)
$PROJECT_ROOT = Split-Path -Parent $PSScriptRoot
$ENV_FILE     = Join-Path $PROJECT_ROOT ".env"

# Tag con timestamp
$IMAGE_TAG   = Get-Date -Format "yyyyMMdd-HHmmss"
$FULL_IMAGE  = "$AR_REPO/${IMAGE_NAME}:$IMAGE_TAG"

Write-Host "=============================================" -ForegroundColor Cyan
Write-Host " Deploy: Cloud Run Job"                       -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host " Proyecto  : $GCP_PROJECT_ID"
Write-Host " Región    : $REGION"
Write-Host " Imagen    : $FULL_IMAGE"
Write-Host " Job       : $JOB_NAME"
Write-Host "=============================================" -ForegroundColor Cyan

# --- Validar que existe el .env ---
if (-not (Test-Path $ENV_FILE)) {
    Write-Host "[ERROR] No se encontró el archivo .env en: $ENV_FILE" -ForegroundColor Red
    exit 1
}

# --- Autenticar proyecto en gcloud ---
Write-Host ""
Write-Host "[1/4] Configurando proyecto GCP..." -ForegroundColor Yellow
gcloud config set project $GCP_PROJECT_ID
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# --- Build de la imagen ---
Write-Host ""
Write-Host "[2/4] Construyendo imagen Docker..." -ForegroundColor Yellow
docker build -t $FULL_IMAGE $PROJECT_ROOT
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# --- Push a Artifact Registry ---
Write-Host ""
Write-Host "[3/4] Subiendo imagen a Artifact Registry..." -ForegroundColor Yellow
docker push $FULL_IMAGE
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# --- Leer variables del .env y formatear para --set-env-vars ---
Write-Host ""
Write-Host "[4/4] Desplegando Cloud Run Job..." -ForegroundColor Yellow

$ENV_VARS = (Get-Content $ENV_FILE | Where-Object { $_ -notmatch '^\s*#' -and $_.Trim() -ne '' }) -join ","

if (-not $ENV_VARS) {
    Write-Host "[WARN] No se encontraron variables de entorno en $ENV_FILE" -ForegroundColor DarkYellow
}

$deployArgs = @(
    "run", "jobs", "deploy", $JOB_NAME,
    "--image",        $FULL_IMAGE,
    "--region",       $REGION,
    "--project",      $GCP_PROJECT_ID,
    "--set-env-vars", $ENV_VARS
)

if ($SERVICE_ACCOUNT) {
    $deployArgs += "--service-account"
    $deployArgs += $SERVICE_ACCOUNT
}

& gcloud @deployArgs
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ""
Write-Host "=============================================" -ForegroundColor Green
Write-Host " Deploy completado exitosamente"              -ForegroundColor Green
Write-Host " Imagen : $FULL_IMAGE"                        -ForegroundColor Green
Write-Host " Job    : $JOB_NAME ($REGION)"                -ForegroundColor Green
Write-Host "=============================================" -ForegroundColor Green
