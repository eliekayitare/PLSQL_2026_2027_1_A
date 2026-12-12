# Test results (actual execution only)

## A. Executed in the build environment (Python components) - 37 tests, all passed
Raw output: `testing/evidence/python_tests_output.txt`. Re-run: `python -m unittest discover -s testing -p "test_python_components.py" -v`

| Test ID | Objective | Input | Expected | Actual | Status |
|---|---|---|---|---|---|
| P-01..P-14 | Cleaning rules (Rule 8): missing/impossible/badly formatted year, missing/invalid country, negative, non-numeric, no figures, normalisation, duplicates, unpivot, no row lost | synthetic CSV rows | each invalid row rejected with the right reason; accepted + rejected = original | as expected | PASS |
| P-15..P-19 | Forecast functions: exact linear fit, moving average, no look-ahead, LR beats MA on a linear trend, non-negative forecast | constructed series | expected values | as expected | PASS |
| P-20..P-29 | Read-only AI: 9 destructive/unauthorised SQL strings blocked; all 9+1 templates pass guard; intents incl. origin/Great Lakes; country aliases; suggested questions all route; unknown/sensitive questions declined; entity bound as parameter | strings | blocked / routed | as expected | PASS |
| P-30..P-31 | Dashboards degrade gracefully without data and draw charts from view rows | stub DB | no crash / PNG charts | as expected | PASS |
| P-32..P-37 | Web interface access: login required, failed login shows DB message (403), wrong-role action/view blocked, analyst has no write form, ORA text extraction | Flask test client with fake DB layer | 302 / 403 / message | as expected | PASS |

These tests do not touch Oracle; they verify the Python logic and the UI's role gating only.

## B. NOT YET EXECUTED - requires an Oracle database
`testing/plsql_tests.sql` prints PASS/FAIL per test from the real outcome. After running it, paste its output below and fill the table.
No Oracle instance was available in the build environment, so **no PL/SQL, trigger, view or constraint has been compiled or executed yet**. Expect to fix small compile errors on first run (check `USER_ERRORS`).

| Test ID | Objective | Input | Expected | Actual | Status |
|---|---|---|---|---|---|
| T-01 | Successful authentication | social1 / correct password | token + role SOCIAL_WORKER | _run_ | _pending_ |
| T-02 | Inactive user | inactive1 | ORA-20002 | _run_ | _pending_ |
| T-02b | Wrong password | social1 / wrong | ORA-20001 | _run_ | _pending_ |
| T-03 | Unauthenticated write | none | ORA-20001 | _run_ | _pending_ |
| T-04a/b | Medical officer writes social data (procedure / direct DML) | medic1 | ORA-20003 | _run_ | _pending_ |
| T-05 | Unauthorised geography | medic1 (RWA) on UGA location | ORA-20004 | _run_ | _pending_ |
| T-06a-e | Sensitive data / de-identified views | social1, analyst1, anonymous | 0 rows on restricted views | _run_ | _pending_ |
| T-07a-d | Invalid quantity / unit | -5, 0, FURLONGS | ORA-20006 | _run_ | _pending_ |
| T-08 | Trigger 3 request status | valid distribution | ADDRESSED | _run_ | _pending_ |
| T-09 | Duplicate assistance | same beneficiary/category/programme/period | ORA-20005 | _run_ | _pending_ |
| T-10a/b | Documented exception | with / without reason | stored / rejected | _run_ | _pending_ |
| T-11a-d | Referral closure | no outcome / no date / direct UPDATE / valid | ORA-20007 / CLOSED | _run_ | _pending_ |
| T-12a-c | Audit trigger + restricted audit view | referral changes | rows logged, no clinical notes | _run_ | _pending_ |
| T-13 | Trigger 4 alert | threshold = 1 | notification row | _run_ | _pending_ |
| T-14 | Rejected imported records | UNHCR load | rows with reasons | _run_ | _pending_ |
| T-15 | Analytical view reconciliation | counts | equal | _run_ | _pending_ |
| T-16 | Read-only AI privileges | `dba_tab_privs` | SELECT on V_AN_* + EXECUTE PKG_SESSION only | _run_ | _pending_ |
