from pydantic_settings import BaseSettings, SettingsConfigDict

class Settings(BaseSettings):
    database_url: str = "postgresql+asyncpg://english_master:change-this-password@localhost:5432/english_master"
    redis_url: str = "redis://localhost:6379/0"
    ollama_base_url: str = "http://localhost:11434"
    ollama_model: str = "qwen2.5:3b"
    secret_key: str = "replace-this-development-secret-before-deployment"
    access_token_minutes: int = 10080
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

settings = Settings()
