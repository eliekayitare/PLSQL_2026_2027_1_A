"""
db.py - every Oracle access of the website goes through this file.
The website logs in as CHATBOT_APP, which can only SELECT from views and EXECUTE ACTIONS_PKG.
"""
import datetime
import decimal
import os

import oracledb
from dotenv import load_dotenv

load_dotenv()
MAX_ROWS = 200          # most rows returned to the page for one query


def _set_schema(conn, requested_tag):
    # Look up names in FINAL_PROJECT (no extra rights, only where names are looked up)
    conn.current_schema = 'FINAL_PROJECT'


pool = oracledb.create_pool(user='chatbot_app', password=os.environ['ORACLE_PASSWORD'],
                            dsn=os.getenv('ORACLE_DSN', 'localhost:1521/XEPDB1'),
                            min=1, max=4, session_callback=_set_schema)


def runnable_sql(sql, binds):
    """The exact query with the bind values written in, so it can be pasted into SQL Developer."""
    for name in sorted(binds, key=len, reverse=True):      # :start_year before :start
        value = binds[name]
        literal = str(value) if isinstance(value, (int, float)) else "'" + str(value).replace("'", "''") + "'"
        sql = sql.replace(':' + name, literal)
    return ' '.join(sql.split()) + ';'


def _clean(value):
    """Turns Oracle values into plain JSON-friendly values."""
    if isinstance(value, (datetime.datetime, datetime.date)):
        return value.strftime('%d-%b-%Y %H:%M')
    if isinstance(value, decimal.Decimal):
        return float(value)
    return value


def select(sql, binds=None):
    """Runs one SELECT on the views. Returns (columns, rows as dicts, runnable SQL)."""
    binds = binds or {}
    with pool.acquire() as conn, conn.cursor() as cur:
        cur.execute(sql, binds)
        cols = [c[0].lower() for c in cur.description]
        rows = [dict(zip(cols, map(_clean, r))) for r in cur.fetchmany(MAX_ROWS)]
    return cols, rows, runnable_sql(sql, binds)


def call_action(procedure, args, out_number=False):
    """Runs one ACTIONS_PKG procedure. Returns the OUT number if the procedure has one.
    Business-rule errors (ORA-20xxx) are raised as oracledb.DatabaseError for the caller to show."""
    with pool.acquire() as conn, conn.cursor() as cur:
        out = cur.var(oracledb.NUMBER) if out_number else None
        cur.callproc('actions_pkg.' + procedure, args + ([out] if out_number else []))
        return int(out.getvalue()) if out_number else None
