"""
smoke_test.py - checks that the website's database account works and is locked down.
Runs in GitHub Actions after the rebuild. No Gemini key needed.
"""
import os
import sys

import oracledb

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'app'))
import db  # noqa: E402  (the website's own database module)

failures = 0


def check(label, ok, detail=''):
    global failures
    print(('PASS  ' if ok else 'FAIL  ') + label + (f'  ({detail})' if detail else ''))
    if not ok:
        failures += 1


# 1. The website can read the views
cols, rows, sql = db.select('SELECT * FROM v_yearly_trade ORDER BY trade_year')
years = [r['trade_year'] for r in rows]
check('website reads v_yearly_trade (12 years, 2014-2025)',
      len(rows) == 12 and years[0] == 2014 and years[-1] == 2025, f'{len(rows)} rows')

# 2. The website account cannot touch the base tables (read-only through views only)
conn = oracledb.connect(user='chatbot_app', password=os.environ['ORACLE_PASSWORD'],
                        dsn=os.environ.get('ORACLE_DSN', 'localhost:1521/XEPDB1'))
cur = conn.cursor()
for label, stmt in [
    ('CHATBOT_APP cannot read TRADE_RECORDS directly', 'SELECT COUNT(*) FROM final_project.trade_records'),
    ('CHATBOT_APP cannot update TRADE_RECORDS', 'UPDATE final_project.trade_records SET trade_value_usd = 0 WHERE ROWNUM = 1'),
    ('CHATBOT_APP cannot delete app users', 'DELETE FROM final_project.app_users'),
]:
    try:
        cur.execute(stmt)
        check(label, False, 'statement was allowed')
        conn.rollback()
    except oracledb.DatabaseError as e:
        check(label, True, str(e).split(':')[0])
conn.close()

print(f'\n{failures} failure(s)')
sys.exit(1 if failures else 0)
