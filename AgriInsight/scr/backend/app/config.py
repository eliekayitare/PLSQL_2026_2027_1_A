"""Settings read from environment variables (or a .env file next to the project)."""
import os
from dataclasses import dataclass, field
from pathlib import Path

try:
    from dotenv import load_dotenv
    load_dotenv()
except ImportError:  # python-dotenv is optional
    pass

BACKEND_DIR = Path(__file__).resolve().parents[1]


def _flag(name: str, default: str = "0") -> bool:
    return os.getenv(name, default).strip().lower() in ("1", "true", "yes", "on")


def _list(name: str, default: str) -> list:
    return [x.strip() for x in os.getenv(name, default).split(",") if x.strip()]


@dataclass(frozen=True)
class Settings:
    # Oracle
    db_user: str = os.getenv("DB_USER", "AGRI_APP")
    db_password: str = os.getenv("DB_PASSWORD", "")
    db_dsn: str = os.getenv("DB_DSN", "localhost:1521/XEPDB1")
    db_schema: str = os.getenv("DB_SCHEMA", "AGRI")
    pool_min: int = int(os.getenv("DB_POOL_MIN", "1"))
    pool_max: int = int(os.getenv("DB_POOL_MAX", "5"))

    # login tokens
    jwt_secret: str = os.getenv("JWT_SECRET", "dev-only-secret-change-me-before-real-use-0123456789")
    token_minutes: int = int(os.getenv("TOKEN_MINUTES", "60"))

    # demo mode: made-up numbers, no Oracle needed (to look at the website only)
    demo_mode: bool = _flag("AGRI_DEMO")

    # website
    frontend_dir: Path = Path(os.getenv("FRONTEND_DIR", str(BACKEND_DIR.parent / "frontend")))
    cors_origins: list = field(default_factory=lambda: _list(
        "CORS_ORIGINS", "http://127.0.0.1:5500,http://localhost:5500"))

    # ChartBot (Ollama). Local Ollama: OLLAMA_HOST=http://localhost:11434 and no key.
    # Ollama cloud: OLLAMA_HOST=https://ollama.com and OLLAMA_API_KEY=<your key>.
    ollama_host: str = os.getenv("OLLAMA_HOST", "http://localhost:11434").rstrip("/")
    ollama_api_key: str = os.getenv("OLLAMA_API_KEY", "")
    ollama_model: str = os.getenv("OLLAMA_MODEL", "llama3.2")
    ollama_timeout: int = int(os.getenv("OLLAMA_TIMEOUT", "60"))
    chatbot_enabled: bool = _flag("CHATBOT_ENABLED", "1")


settings = Settings()
