import os, oracledb

c = oracledb.connect(
user="SYS",
password="1234",
dsn=os.environ.get("HCA_DSN", "localhost:1521/xepdb1"),
mode=oracledb.SYSDBA,
)
cur = c.cursor()

cur.execute("""
SELECT text
FROM all_source
WHERE owner = 'HCA_OWNER' AND name = 'PKG_DATA_CLEAN'
ORDER BY type, line
""")
src = "".join(line for (line,) in cur.fetchall())
with open("pkg_data_clean_source.sql", "w", encoding="utf-8") as f:
f.write(src)

print("=== ALL_ERRORS ===")
cur.execute("SELECT name, type, line, position, text FROM all_errors WHERE owner = 'HCA_OWNER'")
for r in cur.fetchall():
print(r)

print("\n=== LIGNES CLES (LOAD_ERROR / REJECT / UNPIVOT / EXCEPTION) ===")
keywords = ("LOAD_ERROR", "REJECT", "ACCEPTED", "UNPIVOT", "EXCEPTION", "RAISE", "WHEN ", "INSERT")
for idx, line in enumerate(src.splitlines(), 1):
up = line.upper()
if any(k in up for k in keywords):
    print(f"{idx}: {line}")
