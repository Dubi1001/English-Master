from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    database_url: str = "postgresql+asyncpg://english_master:change-this-password@localhost:5432/english_master"
    redis_url: str = "redis://localhost:6379/0"
    ollama_base_url: str = "http://localhost:11434"
    ollama_model: str = "qwen2.5:3b"
    # Require an explicit secret from the environment; never sign tokens with a public default.
    secret_key: str = Field(min_length=32)
    access_token_minutes: int = 10080

    @field_validator("secret_key")
    @classmethod
    def reject_placeholder_secret(cls, value: str) -> str:
        lowered = value.lower()
        placeholders = ("replace-with", "replace_with", "replace-this", "replace_this",
                        "change-this", "change_this")
        if any(marker in lowered for marker in placeholders):
            raise ValueError("SECRET_KEY is still a placeholder; generate a unique random secret")
        return value

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")


settings = Settings()
