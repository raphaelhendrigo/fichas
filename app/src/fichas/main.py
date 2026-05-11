from __future__ import annotations

import json
import logging
from contextlib import asynccontextmanager
from datetime import UTC, datetime
from pathlib import Path

from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

from fichas.routes.api import router as api_router
from fichas.routes.web import router as web_router
from fichas.settings import settings
from fichas.storage import get_storage_backend


class JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        payload = {
            "time": datetime.now(UTC).isoformat().replace("+00:00", "Z"),
            "level": record.levelname,
            "name": record.name,
            "message": record.getMessage(),
        }
        if record.exc_info:
            payload["exc_info"] = self.formatException(record.exc_info)
        return json.dumps(payload, ensure_ascii=True)


def setup_logging():
    handler = logging.StreamHandler()
    handler.setFormatter(JsonFormatter())
    root = logging.getLogger()
    root.handlers = [handler]
    root.setLevel(settings.LOG_LEVEL)


setup_logging()


@asynccontextmanager
async def lifespan(app: FastAPI):
    if settings.STORAGE_BACKEND.lower() == "local":
        get_storage_backend()
    yield


app = FastAPI(title="Fichas TCM-SP", version="0.1.0", lifespan=lifespan)

base_path = settings.APP_BASE_PATH
app.include_router(web_router, prefix=base_path)
api_prefix = f"{base_path}/api/v1" if base_path else "/api/v1"
app.include_router(api_router, prefix=api_prefix)

static_dir = Path(__file__).resolve().parent / "static"
if static_dir.exists():
    static_prefix = f"{base_path}/static" if base_path else "/static"
    app.mount(static_prefix, StaticFiles(directory=static_dir), name="static")


@app.get("/healthz", include_in_schema=False)
def healthz() -> dict[str, str]:
    return {"status": "ok"}
