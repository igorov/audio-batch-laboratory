import json

from decouple import config
from google import genai
from google.cloud import storage

from src.utils.logger import logger


def _parse_gcs_uri(uri: str) -> tuple[str, str]:
    without_scheme = uri[len("gs://"):]
    bucket, _, blob_path = without_scheme.partition("/")
    return bucket, blob_path


def _download_jsonl(file_ref: str) -> str:
    if file_ref.startswith("gs://"):
        bucket_name, blob_path = _parse_gcs_uri(file_ref)
        gcs_client = storage.Client()
        blob = gcs_client.bucket(bucket_name).blob(blob_path)
        return blob.download_as_text()

    gemini_client = genai.Client(api_key=config("GEMINI_API_KEY"))
    content = gemini_client.files.download(file=file_ref)
    return content.decode("utf-8")


def _process_line(record: dict) -> str:
    key = record.get("key", "unknown")

    if "response" in record:
        candidates = record["response"].get("candidates", [])
        text = ""
        if candidates:
            parts = candidates[0].get("content", {}).get("parts", [])
            text = parts[0].get("text", "") if parts else ""
        usage = record["response"].get("usageMetadata", {})
        logger.info(
            "Batch result: success",
            extra={
                "key": key,
                "text_preview": text[:200],
                "finish_reason": candidates[0].get("finishReason") if candidates else None,
                "total_tokens": usage.get("totalTokenCount"),
                "prompt_tokens": usage.get("promptTokenCount"),
                "candidates_tokens": usage.get("candidatesTokenCount"),
            },
        )
        return "success"

    if "error" in record:
        error = record["error"]
        logger.error(
            "Batch result: error",
            extra={
                "key": key,
                "error_code": error.get("code"),
                "error_message": error.get("message"),
            },
        )
        return "error"

    logger.warning("Batch result: unknown format", extra={"key": key, "raw": str(record)[:200]})
    return "unknown"


class GeminiBatchService:
    def process_batch(self, batch_id: str, output_file_ref: str) -> dict:
        logger.info("Downloading batch results", extra={"file_ref": output_file_ref})
        content = _download_jsonl(output_file_ref)

        lines = [line for line in content.splitlines() if line.strip()]
        successful = 0
        failed = 0

        for line in lines:
            result = _process_line(json.loads(line))
            if result == "success":
                successful += 1
            elif result == "error":
                failed += 1

        logger.info(
            "Batch processing complete",
            extra={
                "batch_id": batch_id,
                "total": len(lines),
                "successful": successful,
                "failed": failed,
            },
        )

        return {"processed": len(lines), "successful": successful, "failed": failed}
