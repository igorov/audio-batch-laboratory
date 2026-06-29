from typing import Optional

from fastapi import APIRouter, HTTPException, Request
from pydantic import BaseModel

from src.controllers.gemini_batch_controller import handle_gemini_batch_webhook
from src.utils.logger import logger

router = APIRouter()


class BatchWebhookData(BaseModel):
    id: str
    output_file_uri: Optional[str] = None


class BatchWebhookRequest(BaseModel):
    type: str
    id: Optional[str] = None
    data: BatchWebhookData


class BatchWebhookResponse(BaseModel):
    status: str
    processed: int


@router.post("/api/gemini/batch/webhook", response_model=BatchWebhookResponse, tags=["gemini-batch"])
def gemini_batch_webhook(request: BatchWebhookRequest) -> BatchWebhookResponse:
    logger.info(
        "Gemini batch webhook received",
        extra={"batch_id": request.data.id, "event_type": request.type, "event_id": request.id},
    )

    if request.type != "batch.succeeded":
        logger.warning("Ignoring unsupported event type", extra={"event_type": request.type})
        raise HTTPException(status_code=400, detail=f"Unsupported event type: {request.type}")

    file_ref = request.data.output_file_uri
    if not file_ref:
        logger.warning("No output file reference in webhook payload", extra={"batch_id": request.data.id})
        return BatchWebhookResponse(status="ok", processed=0)

    result = handle_gemini_batch_webhook(
        batch_id=request.data.id,
        output_file_ref=file_ref,
    )

    return BatchWebhookResponse(status="ok", processed=result["processed"])


@router.post("/api/gemini/batch/webhook/debug", tags=["gemini-batch"])
async def gemini_batch_webhook_debug(request: Request) -> dict:
    headers = dict(request.headers)
    body = await request.json()
    logger.info("DEBUG webhook payload", extra={"headers": headers, "body": body})
    return {"status": "ok"}
