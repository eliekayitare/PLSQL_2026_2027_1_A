"""Shared helpers: connection, calling PL/SQL procedures, capturing DBMS_OUTPUT, friendly ORA-200xx messages."""
import os
import re
import oracledb

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def _load_env():
    # tiny .env loader (avoids pulling in python-dotenv just for 4 vars)
    path = os.path.join(ROOT, ".env")
    if os.path.exists(path):
        for line in open(path, encoding="utf-8"):
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                k, v = line.split("=", 1)
                os.environ.setdefault(k.strip(), v.strip().strip('"'))


_load_env()
DSN = os.getenv("DB_DSN", "localhost:1521/XEPDB1")


def get_conn(role="app"):
    """role: 'app' (BLOOD_BANK owner), 'ai' (read-only AI_READER) or 'admin' (SYSTEM)."""
    if role == "ai":
        user, pw = os.getenv("AI_USER", "ai_reader"), os.getenv("AI_PASSWORD", "ChangeMe_456")
    elif role == "admin":
        user, pw = os.getenv("ADMIN_USER", "system"), os.getenv("ADMIN_PASSWORD", "")
    else:
        user, pw = os.getenv("DB_USER", "blood_bank"), os.getenv("DB_PASSWORD", "ChangeMe_123")
    conn = oracledb.connect(user=user, password=pw, dsn=DSN)
    if role == "ai":
        # AI_READER has no objects of its own; the views live under BLOOD_BANK
        conn.cursor().execute("ALTER SESSION SET CURRENT_SCHEMA = BLOOD_BANK")
    return conn


def get_output(cur):
    """Return and clear everything the PL/SQL code printed with DBMS_OUTPUT."""
    lines = []
    line_var = cur.var(str, 32767)
    status_var = cur.var(int)
    while True:
        cur.callproc("dbms_output.get_line", (line_var, status_var))
        if status_var.getvalue() != 0:
            break
        lines.append(line_var.getvalue())
    return lines


def call_proc(conn, name, args):
    """Call a PL/SQL procedure. Use the string 'OUT' for an OUT NUMBER parameter.
    Returns (out_values, printed_lines). Raises oracledb.DatabaseError on ORA- errors.

    The 'OUT' sentinel is a hack - if you ever have more than one OUT param of a
    different type, switch to a (name, type) tuple. Not needed for this project.
    """
    cur = conn.cursor()
    cur.callproc("dbms_output.enable", [None])
    real, outs = [], []
    for a in args:
        if a == "OUT":
            v = cur.var(int)
            outs.append(v)
            real.append(v)
        else:
            real.append(a)
    try:
        cur.callproc(name, real)
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    return [o.getvalue() for o in outs], get_output(cur)


def friendly_error(exc):
    """Show our own message (ORA-200xx) instead of the raw Oracle error stack.
    We raise ORA-20001..ORA-20021 - see pkg_rules.
    """
    text = str(exc.args[0]) if exc.args else str(exc)
    m = re.search(r"ORA-200\d\d: (.*?)(?:\nORA-\d+|$)", text, re.S)
    return m.group(1).strip() if m else text