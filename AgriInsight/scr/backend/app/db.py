"""Oracle access for the API.

Every request borrows a pooled AGRI_APP connection, tells the database which
application user it is acting for (AGRI_SEC_PKG.SET_ACTOR), runs package calls,
and clears the user again. Role checks and auditing happen inside the database.
"""
import re
from contextlib import contextmanager
from decimal import Decimal
from datetime import date, datetime
from typing import Any, Callable, Optional

import oracledb

from .config import settings


class AppDbError(Exception):
    """A database error with its Oracle number (e.g. 20101) and a clean message."""

    def __init__(self, code: int, message: str):
        super().__init__(message)
        self.code = code
        self.message = message


def _clean(message: str) -> str:
    # 'ORA-20101: Access denied ...\nORA-06512: at ...' -> 'Access denied ...'
    first = message.split("\n")[0]
    return re.sub(r"^ORA-\d+:\s*", "", first).strip()


def rows(cursor) -> list[dict]:
    """Fetch all rows of a cursor as a list of dicts with lower-case keys."""
    names = [d[0].lower() for d in cursor.description]
    out = []
    for r in cursor.fetchall():
        item = {}
        for k, v in zip(names, r):
            if isinstance(v, Decimal):
                v = int(v) if v == v.to_integral_value() else float(v)
            elif isinstance(v, (datetime, date)):
                v = v.isoformat()
            elif isinstance(v, oracledb.LOB):
                v = v.read()
            item[k] = v
        out.append(item)
    return out


class Database:
    def __init__(self):
        self.pool: Optional[oracledb.ConnectionPool] = None

    def _init_session(self, connection, requested_tag):
        # use AGRI's objects without the "AGRI." prefix
        connection.cursor().execute(f"ALTER SESSION SET CURRENT_SCHEMA = {settings.db_schema}")

    def open(self):
        self.pool = oracledb.create_pool(
            user=settings.db_user, password=settings.db_password, dsn=settings.db_dsn,
            min=settings.pool_min, max=settings.pool_max, increment=1,
            session_callback=self._init_session)

    def close(self):
        if self.pool is not None:
            self.pool.close(force=True)

    @contextmanager
    def cursor_as(self, username: Optional[str]):
        """Cursor acting for an application user (None = no user, e.g. login/registration)."""
        if self.pool is None:
            raise AppDbError(0, "Database pool is not open")
        try:
            with self.pool.acquire() as conn:
                cur = conn.cursor()
                if username:
                    cur.callproc("AGRI_SEC_PKG.SET_ACTOR", [username])
                try:
                    yield cur
                finally:
                    if username:
                        cur.callproc("AGRI_SEC_PKG.CLEAR_ACTOR")
        except oracledb.DatabaseError as e:
            err = e.args[0]
            raise AppDbError(getattr(err, "code", 0), _clean(getattr(err, "message", str(e)))) from e

    def run(self, username: Optional[str], fn: Callable[[Any], Any]) -> Any:
        with self.cursor_as(username) as cur:
            return fn(cur)

    # ---- helpers used by the routes ---------------------------------------------
    def report(self, username: str, function: str, args: list) -> list[dict]:
        """Call an AGRI_REPORT_PKG / AGRI_ML_PKG function that returns a ref cursor."""
        def call(cur):
            rc = cur.callfunc(function, oracledb.DB_TYPE_CURSOR, args)
            return rows(rc)
        return self.run(username, call)

    def query(self, username: Optional[str], sql: str, params: Optional[dict] = None) -> list[dict]:
        def call(cur):
            cur.execute(sql, params or {})
            return rows(cur)
        return self.run(username, call)

    def proc_with_out(self, username: Optional[str], procedure: str, args: list, out_types: list) -> list:
        """Call a procedure whose last parameters are OUT; returns the OUT values."""
        def call(cur):
            outs = [cur.var(t) for t in out_types]
            cur.callproc(procedure, args + outs)
            vals = [o.getvalue() for o in outs]
            return [int(v) if isinstance(v, (Decimal, float)) and float(v).is_integer() else v for v in vals]
        return self.run(username, call)

    def scalar(self, username: Optional[str], function: str, args: list, return_type=None):
        """Call a package function that returns one value (a number by default)."""
        def call(cur):
            v = cur.callfunc(function, return_type or oracledb.DB_TYPE_NUMBER, args)
            return int(v) if isinstance(v, (Decimal, float)) and float(v).is_integer() else v
        return self.run(username, call)

    def proc(self, username: Optional[str], procedure: str, args: list) -> None:
        self.run(username, lambda cur: cur.callproc(procedure, args))


db = Database()


def get_db() -> Database:
    return db
