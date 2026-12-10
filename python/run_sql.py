"""
python python/run_sql.py sql/01_tables.sql
  python python/run_sql.py --admin sql/00_admin_setup.sql      (connects as SYSTEM)

Statements end with ';'. PL/SQL (CREATE PACKAGE/TRIGGER/..., DECLARE, BEGIN) ends with a line containing only '/'.
Lines starting with PROMPT are printed; SET/SPOOL/WHENEVER lines are ignored. DBMS_OUTPUT is shown after each statement.
Errors are printed and the run continues (like SQL Developer); compile errors are listed at the end.

Hacked together so I don't have to open SQL Developer. Works for the SQL files
in this repo; don't trust it for arbitrary SQL.
"""
import re
import sys
import oracledb
from db import get_conn, get_output

PLSQL_START = re.compile(
    r"^(CREATE (OR REPLACE )?(EDITIONABLE )?(PACKAGE|PROCEDURE|FUNCTION|TRIGGER|TYPE)\b|DECLARE\b|BEGIN\b)")


def split_statements(text):
    stmts, buf, plsql = [], [], False
    for line in text.splitlines():
        s = line.strip()
        if not buf:
            if not s or s.startswith("--"):
                continue
            up = re.sub(r"\s+", " ", s.upper())
            if up.startswith("PROMPT"):
                stmts.append(("PROMPT", s[6:].strip()))
                continue
            # SET/SPOOL/WHENEVER are silently ignored.
            # If your .sql needs them, run it in SQL Developer instead.
            if up.startswith(("SET ", "SPOOL", "WHENEVER")):
                continue
            plsql = bool(PLSQL_START.match(up))
        if plsql:
            if s == "/":
                stmts.append(("SQL", "\n".join(buf)))
                buf = []
            else:
                buf.append(line)
        else:
            if s.startswith("--"):
                continue
            buf.append(line)
            if s.endswith(";"):
                stmts.append(("SQL", "\n".join(buf).rstrip().rstrip(";")))
                buf = []
    if buf:
        stmts.append(("SQL", "\n".join(buf).rstrip().rstrip(";")))
    return stmts


def main():
    args = sys.argv[1:]
    admin = "--admin" in args
    files = [a for a in args if not a.startswith("--")]
    if not files:
        sys.exit(__doc__)

    conn = get_conn("admin" if admin else "app")
    cur = conn.cursor()
    cur.callproc("dbms_output.enable", [None])
    errors = 0

    for f in files:
        print(f"\n##### {f}")
        for kind, stmt in split_statements(open(f, encoding="utf-8").read()):
            if kind == "PROMPT":
                print(f"\n{stmt}")
                continue
            try:
                cur.execute(stmt)
                if cur.description:
                    cols = [d[0] for d in cur.description]
                    rows = cur.fetchmany(50)
                    print(" | ".join(cols))
                    for r in rows:
                        print(" | ".join("" if v is None else str(v) for v in r))
                if cur.warning:
                    print("WARNING:", cur.warning.message)
            except oracledb.DatabaseError as e:
                errors += 1
                print("ERROR:", str(e.args[0]).strip(), "\n  in:", stmt.strip().splitlines()[0][:100])
            for line in get_output(cur):
                print(line)
        conn.commit()

    if not admin:
        # as SYSTEM we can't see BLOOD_BANK's user_errors, so skip this part
        cur.execute("SELECT name, type, line, text FROM user_errors ORDER BY name, sequence")
        errs = cur.fetchall()
        if errs:
            print("\n===== COMPILE ERRORS =====")
            for r in errs:
                print(f"{r[0]} ({r[1]}) line {r[2]}: {r[3].strip()}")

    print(f"\nDone. {errors} statement error(s).")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()