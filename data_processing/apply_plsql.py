#!/usr/bin/env python3
"""Compile PL/SQL units from a .sql file by sending the text EXACTLY as written to Oracle (no SQL Developer paste/splitting).
   python data_processing/apply_plsql.py database/packages/08_pkg_synth.sql
Units are separated by a line containing only '/'. Only CREATE OR REPLACE ... / BEGIN ... / DECLARE ... units are executed.
Afterwards it prints USER_ERRORS for the compiled objects (empty = success). Env: HCA_DSN, HCA_OWNER_PASSWORD."""
import re, sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))

def split_units(text):
    units = []
    for raw in re.split(r"(?m)^/[ \t]*$", text):
        lines = [l for l in raw.strip().splitlines()]
        while lines and re.match(r"(?i)^\s*(set\s|prompt\b|show\s|--|spool\b)", lines[0]) or (lines and not lines[0].strip()):
            lines.pop(0)
        u = "\n".join(lines).strip()
        if re.match(r"(?is)^(create\s+or\s+replace\s|begin\b|declare\b)", u): units.append(u)
    return units

def main(path):
    from hca_config import connect
    units = split_units(pathlib.Path(path).read_text(encoding="utf-8"))
    print(f"{len(units)} PL/SQL unit(s) found in {path}")
    conn = connect(); cur = conn.cursor(); names = set()
    for u in units:
        m = re.match(r"(?is)create\s+or\s+replace\s+(?:editionable\s+)?(package\s+body|package|procedure|function|trigger)\s+(\w+)", u)
        label = f"{m.group(1).upper()} {m.group(2).upper()}" if m else "anonymous block"
        cur.execute(u); print("ran:", label)
        if m: names.add(m.group(2).upper())
    bad = False
    for n in sorted(names):
        cur.execute("SELECT type, line, position, text FROM user_errors WHERE name = :n ORDER BY type, sequence", n=n)
        for t, line, pos, text in cur.fetchall(): bad = True; print(f"ERROR {n} {t} line {line}:{pos}  {text}")
        cur.execute("SELECT object_type, status FROM user_objects WHERE object_name = :n ORDER BY object_type", n=n)
        print(n, [f"{a}={b}" for a, b in cur.fetchall()])
    print("RESULT:", "ERRORS - send the lines above" if bad else "compiled with no errors")

if __name__ == "__main__":
    main(sys.argv[1])
