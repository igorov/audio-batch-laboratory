# 🎙️ Audio Batch Laboratory

Laboratorio de procesamiento masivo de audios con **Google Gemini Batch API**, **Cloud Run** y **Google Cloud Storage**.

## ¿Qué construirás?

Un sistema en producción que:

1. Lee archivos de audio `.mp3` almacenados en Google Cloud Storage
2. Los sube a la **Gemini Files API** para procesamiento
3. Crea un **Gemini Batch Job** que transcribe y resume cada llamada con IA
4. Recibe una notificación por **webhook** cuando Gemini termina el procesamiento
5. Descarga y parsea los resultados del batch

## Diagrama general

```mermaid
flowchart TD
    A["Alumno\n(manual)"] -->|MP3| B[("GCS Bucket\nfiles/")]
    B -->|"list + download"| C["Cloud Run Job\nprocess-audio-batch\n(Python)"]
    C -->|"upload audio + JSONL"| D["Gemini\nFiles API"]
    D -->|"create batch job"| E["Gemini\nBatch API\n(asíncrono)"]
    E -->|"webhook (batch.succeeded)"| F["Cloud Run Svc\nprocess-audio-results-api\n(FastAPI)"]
    F -->|"download results"| G["Gemini\nFiles API\n(output JSONL)"]
```

## Estructura del repositorio

```
audio-batch-laboratory/
├── data/                          # Audios de prueba
│   ├── audio1.mp3
│   └── audio2.mp3
├── docs/                          # Esta documentación
│   ├── README.md                  ← estás aquí
│   ├── 01-arquitectura.md
│   ├── 02-prerequisitos.md
│   ├── 03-infraestructura-gcp.md
│   ├── 04-configuracion.md
│   ├── 05-despliegue.md
│   └── 06-ejecucion-y-monitoreo.md
├── gcp_config/
│   └── configure.sh               # Script de infraestructura GCP
├── process_audio_batch/           # Cloud Run Job
│   ├── src/
│   ├── deploy/deploy.sh
│   ├── Dockerfile
│   ├── requirements.txt
│   └── .env.example
└── process_audio_results_api/     # Cloud Run Service (webhook)
    ├── src/
    ├── deploy/deploy.sh
    ├── Dockerfile
    ├── requirements.txt
    └── .env.example
```

## Guía paso a paso

| Paso | Documento | Descripción |
|------|-----------|-------------|
| 1 | [Arquitectura](01-arquitectura.md) | Entiende cómo funciona el sistema |
| 2 | [Prerequisitos](02-prerequisitos.md) | Instala y configura las herramientas |
| 3 | [Infraestructura GCP](03-infraestructura-gcp.md) | Crea los recursos en Google Cloud |
| 4 | [Configuración](04-configuracion.md) | Configura las variables de entorno |
| 5 | [Despliegue](05-despliegue.md) | Build y deploy de ambos servicios |
| 6 | [Ejecución y Monitoreo](06-ejecucion-y-monitoreo.md) | Ejecuta el job y observa los resultados |

## Stack tecnológico

| Tecnología | Uso |
|------------|-----|
| **Google Cloud Run Job** | Ejecuta el batch job de procesamiento |
| **Google Cloud Run Service** | Recibe el webhook de Gemini |
| **Google Cloud Storage** | Almacena los audios de entrada |
| **Gemini Files API** | Almacena audios y JSONL para el batch |
| **Gemini Batch API** | Procesa múltiples audios de forma asíncrona |
| **Artifact Registry** | Almacena las imágenes Docker |
| **FastAPI** | Framework del webhook receiver |
| **Python 3.10 / 3.11** | Lenguaje de los servicios |
