from abc import ABC, abstractmethod


class GcsInterface(ABC):

    @abstractmethod
    def list_audios(self, bucket: str, folder: str) -> list[str]:
        """Retorna lista de IDs de audio (sin extensión .mp3) en bucket/folder/."""
        pass

    @abstractmethod
    def download_audio(self, bucket: str, folder: str, audio_id: str) -> bytes:
        """Descarga bucket/folder/audio_id.mp3 y retorna sus bytes."""
        pass

    @abstractmethod
    def move_audio(self, bucket: str, src_folder: str, dest_folder: str, audio_id: str) -> None:
        """Mueve bucket/src_folder/audio_id.mp3 → bucket/dest_folder/audio_id.mp3."""
        pass
