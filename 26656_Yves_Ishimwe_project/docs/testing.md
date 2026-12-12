# MindCheck Rwanda Testing Guide

## Environment tests

Run before database testing:

```powershell
python --version
python -m pip --version
Test-NetConnection localhost -Port 1521
& ".\.venv\Scripts\python.exe" -c "import flask,oracledb,pandas,matplotlib,sklearn,requests,ipykernel; print('IMPORTS_OK')"
```

Python must be 3.10 or newer, TCP 1521 must be reachable, and all package imports must succeed.

## Oracle account tests

Run as SYSTEM:

```sql
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS con_name FROM dual;
SELECT username, account_status
FROM dba_users
WHERE username = 'MINDCHECK';
```

Expected:

- `CON_NAME = FREEPDB1`
- `ACCOUNT_STATUS = OPEN`

Run as MINDCHECK:

```sql
SELECT USER FROM dual;

SELECT object_name, object_type, status
FROM user_objects
WHERE status <> 'VALID';
```

The second query should return no invalid objects.

## SQL script tests

Check scripts in this order:

1. 01_create_tables.sql
2. 02_seed.sql
3. 03_chatbot_pkg.sql
4. 05_register_citizen.sql
5. 06_triggers.sql
7. 07_staff_pkg.sql

Run `04_test_chatbot.sql` after the core scripts and confirm it rolls back without leaving test data.

Dataset and reporting order:

1. 00_directory_setup.sql as SYSTEM
2. 08_staging.sql
3. 09_cleaning.sql
4. 10_views.sql
5. 13_prediction.sql
6. 12_readonly_user.sql

## External table test

```sql
SELECT COUNT(*) FROM stg_dass;
```

Expected approximately 39,775 rows.

If it fails:

```text
C:\mindcheck_data\stg_dass.log
C:\mindcheck_data\stg_dass.bad
```

## Loading test

```sql
SET SERVEROUTPUT ON;
EXEC load_dass_dataset;
SELECT * FROM v_load_report;
```

Record:

- Rows read
- Rows loaded
- Rows rejected
- Rejection reasons

The loaded count must remain above 10,000.

## Prediction test

```sql
SELECT predict_dep_score(10, 15) FROM dual;
```

Record whether the function returns a number and whether there are invalid or non-VALID objects.

## Citizen website test

Use a test name and email:

```text
Name: Test Citizen
Email: test.citizen@example.com
```

Confirm:

- `/` returns HTTP 200.
- Registration succeeds.
- Question 1 appears.
- All 42 questions can be answered.
- Finish returns three subscale scores.
- Advice and a severity band appear.
- No password or email appears in source logs.

## High-score test

Answer mostly `3` or `4` and finish the screening.

Confirm:

- A serious result appears.
- An alert is created.
- A case is created or available for staff.

## Staff tests

Test `counsellor@mindcheck.rw`:

- Login succeeds.
- Cases load.
- Alerts load.
- A case can be claimed.
- A note can be added.
- A case can be closed.

Test `admin@mindcheck.rw`:

- Login succeeds.
- Report summary loads.
- Severity-band report loads.

## Notebook tests

Run notebooks in this order:

1. `analysis.ipynb`
2. `prediction.ipynb`
3. `ask_system.ipynb`

Capture any:

- Cell error
- Traceback
- Missing package
- Oracle login failure
- Chart file created in `docs/screenshots/`
- Prediction metric
- Ollama/model failure
