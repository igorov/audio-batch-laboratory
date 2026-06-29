from src.services.gemini_batch_service import GeminiBatchService


def handle_gemini_batch_webhook(batch_id: str, output_file_ref: str) -> dict:
    service = GeminiBatchService()
    return service.process_batch(batch_id=batch_id, output_file_ref=output_file_ref)
