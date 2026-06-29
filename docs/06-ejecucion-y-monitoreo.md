# 06 — Ejecución y Monitoreo

Con la infraestructura desplegada, estás listo para ejecutar el laboratorio completo.

---

## Paso 1: Subir audios al bucket GCS

El directorio `data/` contiene dos audios de prueba. Súbelos al bucket en la carpeta `files/`:

```bash
# Subir los audios de prueba
gcloud storage cp data/audio1.mp3 gs://audio-files-TU_PROJECT_ID/files/
gcloud storage cp data/audio2.mp3 gs://audio-files-TU_PROJECT_ID/files/

# Verificar que están en el bucket
gcloud storage ls gs://audio-files-TU_PROJECT_ID/files/
```

Deberías ver:
```
gs://audio-files-tu-project-id/files/audio1.mp3
gs://audio-files-tu-project-id/files/audio2.mp3
```

---

## Paso 2: Ejecutar el Cloud Run Job

```bash
gcloud run jobs execute process-audio-results-batch \
  --region=us-central1 \
  --project=TU_PROJECT_ID
```

El comando devuelve casi inmediatamente — el job se ejecuta de forma asíncrona en Cloud Run.

Para ver si terminó exitosamente:

```bash
gcloud run jobs executions list \
  --job=process-audio-results-batch \
  --region=us-central1 \
  --project=TU_PROJECT_ID
```

---

## Paso 3: Monitorear el Job en Cloud Logging

### Desde la consola web

1. Ve a [Cloud Run → Jobs](https://console.cloud.google.com/run/jobs)
2. Haz clic en `process-audio-results-batch`
3. Selecciona la ejecución más reciente
4. Haz clic en **Logs**

### Desde la terminal

```bash
gcloud logging read \
  "resource.type=cloud_run_job AND resource.labels.job_name=process-audio-results-batch" \
  --project=TU_PROJECT_ID \
  --limit=50 \
  --format="value(jsonPayload.msg, jsonPayload.time)" \
  --order=asc
```

### Logs esperados del Job (en orden)

```
=== Iniciando Job ===
Inicio del proceso
Bucket de audios: audio-files-tu-project-id
Audios encontrados: 2
Audio subido a Files API: audio1
Audio subido a Files API: audio2
Entradas JSONL construidas: 2
JSONL subido a Files API: files/batch-input-xxx
Webhook URL: https://process-audio-results-api-xxx.run.app/api/gemini/batch/webhook
Batch job creado: batches/xxxxxxxxxxxxx — estado: JOB_STATE_PENDING
Movido: files/audio1.mp3 → processing/audio1.mp3
Movido: files/audio2.mp3 → processing/audio2.mp3
Todos los audios (2) movidos a 'processing/' correctamente
```

> El Job termina aquí. Ahora Gemini procesa el batch en background. El tiempo de procesamiento puede variar de **minutos a horas** dependiendo de la carga.

---

## Paso 4: Esperar y monitorear el webhook

Cuando Gemini termina el batch, envía un webhook al `process_audio_results_api`. Monitorea los logs de la API:

```bash
gcloud logging read \
  "resource.type=cloud_run_revision AND resource.labels.service_name=process-audio-results-api" \
  --project=TU_PROJECT_ID \
  --limit=50 \
  --format="value(jsonPayload.msg, jsonPayload.batch_id, jsonPayload.event_type)" \
  --order=asc
```

### Logs esperados de la API (cuando llega el webhook)

```
Gemini batch webhook received  [batch_id: batches/xxx, event_type: batch.succeeded]
Downloading batch results      [file_ref: files/batch-output-xxx]
Batch result: success          [key: audio1, text_preview: "1. Motivo principal..."]
Batch result: success          [key: audio2, text_preview: "1. Motivo principal..."]
Batch processing complete      [total: 2, successful: 2, failed: 0]
```

---

## ¿Qué contiene cada resultado?

Cada resultado exitoso en los logs incluye:

| Campo | Descripción |
|-------|-------------|
| `key` | ID del audio (nombre del archivo sin `.mp3`) |
| `text_preview` | Los primeros 200 caracteres del resumen generado por Gemini |
| `finish_reason` | Por qué Gemini dejó de generar (`STOP` = completado normalmente) |
| `total_tokens` | Total de tokens consumidos (prompt + respuesta) |
| `prompt_tokens` | Tokens del prompt (audio + instrucción) |
| `candidates_tokens` | Tokens de la respuesta generada |

---

## Flujo completo de tiempo esperado

```mermaid
timeline
    T+0:00 : Job ejecutado manualmente
    T+0:10 : Job termina
           : audios subidos, batch creado
    T+5:00 : Gemini termina de procesar (aprox.)
    T+5:01 : Webhook llega a la API
           : Resultados logueados en Cloud Logging
```

> El tiempo de Gemini Batch API varía. Para 2 audios cortos puede ser menos de 5 minutos. Para muchos audios largos puede tomar más tiempo.

---

## Verificar los audios movidos

Después de ejecutar el job, los audios deben haberse movido de `files/` a `processing/`:

```bash
# No debería haber nada aquí (solo el .keep placeholder)
gcloud storage ls gs://audio-files-TU_PROJECT_ID/files/

# Los audios deben estar aquí
gcloud storage ls gs://audio-files-TU_PROJECT_ID/processing/
```

---

## Troubleshooting de ejecución

### El job falla con "No se encontraron archivos .mp3"

```bash
# Verificar que los audios están en la carpeta correcta
gcloud storage ls gs://TU_BUCKET/files/
# Los archivos deben terminar en .mp3 y estar en files/, no en la raíz
```

### El job falla con "RESOURCE_EXHAUSTED"

Tu API Key de Gemini no tiene créditos. Ve a [AI Studio Billing](https://aistudio.google.com/billing) para recargar.

### El job falla con "invalid argument"

Verifica que `GEMINI_API_KEY` en el `.env` del batch job es válida y corresponde a un proyecto con facturación habilitada.

### El webhook no llega (no hay logs en la API)

1. Verifica que `WEBHOOK_URL` en el `.env` del batch apunta a la URL correcta del service
2. Verifica que el Cloud Run Service (`process-audio-results-api`) está en estado `Ready`
3. El batch puede estar en estado `PENDING` — espera más tiempo
4. Verifica el estado del batch con:

```bash
# Ver batches activos (requiere tener google-genai instalado localmente)
python3 -c "
from google import genai
client = genai.Client(api_key='TU_API_KEY')
for b in client.batches.list():
    print(b.name, b.state)
"
```

### El webhook llega pero falla con 422

Verifica que el modelo de la request de Gemini coincide con el formato esperado. Revisa los logs del webhook:

```bash
gcloud logging read \
  "resource.type=cloud_run_revision AND resource.labels.service_name=process-audio-results-api AND severity>=WARNING" \
  --project=TU_PROJECT_ID \
  --limit=20
```
