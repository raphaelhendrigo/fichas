from __future__ import annotations

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=(".env", "../.env"), env_file_encoding="utf-8", extra="ignore")

    DATABASE_URL: str = "postgresql+psycopg://fichas:fichas@db:5432/fichas"
    SECRET_KEY: str = "change-me"
    APP_ENV: str = "development"
    APP_HOST: str = "0.0.0.0"
    APP_PORT: int = 8080
    FRONTEND_PORT: int | None = None
    DATA_DIR: str = "./data"
    UPLOAD_DIR: str = "./data/uploads"
    EXPORT_DIR: str = "./data/exports"
    STORAGE_BACKEND: str = "local"
    LOCAL_STORAGE_PATH: str = "./data/uploads"
    GCS_BUCKET: str | None = None

    ADMIN_SEED_EMAIL: str = "admin@tcm.sp.gov.br"
    ADMIN_SEED_PASSWORD: str = "admin123"

    LOG_LEVEL: str = "INFO"
    COOKIE_SECURE: bool = False
    SESSION_EXPIRES_SECONDS: int = 60 * 60 * 12
    PAGINATION_PAGE_SIZE: int = 20
    PAGINATION_MAX_PAGE_SIZE: int = 100
    APP_BASE_PATH: str = ""

    @field_validator("APP_BASE_PATH", mode="before")
    @classmethod
    def normalize_base_path(cls, v):
        if v is None:
            return ""
        value = str(v).strip()
        if value in ("", "/"):
            return ""
        if not value.startswith("/"):
            value = "/" + value
        return value.rstrip("/")


settings = Settings()
