"""Settings read from environment variables (or a .env file next to the project)."""
import os
from dataclasses import dataclass

try:
    from dotenv import load_dotenv
    load_dotenv()
except ImportError:  # python-dotenv is optional
    pass


@dataclass(frozen=True)
class Settings:
    db_user: str = os.getenv("DB_USER", "AGRI_APP")
    db_password: str = os.getenv("DB_PASSWORD", "")
    db_dsn: str = os.getenv("DB_DSN", "localhost:1521/XEPDB1")
    db_schema: str = os.getenv("DB_SCHEMA", "AGRI")
    jwt_secret: str = os.getenv("JWT_SECRET", "dev-only-secret-change-me-before-real-use-0123456789")
    token_minutes: int = int(os.getenv("TOKEN_MINUTES", "60"))
    pool_min: int = int(os.getenv("DB_POOL_MIN", "1"))
    pool_max: int = int(os.getenv("DB_POOL_MAX", "5"))


settings = Settings()
