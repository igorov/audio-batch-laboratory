import json
from datetime import datetime

from src.utils.environment import Environment
from src.utils.logger import logger
from src.integrations.gcs.gcs_interface import GcsInterface
from src.integrations.gemini.gemini_interface import GeminiInterface

AUDIO_FOLDER = "files"
PROCESSING_FOLDER = "processing"

SUMMARY_PROMPT = """\
Escucha con atención esta llamada y genera un resumen estructurado con los siguientes puntos:
1. Motivo principal de la llamada.
2. Puntos clave discutidos durante la conversación.
3. Resultado o acuerdo final al que se llegó.
Responde en español, de forma concisa y clara.
"""


class Service:
    def __init__(self, environments: Environment, gcs: GcsInterface, gemini: GeminiInterface):
        self.environments = environments
        self.gcs = gcs
        self.gemini = gemini

    def execute(self):
        logger.info("Inicio del proceso")

        # Paso 1: Obtener archivos del bucket de audios
        model = self.environments.get_gemini_model()
        gcs_audio_bucket_name = self.environments.get_gcs_audio_bucket_name()
        logger.info(f"Bucket de audios: {gcs_audio_bucket_name}")

        audios = self.gcs.list_audios(gcs_audio_bucket_name, AUDIO_FOLDER)
        if not audios:
            raise ValueError(f"No se encontraron archivos .mp3 en gs://{gcs_audio_bucket_name}/{AUDIO_FOLDER}/")
        logger.info(f"Audios encontrados: {len(audios)}")

        # Paso 2: Subir audios a la Files API de Gemini
        audio_uris = {}
        for audio_id in audios:
            audio_data = self.gcs.download_audio(gcs_audio_bucket_name, AUDIO_FOLDER, audio_id)
            audio_uris[audio_id] = self.gemini.upload_audio(audio_data, audio_id)
            logger.info(f"Audio subido a Files API: {audio_id}")

        # Paso 3: Generar los JSON para el batch usando URIs de Files API
        entries = []
        for audio_id in audios:
            entries.append({
                "key": audio_id,
                "request": {
                    "contents": [
                        {
                            "role": "user",
                            "parts": [
                                {"text": SUMMARY_PROMPT},
                                {
                                    "fileData": {
                                        "fileUri": audio_uris[audio_id],
                                        "mimeType": "audio/mpeg"
                                    }
                                }
                            ]
                        }
                    ],
                    "generationConfig": {
                        "temperature": 0.2,
                        "max_output_tokens": 1024
                    }
                }
            })
        logger.info(f"Entradas JSONL construidas: {len(entries)}")

        # Paso 4: Subir JSONL a la Files API de Gemini
        jsonl_display_name = f"batch_summary_{datetime.now().strftime('%Y%m%d_%H%M%S')}"
        jsonl_data = "\n".join(json.dumps(e, ensure_ascii=False) for e in entries).encode("utf-8")
        file_name = self.gemini.upload_jsonl(jsonl_data, jsonl_display_name)
        logger.info(f"JSONL subido a Files API: {file_name}")

        # Paso 5: Enviar batch a Gemini
        webhook_url = self.environments.get_webhook_url()
        logger.info(f"Webhook URL: {webhook_url}")
        batch_job = self.gemini.create_batch_job(model, file_name, webhook_url)
        logger.info(f"Batch job creado: {batch_job.name} — estado: {batch_job.state}")

        # Paso 6: Mover audios de files/ a processing/
        errors = []
        for audio_id in audios:
            try:
                self.gcs.move_audio(gcs_audio_bucket_name, AUDIO_FOLDER, PROCESSING_FOLDER, audio_id)
                logger.info(f"Movido: {AUDIO_FOLDER}/{audio_id}.mp3 → {PROCESSING_FOLDER}/{audio_id}.mp3")
            except Exception as e:
                errors.append(audio_id)
                logger.error(f"Error al mover {audio_id}.mp3: {e}")

        if errors:
            logger.error(f"Audios con error al mover: {errors}")
        else:
            logger.info(f"Todos los audios ({len(audios)}) movidos a '{PROCESSING_FOLDER}/' correctamente")