import io

from google import genai
from google.genai import types

from src.integrations.gemini.gemini_interface import GeminiInterface


class GeminiClient(GeminiInterface):

    def __init__(self, api_key: str):
        self._client = genai.Client(api_key=api_key)

    def upload_audio(self, data: bytes, display_name: str) -> str:
        uploaded = self._client.files.upload(
            file=io.BytesIO(data),
            config=types.UploadFileConfig(display_name=display_name, mime_type='audio/mpeg')
        )
        return uploaded.uri

    def upload_jsonl(self, data: bytes, display_name: str) -> str:
        uploaded = self._client.files.upload(
            file=io.BytesIO(data),
            config=types.UploadFileConfig(display_name=display_name, mime_type='text/plain')
        )
        return uploaded.name

    def create_batch_job(self, model: str, file_name: str, webhook_url: str) -> object:
        return self._client.batches.create(
            model=model,
            src=file_name,
            config={
                "webhook_config": {
                    "uris": [webhook_url]
                }
            }
        )
