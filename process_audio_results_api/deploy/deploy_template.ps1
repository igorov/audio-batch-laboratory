# ─── Configurable variables ───────────────────────────────────────────────────
$GCP_PROJECT       = "my-gcp-project"
$GCP_REGION        = "us-central1"
$REPO_NAME         = "my-repo"
$ARTIFACT_REGISTRY = "${GCP_REGION}-docker.pkg.dev/${GCP_PROJECT}/${REPO_NAME}"
$CLOUD_RUN_SERVICE = "process-audio-results-api"
$CLOUD_RUN_PORT    = "8080"
$ENV_FILE          = Join-Path $PSScriptRoot "..\.env"
# ──────────────────────────────────────────────────────────────────────────────

$ErrorActionPreference = "Stop"

$IMAGE_TAG  = Get-Date -Format "yyyyMMdd-HHmmss"
$FULL_IMAGE = "${ARTIFACT_REGISTRY}/${CLOUD_RUN_SERVICE}:${IMAGE_TAG}"

$PROJECT_ROOT = Join-Path $PSScriptRoot ".."

Write-Host "==> Proyecto GCP : $GCP_PROJECT"
Write-Host "==> Región       : $GCP_REGION"
Write-Host "==> Imagen       : $FULL_IMAGE"
Write-Host "==> .env         : $ENV_FILE"
Write-Host ""

# ─── Build ────────────────────────────────────────────────────────────────────
Write-Host "==> [1/4] Construyendo imagen Docker..."
docker build -t $FULL_IMAGE $PROJECT_ROOT
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# ─── Push ─────────────────────────────────────────────────────────────────────
Write-Host "==> [2/4] Subiendo imagen a Artifact Registry..."
docker push $FULL_IMAGE
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# ─── Parse .env ───────────────────────────────────────────────────────────────
Write-Host "==> [3/4] Leyendo variables del .env..."
if (-not (Test-Path $ENV_FILE)) {
    Write-Error "ERROR: No se encontró el archivo .env en: $ENV_FILE"
    exit 1
}

$ENV_VARS = Get-Content $ENV_FILE |
    Where-Object { $_ -notmatch '^\s*#' -and $_ -notmatch '^\s*$' } |
    ForEach-Object { $_.Trim() } |
    Join-String -Separator ","

if ([string]::IsNullOrWhiteSpace($ENV_VARS)) {
    Write-Warning "ADVERTENCIA: El archivo .env está vacío o solo contiene comentarios."
}

# ─── Deploy ───────────────────────────────────────────────────────────────────
Write-Host "==> [4/4] Desplegando en Cloud Run Service..."
gcloud run deploy $CLOUD_RUN_SERVICE `
    --image $FULL_IMAGE `
    --region $GCP_REGION `
    --project $GCP_PROJECT `
    --platform managed `
    --allow-unauthenticated `
    --port $CLOUD_RUN_PORT `
    --set-env-vars $ENV_VARS
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ""
Write-Host "==> Despliegue completado: $CLOUD_RUN_SERVICE ($IMAGE_TAG)"
