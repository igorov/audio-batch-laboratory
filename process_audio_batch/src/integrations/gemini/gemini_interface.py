from abc import ABC, abstractmethod


class GeminiInterface(ABC):

    @abstractmethod
    def upload_audio(self, data: bytes, display_name: str) -> str:
        """Sube un archivo de audio a la Files API y retorna su URI."""
        pass

    @abstractmethod
    def upload_jsonl(self, data: bytes, display_name: str) -> str:
        """Sube un archivo JSONL a la Files API y retorna su file_name."""
        pass

    @abstractmethod
    def create_batch_job(self, model: str, file_name: str, webhook_url: str) -> object:
        """Crea un batch job en Gemini usando un archivo de la Files API y retorna el objeto del job."""
        pass
