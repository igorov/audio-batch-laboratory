#!/usr/bin/env bash
# =============================================================================
# configure.sh — Configuración previa de infraestructura GCP
#
# Crea y configura todos los recursos necesarios antes del primer deploy:
#   - Habilita las APIs requeridas
#   - Crea el repositorio de Artifact Registry
#   - Crea los buckets GCS con la estructura de carpetas esperada
#   - Configura Docker para Artifact Registry
#
# Uso: bash gcp_config/configure.sh
#
# Prerequisitos:
#   - gcloud CLI instalado y autenticado: gcloud auth login
#   - Permisos de Owner o Editor en el proyecto GCP
#
# Nota: Los Cloud Run services/jobs usan el Compute Engine default SA del
#       proyecto, que ya tiene rol Editor y cubre GCS, Gemini y Artifact Registry.
# =============================================================================

set -euo pipefail

# =============================================================================
# VARIABLES — editar según el entorno
# =============================================================================

GCP_PROJECT="project-effb6f9a-6f21-4320-bf0"
GCP_REGION="us-central1"

# Artifact Registry
REPO_NAME="repo"
REPO_FORMAT="docker"

# GCS Buckets (deben coincidir con GCS_AUDIO_BUCKET_NAME y JSONL_BUCKET_NAME en .env)
# Los nombres de bucket son globalmente únicos en GCS — se usa el project ID como sufijo
GCS_AUDIO_BUCKET_NAME="audio-files-${GCP_PROJECT}"
JSONL_BUCKET_NAME="audio-jsonl-${GCP_PROJECT}"

# =============================================================================

echo "============================================="
echo " Configuración de infraestructura GCP"
echo "============================================="
echo " Proyecto : ${GCP_PROJECT}"
echo " Región   : ${GCP_REGION}"
echo "============================================="
echo ""

# --- Fijar proyecto activo ---
echo "[1/6] Configurando proyecto GCP activo..."
gcloud config set project "${GCP_PROJECT}"

# --- Habilitar APIs ---
echo ""
echo "[2/6] Habilitando APIs necesarias..."
APIS=(
  "run.googleapis.com"
  "artifactregistry.googleapis.com"
  "storage.googleapis.com"
  "aiplatform.googleapis.com"
  "generativelanguage.googleapis.com"
  "iam.googleapis.com"
  "cloudresourcemanager.googleapis.com"
)

for API in "${APIS[@]}"; do
  echo "  -> Habilitando ${API}..."
  gcloud services enable "${API}" --project "${GCP_PROJECT}"
done

# --- Crear repositorio Artifact Registry ---
echo ""
echo "[3/6] Creando repositorio Artifact Registry..."
if gcloud artifacts repositories describe "${REPO_NAME}" \
    --location="${GCP_REGION}" \
    --project="${GCP_PROJECT}" &>/dev/null; then
  echo "  -> Repositorio '${REPO_NAME}' ya existe, omitiendo."
else
  gcloud artifacts repositories create "${REPO_NAME}" \
    --repository-format="${REPO_FORMAT}" \
    --location="${GCP_REGION}" \
    --project="${GCP_PROJECT}" \
    --description="Repositorio Docker para audio-batch-laboratory"
  echo "  -> Repositorio '${REPO_NAME}' creado."
fi

# --- Configurar Docker para Artifact Registry ---
echo ""
echo "[4/5] Configurando Docker para Artifact Registry..."
gcloud auth configure-docker "${GCP_REGION}-docker.pkg.dev" --quiet

# --- Crear buckets GCS ---
echo ""
echo "[5/5] Creando buckets GCS..."

create_bucket_if_not_exists() {
  local BUCKET_NAME="$1"
  local BUCKET_URI="gs://${BUCKET_NAME}"

  if gcloud storage buckets describe "${BUCKET_URI}" \
      --project="${GCP_PROJECT}" &>/dev/null; then
    echo "  -> Bucket '${BUCKET_NAME}' ya existe, omitiendo."
  else
    gcloud storage buckets create "${BUCKET_URI}" \
      --location="${GCP_REGION}" \
      --project="${GCP_PROJECT}" \
      --uniform-bucket-level-access
    echo "  -> Bucket '${BUCKET_NAME}' creado."
  fi
}

create_placeholder_if_not_exists() {
  local BUCKET_NAME="$1"
  local FOLDER="$2"
  local PLACEHOLDER="gs://${BUCKET_NAME}/${FOLDER}/.keep"

  if gcloud storage objects describe "${PLACEHOLDER}" \
      --project="${GCP_PROJECT}" &>/dev/null; then
    echo "  -> Carpeta '${FOLDER}/' ya existe en '${BUCKET_NAME}', omitiendo."
  else
    echo "" | gcloud storage cp - "${PLACEHOLDER}" --project="${GCP_PROJECT}"
    echo "  -> Carpeta '${FOLDER}/' creada en '${BUCKET_NAME}'."
  fi
}

# Bucket de audios: files/, processing/, gemini_summaries/
create_bucket_if_not_exists "${GCS_AUDIO_BUCKET_NAME}"
create_placeholder_if_not_exists "${GCS_AUDIO_BUCKET_NAME}" "files"
create_placeholder_if_not_exists "${GCS_AUDIO_BUCKET_NAME}" "processing"
create_placeholder_if_not_exists "${GCS_AUDIO_BUCKET_NAME}" "gemini_summaries"

# Bucket de JSONL: gemini_jsonl/
create_bucket_if_not_exists "${JSONL_BUCKET_NAME}"
create_placeholder_if_not_exists "${JSONL_BUCKET_NAME}" "gemini_jsonl"

# =============================================================================
echo ""
echo "============================================="
echo " Configuración completada exitosamente"
echo "============================================="
echo ""
echo " Próximos pasos:"
echo "   1. Editar process_audio_batch/.env con los valores reales:"
echo "        GCS_AUDIO_BUCKET_NAME=${GCS_AUDIO_BUCKET_NAME}"
echo "        JSONL_BUCKET_NAME=${JSONL_BUCKET_NAME}"
echo "        GEMINI_API_KEY=<tu-api-key>"
echo "        WEBHOOK_URL=<url-de-process-audio-results-api>/webhook/gemini-batch"
echo ""
echo "   2. Desplegar la API primero para obtener la WEBHOOK_URL:"
echo "        bash process_audio_results_api/deploy/deploy.sh"
echo ""
echo "   3. Desplegar el batch job:"
echo "        bash process_audio_batch/deploy/deploy.sh"
echo ""
echo "   Artifact Registry: ${GCP_REGION}-docker.pkg.dev/${GCP_PROJECT}/${REPO_NAME}"
echo "   Bucket audios    : gs://${GCS_AUDIO_BUCKET_NAME}"
echo "   Bucket JSONL     : gs://${JSONL_BUCKET_NAME}"
echo "============================================="
