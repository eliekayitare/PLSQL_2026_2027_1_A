"""
db.py - the ONLY place where the website talks to Oracle.

The website never runs INSERT / UPDATE / DELETE itself and contains no
business rules: it only calls the PL/SQL packages (sender_pkg,
officer_pkg, admin_pkg, ...) and shows what they return - including
their error messages.
"""
import os
import re

import oracledb
import pandas as pd

DB_USER = os.getenv("REMIT_DB_USER", "remit_app")
DB_PASSWORD = os.getenv("REMIT_DB_PASSWORD", "Remit2026")
DB_DSN = os.getenv("REMIT_DB_DSN", "localhost:1521/XEPDB1")

_pool = None


def pool():
    """One small connection pool for the whole website (thin mode, no
    Oracle client install needed)."""
    global _pool
    if _pool is None:
        _pool = oracledb.create_pool(user=DB_USER, password=DB_PASSWORD,
                                     dsn=DB_DSN, min=1, max=4, increment=1)
    return _pool


class RuleError(Exception):
    """An error raised by PL/SQL (business rule, access denied ...)."""

    def __init__(self, code, message):
        super().__init__(message)
        self.code = code
        self.message = message


def _clean_error(exc):
    """Turn 'ORA-20010: Rule 5: ... ORA-06512: at ...' into
    (20010, 'Rule 5: ...'). Only the first message is kept."""
    text = str(exc)
    m = re.search(r"ORA-(\d{5}): (.*?)(?:\nORA-|\Z)", text, re.S)
    if m:
        return int(m.group(1)), m.group(2).strip()
    return 0, text.strip()


def call(proc, args, outs=()):
    """Call a procedure. `outs` lists the Python types of the OUT
    parameters that come after `args` (str, int, float or 'cursor').
    Returns a list with the OUT values (cursors as DataFrames)."""
    with pool().acquire() as con:
        cur = con.cursor()
        out_vars = []
        for t in outs:
            if t == "cursor":
                out_vars.append(cur.var(oracledb.DB_TYPE_CURSOR))
            else:
                out_vars.append(cur.var(t))
        try:
            cur.callproc(proc, list(args) + out_vars)
        except oracledb.DatabaseError as exc:
            code, msg = _clean_error(exc)
            raise RuleError(code, msg) from None

        results = []
        for t, v in zip(outs, out_vars):
            val = v.getvalue()
            if t == "cursor":
                cols = [d[0].lower() for d in val.description]
                results.append(pd.DataFrame(val.fetchall(), columns=cols))
            else:
                results.append(val)
        return results


def query_cursor(proc, args):
    """Call a procedure whose last parameter is one OUT SYS_REFCURSOR."""
    return call(proc, args, outs=("cursor",))[0]


def login(username, password):
    user_id, role, full_name = call("sec_pkg.login", [username, password],
                                    outs=(int, str, str))
    return {"user_id": user_id, "role": role, "full_name": full_name,
            "username": username.strip().lower()}
