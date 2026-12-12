import os
import oracledb

path = "database/packages/06_pkg_data_clean.sql"
with open(path, "r", encoding="utf-8") as f:
txt = f.read()

old = """          FORALL i IN 1 .. p_n SAVE EXCEPTIONS
        INSERT INTO unhcr_population (batch_id, data_year, coa_country_id, coo_country_id, population_type, population_value)
        VALUES (p_batch_id, p_year(i), p_coa_id(i), p_coo_id(i), p_type(i), p_val(i));"""

new = """          FORALL i IN 1 .. p_n SAVE EXCEPTIONS
        MERGE INTO unhcr_population u
        USING (
          SELECT p_batch_id AS batch_id,
                 p_year(i) AS data_year,
                 p_coa_id(i) AS coa_country_id,
                 p_coo_id(i) AS coo_country_id,
                 p_type(i) AS population_type,
                 p_val(i) AS population_value
          FROM dual
        ) s
           ON (u.data_year = s.data_year
               AND u.coa_country_id = s.coa_country_id
               AND u.coo_country_id = s.coo_country_id
               AND u.population_type = s.population_type)
        WHEN MATCHED THEN
          UPDATE SET u.batch_id = s.batch_id,
                     u.population_value = s.population_value
        WHEN NOT MATCHED THEN
          INSERT (batch_id, data_year, coa_country_id, coo_country_id, population_type, population_value)
          VALUES (s.batch_id, s.data_year, s.coa_country_id, s.coo_country_id, s.population_type, s.population_value);"""

assert old in txt, "Bloc INSERT introuvable dans 06_pkg_data_clean.sql"
txt2 = txt.replace(old, new, 1)

with open(path, "w", encoding="utf-8") as f:
f.write(txt2)

dsn = os.environ.get("HCA_DSN", "localhost:1521/xepdb1")
conn = oracledb.connect(user="SYS", password="1234", dsn=dsn, mode=oracledb.SYSDBA)
cur = conn.cursor()
cur.execute("ALTER SESSION SET CURRENT_SCHEMA = HCA_OWNER")

for block in txt2.split("\n/\n"):
stmt = block.strip()
if stmt:
    cur.execute(stmt)

cur.execute(
"SELECT name, type, line, text FROM all_errors WHERE owner = 'HCA_OWNER' AND name = 'PKG_DATA_CLEAN'"
)
print("ERRORS:", cur.fetchall())
