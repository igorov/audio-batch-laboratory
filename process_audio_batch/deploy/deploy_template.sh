#!/usr/bin/env bash
# =============================================================================
# deploy.sh — Build Docker image y deploy como Cloud Run Job
# Uso: bash deploy/deploy.sh   (ejecutar desde la raíz del proyecto)
#
# Prerequisitos:
#   - gcloud CLI autenticado: gcloud auth login
#   - Docker configurado para Artifact Registry: gcloud auth configure-docker $GCP_REGION-docker.pkg.dev
#   - Artifact Registry API habilitada en el proyecto GCP
#   - Archivo .env presente en la raíz del proyecto
# =============================================================================

set -euo pipefail

# =============================================================================
# VARIABLES DE CONFIGURACIÓN — editar según el entorno
# =============================================================================

GCP_PROJECT="your-gcp-project-id"
GCP_REGION="us-central1"
REPO_NAME="your-repo-name"
ARTIFACT_REGISTRY="${GCP_REGION}-docker.pkg.dev/${GCP_PROJECT}/${REPO_NAME}"
IMAGE_NAME="process-audio-batch"
CLOUD_RUN_JOB_NAME="process-audio-results-batch"
SERVICE_ACCOUNT=""        # Dejar vacío para usar la SA por defecto del proyecto
# =============================================================================

# Directorio raíz del proyecto (un nivel arriba de deploy/)
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${PROJECT_ROOT}/.env"

# Tag con timestamp
IMAGE_TAG="$(date +'%Y%m%d-%H%M%S')"
FULL_IMAGE="${ARTIFACT_REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}"

echo "============================================="
echo " Deploy: Cloud Run Job"
echo "============================================="
echo " Proyecto  : ${GCP_PROJECT}"
echo " Región    : ${GCP_REGION}"
echo " Imagen    : ${FULL_IMAGE}"
echo " Job       : ${CLOUD_RUN_JOB_NAME}"
echo "============================================="

# --- Validar que existe el .env ---
if [[ ! -f "${ENV_FILE}" ]]; then
  echo "[ERROR] No se encontró el archivo .env en: ${ENV_FILE}"
  exit 1
fi

# --- Autenticar proyecto en gcloud ---
echo ""
echo "[1/4] Configurando proyecto GCP..."
gcloud config set project "${GCP_PROJECT}"

# --- Build de la imagen ---
echo ""
echo "[2/4] Construyendo imagen Docker..."
docker build -t "${FULL_IMAGE}" "${PROJECT_ROOT}"

# --- Push a Artifact Registry ---
echo ""
echo "[3/4] Subiendo imagen a Artifact Registry..."
docker push "${FULL_IMAGE}"

# --- Leer variables del .env y formatear para --set-env-vars ---
echo ""
echo "[4/4] Desplegando Cloud Run Job..."

ENV_VARS=$(grep -v '^\s*#' "${ENV_FILE}" | grep -v '^\s*$' | tr '\n' ',' | sed 's/,$//')

if [[ -z "${ENV_VARS}" ]]; then
  echo "[WARN] No se encontraron variables de entorno en ${ENV_FILE}"
fi

gcloud run jobs deploy "${CLOUD_RUN_JOB_NAME}" \
  --image "${FULL_IMAGE}" \
  --region "${GCP_REGION}" \
  --project "${GCP_PROJECT}" \
  --set-env-vars "${ENV_VARS}" \
  ${SERVICE_ACCOUNT:+--service-account "${SERVICE_ACCOUNT}"}

echo ""
echo "============================================="
echo " Deploy completado exitosamente"
echo " Imagen : ${FULL_IMAGE}"
echo " Job    : ${CLOUD_RUN_JOB_NAME} (${GCP_REGION})"
echo "============================================="
