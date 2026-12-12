# MindCheck Rwanda

MindCheck Rwanda is an Oracle Database and Flask project for the INSY 8311 course. It combines the DASS-42 mental-health dataset, Oracle PL/SQL business rules, a citizen screening website, staff workflows, Jupyter analysis, and an optional local AI assistant.

The application is a mental-health awareness and screening tool. It is not a medical diagnosis or emergency service.

## Presentation

[Watch the MindCheck Rwanda project presentation](https://www.loom.com/share/ab4c7cdfbfda444896b3aed1087f5aee)

## Project status

The database connection is available on Oracle Database Free:

- Host: `localhost`
- Port: `1521`
- Pluggable database: `FREEPDB1`
- Project user: `MINDCHECK`
- Connection string: `localhost:1521/FREEPDB1`
- Do not use the old XE PDB name or Oracle XE/SID `xe`

The citizen and staff pages load from Flask, and Oracle-backed APIs require scripts `01_create_tables.sql` through `07_staff_pkg.sql` to have completed successfully.

## Features

- Citizen registration and 42-question DASS-42 screening
- Depression, anxiety, and stress scores
- Severity bands and screening recommendations
- Automatic alerts and cases for serious results
- Counsellor case handling and notes
- Administrator reporting
- Dataset staging, cleaning, rejection reporting, and views
- Depression prediction using Oracle prediction function data
- Optional read-only AI assistant using Ollama

## Repository structure

```text
MindCheck/
|-- README.md
|-- requirements.txt
|-- data/
|   |-- README.md
|   `-- raw/
|       |-- data.csv
|       `-- codebook.txt
|-- docs/
|   |-- erd.mmd
|   |-- report_outline.md
|   `-- screenshots/
|-- notebooks/
|   |-- analysis.ipynb
|   |-- prediction.ipynb
|   |-- ask_system.ipynb
|   |-- db.py
|   `-- inspect_dataset.py
|-- sql/
|   |-- 01_create_tables.sql
|   |-- 02_seed.sql
|   |-- ...
|   `-- 13_prediction.sql
|-- tools/
|   `-- make_staging.py
`-- web/
    |-- app.py
    |-- README.md
    `-- templates/
```

## Prerequisites

### Required

- Windows 10 or 11
- Python 3.10 or newer
- Oracle Database Free installed locally
- Oracle listener running on `localhost:1521`
- SQL Developer
- `MINDCHECK` database user in `FREEPDB1`
- VS Code with Python and Jupyter extensions

### Optional

- Ollama for the `ask_system.ipynb` notebook
- The `llama3.2` local model

SQL*Plus or SQLcl is not required when SQL Developer is used.

## 1. Check the tools

Open PowerShell in the project root and run:

```powershell
python --version
python -m pip --version
git --version
Test-NetConnection localhost -Port 1521
code --list-extensions --show-versions
```

Python must report version 3.10 or newer. `TcpTestSucceeded` must be `True`.

Verify that these VS Code extensions are installed:

```powershell
code --install-extension ms-python.python
code --install-extension ms-python.debugpy
code --install-extension ms-python.vscode-pylance
code --install-extension ms-toolsai.jupyter
```

## 2. Create the Python environment

From the project root:

```powershell
python -m venv .venv
& ".\.venv\Scripts\python.exe" -m pip install --upgrade pip
& ".\.venv\Scripts\python.exe" -m pip install -r requirements.txt
```

In VS Code:

1. Open the Command Palette.
2. Select **Python: Select Interpreter**.
3. Select `.venv\Scripts\python.exe`.

For notebooks, select the same `.venv` as the Jupyter kernel.

## 3. Configure Oracle Database

Create a SQL Developer connection named `final_project` or `mindcheck` only with connection fields:

```text
Host: localhost
Port: 1521
Service name: FREEPDB1
Role: Default
```

Use the `SYSTEM` connection only for account and directory administration. Use `MINDCHECK` for project objects and application data.

Set session variables in each new PowerShell process:

```powershell
$env:DB_USER="mindcheck"
$env:DB_PASSWORD="<mindcheck password>"
$env:DB_DSN="localhost:1521/FREEPDB1"
```

Never store the real password in `.env`, source files, SQL files, notebooks, Markdown, or Git.

Test from Python:

```powershell
& ".\.venv\Scripts\python.exe" -c "import oracledb; c=oracledb.connect(user='mindcheck',password='$env:DB_PASSWORD',dsn='localhost:1521/FREEPDB1'); cur=c.cursor(); cur.execute('SELECT USER FROM dual'); print(cur.fetchone()[0]); c.close()"
```

If login fails with `ORA-01017`, reset or verify the account password as SYSTEM.

## 4. Create the project user

If `MINDCHECK` does not exist, run this as SYSTEM in the `FREEPDB1` worksheet:

```sql
CREATE USER mindcheck
IDENTIFIED BY "<mindcheck password>"
QUOTA UNLIMITED ON USERS;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE SEQUENCE,
      CREATE TYPE
TO mindcheck;
```

Verify the account:

```sql
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS con_name FROM dual;
SELECT username, account_status
FROM dba_users
WHERE username = 'MINDCHECK';
```

`CON_NAME` must be `FREEPDB1`, and the account status must be `OPEN`.

## 5. Run SQL scripts

Use SQL Developer and the `MINDCHECK` connection unless a step explicitly says SYSTEM.

Do not continue after an ORA error. The scripts must be run in this order.

### Project schema and application

Run as MINDCHECK:

```text
sql/01_create_tables.sql
sql/02_seed.sql
sql/03_chatbot_pkg.sql
sql/05_register_citizen.sql
sql/06_triggers.sql
sql/07_staff_pkg.sql
```

Check compilation and validity after 01-07:

```sql
SHOW ERRORS;

SELECT object_name, object_type, status
FROM user_objects
WHERE status <> 'VALID';
```

The invalid-object query should return no rows.

## 6. Prepare the dataset

Confirm both files exist:

```text
data/raw/data.csv
data/raw/codebook.txt
```

Copy the CSV outside the project download location:

```powershell
New-Item -ItemType Directory -Force "C:\mindcheck_data"
Copy-Item ".\data\raw\data.csv" "C:\mindcheck_data\data.csv" -Force
```

Generate the Oracle directory and external-table scripts:

```powershell
& ".\.venv\Scripts\python.exe" "tools\make_staging.py" --dir "C:\mindcheck_data"
```

Success should print:

```text
172 columns found, all required columns present
```

and create:

```text
sql/00_directory_setup.sql
sql/08_staging.sql
```

## 7. Load the dataset

Run `sql/00_directory_setup.sql` as SYSTEM in FREEPDB1. This creates the Oracle `dass_dir` directory and grants access to MINDCHECK.

Then run as MINDCHECK:

```text
sql/08_staging.sql
```

Verify the external table:

```sql
SELECT COUNT(*) FROM stg_dass;
```

The expected count is approximately 39,775.

If Oracle returns `ORA-29913`, `ORA-29400`, or a file permission error:

1. Confirm `C:\mindcheck_data\data.csv` exists.
2. Inspect `C:\mindcheck_data\stg_dass.log`.
3. Inspect `C:\mindcheck_data\stg_dass.bad`.
4. Confirm the Oracle directory and grant use `dass_dir`.
5. Confirm `SYSTEM` ran `00_directory_setup.sql` in FREEPDB1.

Continue only after staging succeeds.

Run as MINDCHECK:

```text
sql/09_cleaning.sql
```

Load and report the dataset:

```sql
SET SERVEROUTPUT ON;
EXEC load_dass_dataset;
SELECT * FROM v_load_report;
```

The loaded row count must remain above 10,000.

Then run:

```text
sql/10_views.sql
sql/13_prediction.sql
```

### Read-only account

Run the first section of `sql/12_readonly_user.sql` as SYSTEM.

Run the second section as MINDCHECK to grant access to the approved read-only views.

## 8. Test the database

Run the chatbot rollback test as MINDCHECK:

```text
sql/04_test_chatbot.sql
```

Test the prediction function:

```sql
SELECT predict_dep_score(10, 15) FROM dual;
```

Check prediction objects:

```sql
SELECT object_name, object_type, status
FROM user_objects
WHERE status <> 'VALID';
```

## 9. Run the notebooks

Open the notebooks in VS Code and select the `.venv` kernel.

Run in this order:

1. `notebooks/analysis.ipynb`
2. `notebooks/prediction.ipynb`
3. `notebooks/ask_system.ipynb`

`prediction.ipynb` trains and stores the model data. `ask_system.ipynb` requires Ollama and the read-only database account.

Expected chart output location:

```text
docs/screenshots/
```

## 10. Run the Flask website

Set the environment variables in the terminal:

```powershell
$env:DB_USER="mindcheck"
$env:DB_PASSWORD="<mindcheck password>"
$env:DB_DSN="localhost:1521/FREEPDB1"
Set-Location ".\web"
& "..\.venv\Scripts\python.exe" app.py
```

Open:

```text
Citizen page: http://127.0.0.1:5000
Staff page:   http://127.0.0.1:5000/staff
```

The server should report `Running on http://127.0.0.1:5000`.

## Website test cases

### Citizen flow

1. Enter a test name and email.
2. Start the check-in.
3. Answer all 42 questions.
4. Finish the screening.
5. Confirm depression, anxiety, and stress results, advice, and severity bands appear.

### Staff flow

Sign in using:

```text
counsellor@mindcheck.rw
admin@mindcheck.rw
```

Confirm that:

- Counsellors can view cases and alerts.
- Admin users can view the aggregate report.
- Cases can be claimed, notes can be added, and cases can be closed.

### High-score test

Answer mostly with `3` or `4`. The database triggers should create a staff alert and case for a serious result.

## Troubleshooting

### The homepage loads but a POST action fails

Oracle is likely missing objects or credentials. Run:

```sql
SELECT object_name, object_type, status
FROM user_objects
WHERE status <> 'VALID';
```

Confirm scripts `01_create_tables.sql` through `07_staff_pkg.sql` completed as MINDCHECK.

### `ORA-01017`

The username or password is wrong.

- Confirm the account exists in FREEPDB1.
- Reset it through SYSTEM if necessary.
- Set `DB_PASSWORD` only in the current terminal session.
- Restart Flask after changing database credentials.

### `ORA-12154`, `DPY-4011`, or connection refused

- Confirm Oracle listener is running.
- Confirm `localhost:1521/FREEPDB1` is correct.
- Test the SQL Developer connection.
- Never use the old XE PDB name or SID `xe`.

### External table errors

Check the Oracle directory, CSV location, and Oracle log/bad files:

```text
C:\mindcheck_data\data.csv
C:\mindcheck_data\stg_dass.log
C:\mindcheck_data\stg_dass.bad
```

### Ollama notebook fails

Install Ollama, verify it is running, and install the model:

```powershell
ollama --version
ollama pull llama3.2
```

## Git and submission safety

- Never push to Git unless explicitly requested.
- Never create pull requests.
- Do not commit `.venv`, database passwords, `.env`, raw dataset files, or generated database logs.
- Keep personal commits on the personal branch only.

Before submission, provide:

1. ERD image
2. Report
3. Screenshot folder contents
4. README screenshots
5. Git commits on the personal branch
