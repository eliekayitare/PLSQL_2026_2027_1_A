"""Step 10: three charts and three findings, computed from the loaded data."""
import oracledb, matplotlib.pyplot as plt
con = oracledb.connect(user="shumbusho", password="shumbusho", dsn="localhost/TUE_28841_SHUMBUSHO_SMARTCARINVENTORY_DB")
def q(sql):
    cur = con.cursor(); cur.execute(sql); return cur.fetchall()
base = "FROM v_ai_faults WHERE component IS NOT NULL"
month = q(f"SELECT TO_CHAR(date_reported,'YYYY-MM') m, COUNT(*) {base} AND date_reported < TRUNC(SYSDATE,'MM') GROUP BY TO_CHAR(date_reported,'YYYY-MM') ORDER BY m")
part = q(f"SELECT component, COUNT(*) {base} GROUP BY component ORDER BY 2 DESC FETCH FIRST 8 ROWS ONLY")
crit = q(f"SELECT brand, ROUND(100*AVG(CASE severity WHEN 'CRITICAL' THEN 1 ELSE 0 END),1) {base} GROUP BY brand ORDER BY 2 DESC")
for name, title, data in [("q1","Faults per month",month),("q2","Top components",part),("q3","Critical faults by brand (%)",crit)]:
    x, y = zip(*data)
    plt.figure(figsize=(10,5)); plt.barh(x, y); plt.title(title); plt.tight_layout(); plt.savefig(name+".png"); plt.close()
top = max(month, key=lambda r: r[1])
print(f"1. Peak month: {top[0]} with {top[1]} complaints")
print(f"2. Most reported component: {part[0][0]} ({part[0][1]})")
print(f"3. Highest critical share: {crit[0][0]} ({crit[0][1]}%)")
