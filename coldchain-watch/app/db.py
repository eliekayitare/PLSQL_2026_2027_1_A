"""Database helpers for the website. The website talks to Oracle ONLY through
PL/SQL procedures (call_proc / call_func) and read-only SELECTs (query)."""
import os
import oracledb
from dotenv import load_dotenv

load_dotenv()


class RuleError(Exception):
    """A business rule (or any database error) with a message we can show on the page."""


def connect():
    return oracledb.connect(
        user=os.getenv("DB_USER", "coldchain"),
        password=os.getenv("DB_PASSWORD", "ColdChain#2026"),
        dsn=os.getenv("DB_DSN", "localhost:1521/XEPDB1"),
    )


def _first_line(exc):
    """Oracle errors look like 'ORA-20041: text' + extra ORA-06512 lines. Keep line 1."""
    err = exc.args[0] if exc.args else exc
    text = getattr(err, "message", None) or str(err)
    return text.strip().splitlines()[0]


def call_func(name, return_type, *args):
    """Call a PL/SQL function, e.g. call_func('pkg_security.login', int, user, pw)."""
    try:
        with connect() as conn:
            return conn.cursor().callfunc(name, return_type, list(args))
    except oracledb.DatabaseError as e:
        raise RuleError(_first_line(e))


def call_proc(name, *args, **kwargs):
    """Call a PL/SQL procedure. Returns the lines it printed with DBMS_OUTPUT
    (the success messages). A broken rule raises RuleError with the Oracle message.
    Optional parameters are passed by name, e.g. p_reading_time=..."""
    try:
        with connect() as conn:
            cur = conn.cursor()
            cur.callproc("dbms_output.enable", [None])
            cur.callproc(name, list(args), kwargs or None)
            lines = []
            line, status = cur.var(str), cur.var(int)
            while True:
                cur.callproc("dbms_output.get_line", (line, status))
                if status.getvalue() != 0:
                    break
                lines.append(line.getvalue())
            return lines
    except oracledb.DatabaseError as e:
        raise RuleError(_first_line(e))


def query(sql, params=None):
    """Run a SELECT and return a list of dicts (column names in lower case)."""
    try:
        with connect() as conn:
            cur = conn.cursor()
            cur.execute(sql, params or {})
            cols = [d[0].lower() for d in cur.description]
            return [dict(zip(cols, row)) for row in cur.fetchall()]
    except oracledb.DatabaseError as e:
        raise RuleError(_first_line(e))
