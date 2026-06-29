#!/usr/bin/env bash
set -euo pipefail

# ─── Configurable variables ───────────────────────────────────────────────────
GCP_PROJECT="my-gcp-project"
GCP_REGION="us-central1"
REPO_NAME="my-repo"
ARTIFACT_REGISTRY="${GCP_REGION}-docker.pkg.dev/${GCP_PROJECT}/${REPO_NAME}"
CLOUD_RUN_SERVICE="process-audio-results-api"
CLOUD_RUN_PORT="8080"
ENV_FILE="$(dirname "$0")/../.env"
# ──────────────────────────────────────────────────────────────────────────────

IMAGE_TAG=$(date +"%Y%m%d-%H%M%S")
FULL_IMAGE="${ARTIFACT_REGISTRY}/${CLOUD_RUN_SERVICE}:${IMAGE_TAG}"

PROJECT_ROOT="$(dirname "$0")/.."

echo "==> Proyecto GCP : ${GCP_PROJECT}"
echo "==> Región       : ${GCP_REGION}"
echo "==> Imagen       : ${FULL_IMAGE}"
echo "==> .env         : ${ENV_FILE}"
echo ""

# ─── Build ────────────────────────────────────────────────────────────────────
echo "==> [1/4] Construyendo imagen Docker..."
docker build -t "${FULL_IMAGE}" "${PROJECT_ROOT}"

# ─── Push ─────────────────────────────────────────────────────────────────────
echo "==> [2/4] Subiendo imagen a Artifact Registry..."
docker push "${FULL_IMAGE}"

# ─── Parse .env ───────────────────────────────────────────────────────────────
echo "==> [3/4] Leyendo variables del .env..."
if [ ! -f "${ENV_FILE}" ]; then
  echo "ERROR: No se encontró el archivo .env en: ${ENV_FILE}"
  exit 1
fi

ENV_VARS=$(grep -v '^\s*#' "${ENV_FILE}" | grep -v '^\s*$' | tr '\n' ',' | sed 's/,$//')

if [ -z "${ENV_VARS}" ]; then
  echo "ADVERTENCIA: El archivo .env está vacío o solo contiene comentarios."
fi

# ─── Deploy ───────────────────────────────────────────────────────────────────
echo "==> [4/4] Desplegando en Cloud Run Service..."
gcloud run deploy "${CLOUD_RUN_SERVICE}" \
  --image "${FULL_IMAGE}" \
  --region "${GCP_REGION}" \
  --project "${GCP_PROJECT}" \
  --platform managed \
  --allow-unauthenticated \
  --port "${CLOUD_RUN_PORT}" \
  --set-env-vars "${ENV_VARS}"

echo ""
echo "==> Despliegue completado: ${CLOUD_RUN_SERVICE} (${IMAGE_TAG})"
