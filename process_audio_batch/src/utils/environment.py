from decouple import config

class Environment:
    def __init__(self):
        self.gemini_api_key = config("GEMINI_API_KEY")
        self.gemini_model = config("GEMINI_MODEL", default="gemini-2.5-flash-lite")
        self.gcs_audio_bucket_name = config("GCS_AUDIO_BUCKET_NAME")
        self.webhook_url = config("WEBHOOK_URL")

    def get_gemini_api_key(self):
        return self.gemini_api_key

    def get_gemini_model(self):
        return self.gemini_model

    def get_gcs_audio_bucket_name(self):
        return self.gcs_audio_bucket_name

    def get_webhook_url(self):
        return self.webhook_url
