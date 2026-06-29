# 01 — Arquitectura del sistema

## Visión general

El laboratorio está compuesto por **dos servicios independientes** desplegados en Google Cloud Run, que se comunican de forma asíncrona a través de la Gemini Batch API y un webhook HTTP.

---

![Arquitectura](./audio_batch_laboratory.drawio.png)

## Componentes

### 1. `process_audio_batch` — Cloud Run **Job**

Un **Job** es un contenedor que se ejecuta hasta completar su tarea y termina. No es un servidor web permanente.

**Responsabilidades:**
- Listar los archivos `.mp3` disponibles en el bucket GCS (`files/`)
- Descargar cada audio y subirlo a la **Gemini Files API**
- Construir un archivo JSONL con las requests del batch (una por audio)
- Subir el JSONL a la **Gemini Files API**
- Crear el **Gemini Batch Job** apuntando al JSONL
- Mover los audios procesados a la carpeta `processing/` en GCS

**Tecnología:** Python 3.10, google-genai, google-cloud-storage

---

### 2. `process_audio_results_api` — Cloud Run **Service**

Un **Service** es un servidor HTTP permanente que escucha peticiones entrantes. Es el receptor del webhook de Gemini.

**Responsabilidades:**
- Exponer el endpoint `POST /api/gemini/batch/webhook`
- Recibir la notificación de Gemini cuando el batch termina
- Descargar el archivo de resultados (JSONL) desde la Gemini Files API
- Parsear cada resultado: extraer el texto generado, tokens usados, errores
- Registrar los resultados en los logs estructurados

**Tecnología:** Python 3.11, FastAPI, uvicorn, google-genai

---

### 3. Google Cloud Storage (GCS)

Bucket de audios con la siguiente estructura de carpetas:

```mermaid
graph TB
    bucket["gs://audio-files-{project}/"]
    bucket --> files["files/\n← audios pendientes de procesar"]
    files --> a1["audio1.mp3"]
    files --> a2["audio2.mp3"]
    bucket --> processing["processing/\n← audios ya enviados al batch"]
    processing --> a1p["audio1.mp3"]
```

---

### 4. Gemini Files API

Servicio de almacenamiento temporal de archivos de Google AI Studio. Los archivos tienen un **tiempo de vida de 48 horas**.

El batch job sube dos tipos de archivos:
- **Audios** (`.mp3`, `audio/mpeg`): referenciados en el JSONL de entrada
- **JSONL de batch**: contiene todas las requests a procesar

Cuando el batch termina, Gemini también almacena aquí el JSONL de resultados.

---

### 5. Gemini Batch API

Permite procesar múltiples requests de forma asíncrona en un solo job. En lugar de llamar a la API una vez por cada audio (lo que sería lento y costoso en tiempo real), se envía todo junto y Gemini lo procesa en background.

**Ventajas del Batch API:**
- Precio reducido (descuento vs. API sincrónica)
- No hay límites de rate limit tan estrictos
- Ideal para volúmenes grandes de archivos

**Formato del JSONL de entrada** (una línea por request):
```json
{
  "key": "audio1",
  "request": {
    "contents": [{
      "role": "user",
      "parts": [
        {"text": "Tu prompt aquí..."},
        {"fileData": {"fileUri": "https://generativelanguage.googleapis.com/...", "mimeType": "audio/mpeg"}}
      ]
    }],
    "generationConfig": {"temperature": 0.2, "max_output_tokens": 1024}
  }
}
```

**Formato del JSONL de resultados** (una línea por respuesta):
```json
{
  "key": "audio1",
  "response": {
    "candidates": [{"content": {"parts": [{"text": "Resumen generado..."}]}, "finishReason": "STOP"}],
    "usageMetadata": {"promptTokenCount": 150, "candidatesTokenCount": 200, "totalTokenCount": 350}
  }
}
```

Si una request falla:
```json
{"key": "audio1", "error": {"code": 3, "message": "Request contains an invalid argument."}}
```

---

## Flujo completo de datos

```mermaid
sequenceDiagram
    actor D as DISPARADOR MANUAL
    participant Job as Cloud Run Job (process_audio_batch)
    participant GCS as GCS files/
    participant FilesAPI as Gemini Files API
    participant BatchAPI as Gemini Batch API
    participant API as Cloud Run Service (process_audio_results_api)

    D->>Job: ejecutar
    Job->>GCS: [1] list_audios()
    Job->>GCS: [2] download_audio()
    Job->>FilesAPI: upload_audio() → URI_audio1
    Note over Job,FilesAPI: repite por cada audio
    Note over Job: [3] Construye JSONL con URI_audio1, URI_audio2...
    Job->>FilesAPI: [4] upload_jsonl() → file_name_jsonl
    Job->>BatchAPI: [5] create_batch_job(model, file_name_jsonl, webhook_url)
    Note over BatchAPI: procesamiento asíncrono
    Job->>GCS: [6] move_audio() files/ → processing/
    Note over Job: Job termina ✓
    BatchAPI-->>API: batch.succeeded
    Note over API: POST /api/gemini/batch/webhook
    API->>FilesAPI: [7] download_jsonl(output_file_uri)
    Note over API: [8] parsear y loguear resultados ✓
```

---

## Decisiones de diseño importantes

### ¿Por qué Gemini API con api_key y no Vertex AI?

La **Gemini API** (AI Studio) soporta `webhook_config` en el Batch Job, lo que permite recibir una notificación automática cuando el batch termina. **Vertex AI** no soporta webhooks en batch jobs (a la fecha de este laboratorio).

### ¿Por qué subir los audios a Files API y no referenciarlos desde GCS?

La Gemini API con `api_key` **no puede acceder directamente a GCS URIs** en el contenido de los requests. Solo Vertex AI tiene esa integración. Por eso, los audios deben subirse primero a la Files API antes de crear el batch.

### ¿Por qué usar Batch API y no llamadas directas?

Para volúmenes grandes de audios, el Batch API ofrece:
- **50% de descuento** en costo vs. API sincrónica
- Procesamiento paralelo gestionado por Google
- Sin necesidad de manejar rate limits manualmente

### Separación en dos servicios

El job y la API están separados porque tienen ciclos de vida distintos:
- El **Job** vive segundos/minutos — se ejecuta y muere
- La **API** vive permanentemente — espera el webhook de Gemini (que puede llegar horas después)
