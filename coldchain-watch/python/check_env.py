"""Phase 0 check: Python can talk to Oracle. Run: python python/check_env.py"""
import os
import oracledb
from dotenv import load_dotenv

load_dotenv()
conn = oracledb.connect(
    user=os.getenv("DB_USER", "coldchain"),
    password=os.getenv("DB_PASSWORD", "ColdChain#2026"),
    dsn=os.getenv("DB_DSN", "localhost:1521/XEPDB1"),
)
with conn.cursor() as cur:
    cur.execute("SELECT USER, SYS_CONTEXT('USERENV','CON_NAME') FROM dual")
    print("Connected:", cur.fetchone())
conn.close()
