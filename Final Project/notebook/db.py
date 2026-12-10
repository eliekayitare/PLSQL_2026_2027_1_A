"""Database helpers. The website only calls PL/SQL packages and reads tables/views.
No business rule is written in Python: every rule lives in Oracle."""
import os
import re
import oracledb
import pandas as pd

DSN = os.environ.get("FOOD_DSN", "localhost:1521/XEPDB1")


def app_conn():
    """Connection of the application schema (owner of the PL/SQL packages)."""
    return oracledb.connect(user=os.environ.get("FOOD_USER", "food_afford"),
                            password=os.environ["FOOD_AFFORD_PWD"], dsn=DSN)


def ai_conn():
    """Read-only connection used ONLY by the AI feature (SELECT on v_ai_* views)."""
    return oracledb.connect(user="ai_reader",
                            password=os.environ.get("AI_READER_PWD", "AiRead2026x"), dsn=DSN)


def q(sql, params=None):
    """Run a SELECT and return a DataFrame with lower-case column names."""
    with app_conn() as c:
        cur = c.cursor()
        cur.execute(sql, params or {})
        cols = [d[0].lower() for d in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=cols)


def call(proc, args, outs=()):
    """Call a PL/SQL procedure. outs = Python types of its OUT parameters (int or str).
    Returns the OUT values. Oracle errors (ORA-20xxx) are raised to the caller."""
    with app_conn() as c:
        cur = c.cursor()
        out_vars = [cur.var(t) for t in outs]
        cur.callproc(proc, list(args) + out_vars)
        c.commit()
        return [v.getvalue() for v in out_vars]


def callfunc(func, return_type, args):
    with app_conn() as c:
        cur = c.cursor()
        return cur.callfunc(func, return_type, list(args))


def clean_error(e):
    """Show our own PL/SQL message (ORA-20xxx), not the raw Oracle stack."""
    msg = str(e.args[0]) if getattr(e, "args", None) else str(e)
    for line in msg.splitlines():
        m = re.search(r"ORA-(20\d{3}):\s*(.*)", line.strip())
        if m:
            return f"{m.group(2).strip()}  (ORA-{m.group(1)})"
    first = [l.strip() for l in msg.splitlines() if l.strip()]
    return first[0] if first else msg
