"""Oracle access for the website. Every user connects with THEIR OWN Oracle login,
so the roles and grants from script 04 decide what each person can do."""
import re
import oracledb
from config import AI_PASSWORD, AI_USER, DSN


def connect(username, password):
    return oracledb.connect(user=username, password=password, dsn=DSN)


def connect_ai():
    """The AI's own connection: views only, no write rights."""
    return oracledb.connect(user=AI_USER, password=AI_PASSWORD, dsn=DSN)


def rows(conn, sql, params=None):
    """Run a query and return a list of dicts with lower-case keys."""
    with conn.cursor() as cur:
        cur.execute(sql, params or {})
        cols = [c[0].lower() for c in cur.description]
        return [dict(zip(cols, r)) for r in cur.fetchall()]


def clean_error(exc):
    """Oracle adds ORA-06512 / ORA-04088 stack lines. Show only the first line,
    without the error code, so the user sees e.g. 'Sale refused: only 215 unit(s)...'"""
    first = str(exc).strip().splitlines()[0]
    m = re.match(r"ORA-\d{5}:\s*(.*)", first)
    return m.group(1) if m else first
