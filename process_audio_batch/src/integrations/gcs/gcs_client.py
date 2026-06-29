from google.cloud import storage

from src.integrations.gcs.gcs_interface import GcsInterface


class GcsClient(GcsInterface):

    def __init__(self):
        self._client = storage.Client()

    def list_audios(self, bucket: str, folder: str) -> list[str]:
        audio_bucket = self._client.bucket(bucket)
        blobs = audio_bucket.list_blobs(prefix=f"{folder}/")
        return [
            b.name.split("/")[-1].replace(".mp3", "")
            for b in blobs
            if b.name.endswith(".mp3")
        ]

    def download_audio(self, bucket: str, folder: str, audio_id: str) -> bytes:
        blob = self._client.bucket(bucket).blob(f"{folder}/{audio_id}.mp3")
        return blob.download_as_bytes()

    def move_audio(self, bucket: str, src_folder: str, dest_folder: str, audio_id: str) -> None:
        audio_bucket = self._client.bucket(bucket)
        src_blob = audio_bucket.blob(f"{src_folder}/{audio_id}.mp3")
        dest_name = f"{dest_folder}/{audio_id}.mp3"
        audio_bucket.copy_blob(src_blob, audio_bucket, dest_name)
        src_blob.delete()
