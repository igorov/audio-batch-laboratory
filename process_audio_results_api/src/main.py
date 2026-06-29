import uvicorn
from fastapi import FastAPI

from src.routes.gemini_batch_router import router
from src.utils.logger import logger

app = FastAPI(
    title="Gemini Batch Webhook API",
    description="API para recibir y procesar los resultados de Gemini Batch Jobs.",
    version="1.0.0",
)

app.include_router(router)


if __name__ == "__main__":
    logger.info("Iniciando servidor en puerto 8080")
    uvicorn.run("src.main:app", host="0.0.0.0", port=8080, reload=False)
