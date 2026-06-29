# 04 — Configuración de variables de entorno

Cada servicio tiene su propio archivo `.env` que los scripts de deploy leen para configurar las variables en Cloud Run.

---

## `process_audio_results_api` — API del webhook

### Crear el `.env`

```bash
cp process_audio_results_api/.env.example process_audio_results_api/.env
```

### Contenido del `.env`

```env
LOG_LEVEL=INFO
GEMINI_API_KEY=tu-api-key-de-ai-studio
```

### Variables explicadas

| Variable | Descripción |
|----------|-------------|
| `LOG_LEVEL` | Nivel de logging. `INFO` para producción, `DEBUG` para desarrollo |
| `GEMINI_API_KEY` | API Key de Google AI Studio. Se usa para descargar el archivo de resultados del batch desde la Files API |

> **¿Por qué necesita GEMINI_API_KEY el webhook?**
> Cuando Gemini termina el batch, el archivo de resultados queda en la Files API (no en GCS). Para descargarlo, la API necesita autenticarse con la misma API Key que creó el batch.

---

## `process_audio_batch` — Cloud Run Job

### Crear el `.env`

```bash
cp process_audio_batch/.env.example process_audio_batch/.env
```

### Contenido del `.env`

```env
# === Google Cloud Storage ===
GCS_AUDIO_BUCKET_NAME=audio-files-tu-project-id

# === Gemini API ===
GEMINI_API_KEY=tu-api-key-de-ai-studio
GEMINI_MODEL=gemini-2.5-flash-lite

# === Webhook de notificación ===
WEBHOOK_URL=https://URL-DE-TU-API/api/gemini/batch/webhook

# === Logger ===
LOG_LEVEL=INFO
```

### Variables explicadas

| Variable | Descripción |
|----------|-------------|
| `GCS_AUDIO_BUCKET_NAME` | Nombre del bucket GCS creado en el paso anterior. Ej: `audio-files-tu-project-id` |
| `GEMINI_API_KEY` | API Key de Google AI Studio |
| `GEMINI_MODEL` | Modelo de Gemini a usar en el batch. Ver tabla de modelos abajo |
| `WEBHOOK_URL` | URL completa del endpoint del `process_audio_results_api`. **Debes desplegar la API primero para obtener esta URL** |
| `LOG_LEVEL` | Nivel de logging (`INFO`, `DEBUG`, `WARNING`, `ERROR`) |

---

## Modelos disponibles

| Modelo | Soporte Audio | Calidad | Costo (batch) | Recomendado para |
|--------|--------------|---------|--------------|------------------|
| `gemini-2.5-flash-lite` | ✅ | Alta | Bajo | Producción, este laboratorio |
| `gemini-1.5-flash-8b` | ✅ | Media | Muy bajo | Desarrollo y pruebas |
| `gemini-2.0-flash` | ✅ | Muy alta | Medio | Máxima calidad |

---

## Obtener la WEBHOOK_URL

La `WEBHOOK_URL` es la URL pública del `process_audio_results_api` en Cloud Run. Para obtenerla:

**Opción A — Después del primer deploy:**
```bash
gcloud run services describe process-audio-results-api \
  --region=us-central1 \
  --format="value(status.url)"
```

Agrega el path del endpoint:
```
https://process-audio-results-api-XXXXXXXXXX.us-central1.run.app/api/gemini/batch/webhook
```

**Opción B — Durante el deploy:**
El script `deploy.sh` muestra la URL al final. Anótala, edita el `.env` del batch job y redespliega.

> **Orden de despliegue:** Debes desplegar `process_audio_results_api` **primero** para obtener la URL, y luego desplegar `process_audio_batch` con esa URL en el `.env`.

---

## Resumen del orden de configuración

```mermaid
flowchart TD
    A["1. Ejecutar configure.sh"] -->|"obtener nombre del bucket"| B["2. Llenar process_audio_results_api/.env\nLOG_LEVEL y GEMINI_API_KEY"]
    B --> C["3. Desplegar process_audio_results_api"]
    C -->|"obtener WEBHOOK_URL"| D["4. Llenar process_audio_batch/.env\nGCS_AUDIO_BUCKET_NAME, GEMINI_API_KEY, WEBHOOK_URL"]
    D --> E["5. Desplegar process_audio_batch"]
    E --> F["Listo para ejecutar"]
```
