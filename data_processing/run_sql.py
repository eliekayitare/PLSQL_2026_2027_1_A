#!/usr/bin/env python3
"""Run one PL/SQL block as HCA_OWNER and print DBMS_OUTPUT.   python data_processing/run_sql.py "BEGIN pkg_synth.generate(300); END;" """
import sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from hca_config import connect
conn = connect(); cur = conn.cursor(); cur.callproc("dbms_output.enable")
cur.execute(sys.argv[1]); conn.commit()
chunk = cur.arrayvar(str, 500); num = cur.var(int); num.setvalue(0, 500)
cur.execute("BEGIN DBMS_OUTPUT.GET_LINES(:l, :n); END;", l=chunk, n=num)
print("\n".join((chunk.getvalue() or [])[: num.getvalue()])); print("OK")
