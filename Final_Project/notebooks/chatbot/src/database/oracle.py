
import oracledb

from src.config import (
    AI_DB_USER,
    AI_DB_PASSWORD,
    AI_DB_DSN,
    REG_DB_USER,
    REG_DB_PASSWORD,
    REG_DB_DSN
)


def get_ai_connection():
    return oracledb.connect(
        user=AI_DB_USER,
        password=AI_DB_PASSWORD,
        dsn=AI_DB_DSN
    )


def get_registration_connection():
    return oracledb.connect(
        user=REG_DB_USER,
        password=REG_DB_PASSWORD,
        dsn=REG_DB_DSN
    )
