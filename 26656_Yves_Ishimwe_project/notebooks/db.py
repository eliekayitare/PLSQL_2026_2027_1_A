"""Shared Oracle connection helpers for the notebooks.
Set DB_USER, DB_PASSWORD, DB_DSN (and DB_RO_USER / DB_RO_PASSWORD for the AI) as environment variables."""
import os
import oracledb
import pandas as pd


def conn(ro=False):
    if ro:
        user = os.getenv("DB_RO_USER", "mindcheck_ro")
        pw = os.getenv("DB_RO_PASSWORD", "ReadOnly_2026")
    else:
        user = os.getenv("DB_USER", "mindcheck")
        pw = os.getenv("DB_PASSWORD")
    c = oracledb.connect(user=user, password=pw,
                         dsn=os.getenv("DB_DSN", "localhost:1521/FREEPDB1"))
    if ro:
        c.cursor().execute("ALTER SESSION SET CURRENT_SCHEMA = MINDCHECK")
    return c


def query(sql, params=None, ro=False):
    with conn(ro) as c:
        cur = c.cursor()
        cur.execute(sql, params or {})
        cols = [d[0].lower() for d in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=cols)
