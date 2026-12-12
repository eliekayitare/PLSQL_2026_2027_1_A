import os
import oracledb

dsn = os.environ.get("HCA_DSN", "localhost:1521/xepdb1")
conn = oracledb.connect(user="SYS", password="1234", dsn=dsn, mode=oracledb.SYSDBA)
cur = conn.cursor()

sql = (
"SELECT text FROM all_source "
"WHERE owner = 'HCA_OWNER' AND name = 'PKG_DATA_CLEAN' "
"ORDER BY type, line"
)
cur.execute(sql)
rows = cur.fetchall()
text = "".join(r[0] for r in rows)

with open("pkg_data_clean_source.sql", "w", encoding="utf-8") as f:
f.write(text)

cur.execute("SELECT name, type, line, text FROM all_errors WHERE owner = 'HCA_OWNER'")
errs = cur.fetchall()
print("Lignes exportees:", len(rows), "| Erreurs compilation:", len(errs))
for e in errs:
print(e)
