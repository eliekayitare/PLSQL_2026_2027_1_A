"""
test_chatbot_user.py  -  Step 8.2
Logs in to Oracle as CHATBOT_APP (the user the website will use) and proves:
  - it CAN read through the views
  - it CANNOT read, change or delete any table, or run LOAD_PKG / PREDICT_PKG
  - it CAN change data only through ACTIONS_PKG, and the business rules still apply

Run from this folder:   python test_chatbot_user.py
Kept on purpose as demo data: maker1 watches rice (1006), a product with a 2026 warning.
"""
import getpass
import oracledb

conn = oracledb.connect(user='chatbot_app',
                        password=getpass.getpass('Oracle password for chatbot_app: '),
                        dsn='localhost:1521/XEPDB1')
# Look up names in FINAL_PROJECT without writing "final_project." every time.
# This only changes where names are looked up; it gives no extra rights.
conn.current_schema = 'FINAL_PROJECT'
cur = conn.cursor()
results = []


def check(label, ok, detail=''):
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'}  {label}" + (f"\n      -> {detail}" if detail else ''))


def expect_refusal(label, run):
    """Runs something that SHOULD be refused; PASS if Oracle refuses it."""
    try:
        run()
        check(label + ' was allowed', False)
    except oracledb.DatabaseError as e:
        check(label + ' refused', True, str(e).splitlines()[0])


def one(sql, params=None):
    cur.execute(sql, params or {})
    return cur.fetchone()[0]


print('============= CHATBOT_APP TESTS =============')
print('Connected as:', one("SELECT USER FROM dual"))

# 1. Reading through views works
n = one("SELECT COUNT(*) FROM v_yearly_trade")
check(f'C1 read v_yearly_trade: {n} years (expect 12)', n == 12)
n = one("SELECT COUNT(*) FROM v_import_predictions WHERE highlighted = 'Y'")
check(f'C2 read v_import_predictions: {n} highlighted (expect 10)', n == 10)

# 2. Tables are invisible: reading, changing and deleting are all refused
expect_refusal('C3 SELECT from TRADE_RECORDS', lambda: cur.execute("SELECT COUNT(*) FROM trade_records"))
expect_refusal('C4 UPDATE of APP_USERS', lambda: cur.execute("UPDATE app_users SET is_active = 'Y'"))
expect_refusal('C5 DELETE from ALERTS', lambda: cur.execute("DELETE FROM alerts"))
expect_refusal('C6 INSERT into WATCHLIST',
               lambda: cur.execute("INSERT INTO watchlist (user_id, hs_code) VALUES (3, '1006')"))

# 3. Packages other than ACTIONS_PKG cannot be run
expect_refusal('C7 running PREDICT_PKG', lambda: cur.callproc('predict_pkg.run_predictions', ['dbmanager']))
expect_refusal('C8 running LOAD_PKG', lambda: cur.callproc('load_pkg.run_full_load', ['dbmanager']))

# 4. Changes through ACTIONS_PKG work, and the rules still apply
watch_sql = "SELECT COUNT(*) FROM v_watchlists WHERE username = 'maker1' AND hs_code = '1006'"
if one(watch_sql) == 0:
    cur.callproc('actions_pkg.add_to_watchlist', ['maker1', '1006'])
check('C9 maker1 has rice (1006) on the watchlist, added through ACTIONS_PKG', one(watch_sql) == 1)

out_id = cur.var(oracledb.NUMBER)
expect_refusal('C10 maker1 setting a threshold (rule 5, wrong role)',
               lambda: cur.callproc('actions_pkg.set_threshold', ['maker1', 20, 2020, 2024, out_id]))
expect_refusal('C11 maker2 adding to watchlist (rule 6, inactive)',
               lambda: cur.callproc('actions_pkg.add_to_watchlist', ['maker2', '0901']))

print(f'\n{sum(results)} of {len(results)} checks passed')

print("\n===== maker1's watchlist, with the 2026 prediction and warning =====")
cur.execute("""SELECT hs_code, product_name, imports_2025_usd, predicted_2026_usd, change_pct, warning, best_method
               FROM v_watchlists WHERE username = 'maker1'""")
for hs, name, a, p, c, w, m in cur:
    print(f"{hs}  {name[:30]:30}  2025: {a/1e6:,.1f}M  2026: {p/1e6:,.1f}M  {c:+.1f}%  warning={w}  ({m})")

print('\n===== Latest change history entry =====')
cur.execute("""SELECT history_id, done_by, table_name, action, record_key, new_value
               FROM v_change_history WHERE history_id = (SELECT MAX(history_id) FROM v_change_history)""")
print(cur.fetchone())

conn.close()
