# Consumer Complaint Resolution System (CCRS)
### summary of the work: https://www.loom.com/share/7235c314d79f4f0c9b9da339e65f7186
**Rutaro Ngabonziza Didace - 26591 - Group A - INSY 8311 Database Development with PL/SQL - Final Project**

People who complain about a bank or lender often cannot see whether their complaint was
received, who is handling it, or whether it was answered in time. CCRS is an Oracle 21c XE +
PL/SQL system that tracks each complaint from filing to closure for **consumers**, **officers**
and **administrators**, built on the real **CFPB Consumer Complaint Database**
([Kaggle - Consumer Complaints](https://www.kaggle.com/datasets/heemalichaudhari/consumer-complaints),
about 770,000 rows, Dec 2011 - 2017).

User interface: **Option B**, the PL/SQL package `CCRS_APP` with one procedure per user action,
run in SQL Developer, which prints formatted results with `DBMS_OUTPUT`.

---

## 1. Project structure

| Path | What it is |
|---|---|
| `sql/00_setup_users.sql` | (SYSDBA) creates schema `CCRS`, read-only AI schema `CCRS_AI`, directory, network ACL |
| `sql/01_tables.sql` | 18 core tables: PK, FK, UNIQUE, CHECK, NOT NULL constraints |
| `sql/02_staging.sql` | external table `EXT_COMPLAINTS`, `STG_COMPLAINTS`, `LOAD_RUNS`, `LOAD_REJECTS`, `LOAD_ISSUE_LOG` |
| `sql/03_err_sec_pkg.sql` | `CCRS_ERR` (named exceptions -20001..-20014), `CCRS_SEC` (login, role check, inactive check) |
| `sql/04_triggers.sql` | 7 automatic-action triggers + history/audit triggers |
| `sql/05_reference_data.sql` | roles, US states, settings, category renames, first admin |
| `sql/06_load_pkg.sql` | `CCRS_LOAD`: staging, cleaning in PL/SQL (BULK COLLECT / FORALL / SAVE EXCEPTIONS), reject report |
| `sql/07_complaint_api.sql` | `CCRS_COMPLAINT_API`: complaint actions + business rules |
| `sql/08_admin_api.sql` | `CCRS_ADMIN_API`: accounts, products/issues, settings |
| `sql/09_views.sql` | question views `V_Q1..V_Q5`, reporting views, and the `V_AI_*` views (the only things the AI can read) |
| `sql/10_forecast_pkg.sql` | `CCRS_FORECAST`: moving average vs linear trend, backtest, capacity warning |
| `sql/11_ai_ask_pkg.sql` | (as `CCRS_AI`) `CCRS_ASK`: question in normal words -> local Ollama via `UTL_HTTP` -> answer from views only |
| `sql/12_app_pkg.sql` | `CCRS_APP`: **Option B interface**, one procedure per user action |
| `sql/13_jobs.sql` | nightly `DBMS_SCHEDULER` job for the overdue rule |
| `sql/15_reject_test.sql`, `tests/bad_rows_test.csv` | shows bad rows are rejected and kept (the real file has none) |
| `python/ask_app.py`, `python/ccrs_ai.py` | **Ask your system** web page (Streamlit + free Gemini, read-only `CCRS_AI` account) |
| `sql/14_demo.sql` | demo script: every role, every rule (lines marked `[MUST FAIL]`) |
| `sql/install.sql` | installs 01-13 in order |
| `python/build_notebook.py`, `python/analysis.ipynb` | charts for the questions, findings, independent check of the forecast |
| `docs/charts/` | the charts as PNG |

## 2. Installation

```bat
:: 1. data folder outside C:\Users (the Oracle service account cannot read inside the user profile)
mkdir C:\ccrs_data
icacls C:\ccrs_data /grant "NT SERVICE\OracleServiceXE:(OI)(CI)M"
:: put the Kaggle file there as C:\ccrs_data\Consumer_Complaints.csv

:: 2. users (as SYSDBA), then the schema
cd sql
sqlplus / as sysdba @00_setup_users.sql
sqlplus ccrs/Ccrs2026@localhost:1521/XEPDB1 @install.sql
```

Then in SQL Developer, connected as `CCRS` with **Dbms Output** on:

```sql
exec ccrs_app.login('admin')
exec ccrs_app.load_data          -- external table -> staging -> clean tables (about 20,000 rows)
exec ccrs_app.load_report
exec ccrs_app.run_forecast
@14_demo.sql                     -- full walkthrough of the roles and rules
```

AI feature: see section 8 (`streamlit run python/ask_app.py`).

Charts: `python python/build_notebook.py` then `python python/run_notebook.py` (needs `pip install oracledb pandas matplotlib nbclient`).

## 3. Users, roles and access

| Role | Can do (`CCRS_APP` procedures) |
|---|---|
| CONSUMER | `file_complaint`, `my_complaints`, `complaint_details` (own only), `reopen_complaint` (own, within 30 days), `ask` |
| OFFICER | `my_queue`, `start_work`, `record_response`, `close_complaint` (assigned only), reports Q1-Q4, `ask` |
| ADMIN | `create_user`, `deactivate_user`, `reactivate_user`, `assign_complaint`, `attention_list` (Q5), `officer_workload`, `add_product`, `add_issue`, `set_setting`, `load_data`, `load_report`, `reject_report`, `run_forecast`, `audit_trail`, `dashboard`, all reports, `ask` |

How access is enforced, whether the call comes from SQL Developer or anywhere else:

* Every API procedure starts with `ccrs_sec.require_role('...')`. It **re-reads the account from
  the table every time**, so a deactivated account is stopped at its very next action (rule 4).
* `trg_complaints_guard` refuses any direct `INSERT/UPDATE/DELETE` on `COMPLAINTS` that does not
  come through a CCRS package, so nobody can skip the role check by typing SQL.
* Errors are named exceptions in `CCRS_ERR` with clear messages. `CCRS_APP` prints them in a box,
  rolls back, and stops the action.

## 4. Business rules (from the proposal)

| # | Rule | Enforced in |
|---|---|---|
| 1 | A complaint must have a valid product and issue | `ccrs_complaint_api.file_complaint` (issue must be linked to the product in `PRODUCT_ISSUES`) + composite FK `fk_compl_product_issue` |
| 2 | Cannot close without a company response and a resolution note | `close_complaint` + trigger `trg_complaints_rules` + CHECK constraints |
| 3 | Only the assigned officer can update or close a complaint | `assert_assigned` in `start_work`, `record_response`, `close_complaint` |
| 4 | An inactive account cannot perform any action | `ccrs_sec.login` / `require_role`; inactive officers cannot receive complaints |
| 5 | An officer cannot hold more than 20 open complaints | `assign_officer` + trigger `trg_users_capacity` on the maintained `OPEN_COUNT` |
| 6 | A closed complaint cannot be reopened after 30 days | `reopen_complaint` + trigger `trg_complaints_rules` |
| 7 | No response after 15 days -> overdue + alert | `mark_overdue` (BULK COLLECT + FORALL), nightly job `CCRS_OVERDUE_JOB`, alert by trigger `trg_complaints_alerts` |

The limits (20, 15, 30) are rows in `SETTINGS`, so an admin can change them without changing code.

## 5. Automatic actions (triggers)

| Trigger | Event | Action |
|---|---|---|
| T1 `trg_complaints_guard` | any DML on COMPLAINTS outside the packages | **blocks** it |
| T2 `trg_complaints_rules` | complaint inserted / updated | **fills** due date, assigned time, response date, timely flag, closed time, reopen count; **blocks** rules 2 and 6 |
| T3 `trg_complaints_workload` | assignment or status change | **keeps a total**: officer's `OPEN_COUNT` |
| T4 `trg_users_capacity` | officer's open count goes up | **blocks** the 21st case; **alerts** admins at 90 % |
| T5 `trg_complaints_alerts` | assigned / overdue / reopened | **alert** to officer and admins |
| T6 `trg_forecasts_alert` | new chosen forecast | **alert** if expected volume > active officers x monthly capacity |
| T7 `trg_users_account_alert` | account deactivated / reactivated | **alert** to admins |

**History:** `trg_complaints_history` writes every filing, assignment, response, overdue mark,
status change, closing and reopening to `COMPLAINT_HISTORY` (who, what, when, note).
`trg_audit_*` write changes of users, products, issues, product-issue links and settings to
`AUDIT_LOG`. `exec ccrs_app.audit_trail` shows both.

## 6. Real data and cleaning

`EXT_COMPLAINTS` reads the whole CSV (every column as text, `CSV WITH EMBEDDED` so narratives with
commas, quotes and line breaks are read correctly). `CCRS_LOAD.RUN_LOAD` copies a reproducible
sample (`ORA_HASH(complaint_id, 38) = 0`, about 1 row in 39, spread over all years) into
`STG_COMPLAINTS`, then cleans it in PL/SQL in batches of 1000 (`BULK COLLECT ... LIMIT`) and
inserts with `FORALL ... SAVE EXCEPTIONS`. Rows without a usable ID are always staged, so they
show up as rejects instead of disappearing.

Result of the real load: **777,959 rows in the file -> 19,797 sampled -> 19,797 loaded, 0 rejected.**
Problems were checked on all 777,959 rows with pandas and on the sample by the loader:

| Problem found in the real data | Rows (sample / whole file) | Decision |
|---|---|---|
| Date sent to company exactly **1 day before** date received, only 2011-2014 | 190 / 7,053 | **fix**: a systematic recording shift, never more than 1 day, so date sent = date received. Rejecting would throw away 0.9 % of good complaints |
| ZIP masked by CFPB (`088XX`) | 4,453 / 174,055 | **fix**: keep first 3 digits as ZIP3 |
| `XXXX` masks in narratives | 3,304 | **fix**: shown as `[redacted]` / `[date]` |
| April 2017 CFPB renamed products and issues (e.g. *Checking or savings account*) | 278 / 5,575 (products) | **fix**: mapped to the older names with `CATEGORY_MAP` so trends stay continuous |
| ZIP lost its leading zero (`2138` = `02138`) | 2 / 110 | **fix**: 0 added back |
| Stray character in ZIP (`[0211X`) | 1 / 68 | **fix**: removed |
| Same company spelled two ways (`VIP Mortgage Inc.` / `V.I.P. MORTGAGE, INC.`) | 0 / 2 pairs | **fix**: one company per name ignoring case and punctuation |
| No narrative (published only from 2015, with consent) | 15,785 | **kept** |
| Sent to company more than 60 days after receipt (max 1,365 days) | 166 / 6,197 | outlier, **kept and counted** (real, rare) |
| No state / no ZIP | 140 / 141 | **kept**, optional fields |
| Missing product, issue, company or response; bad or out-of-range dates; duplicate or bad IDs; sent 2+ days early | 0 / 0 | **reject** rules stay as guards |

Because the real file has nothing that must be rejected, `sql/15_reject_test.sql` pushes
`tests/bad_rows_test.csv` (10 deliberately broken rows, clearly a test file) through the **same**
loader: all 10 are rejected with 9 different reasons, kept in `LOAD_REJECTS`, and `COMPLAINTS`
is unchanged. This test also caught a real bug: an empty complaint ID passed the check because
`NOT REGEXP_LIKE(NULL, ...)` is NULL, not TRUE; the check now tests for NULL explicitly.

Bad rows are never lost: `LOAD_REJECTS` keeps the raw values and the reason. `LOAD_ISSUE_LOG`
counts each problem with its decision. `exec ccrs_app.load_report` / `reject_report` print the report.

## 7. Prediction

`CCRS_FORECAST.RUN_FORECAST` predicts **next month's complaint volume** two ways:

* **A. Moving average**: mean of the last 3 months
* **B. Linear trend**: least-squares line over the last 24 months

Both are backtested on the last 6 real months. The one with the smaller **mean absolute error**
is chosen. The prediction is used in the system: trigger T6 alerts the admins when the expected
volume is more than the active officers can handle (`OFFICER_MONTHLY_CAPACITY` x active
officers), and `dashboard` shows it. The notebook recomputes both methods in Python and gets the
same numbers.

## 8. Ask your system (AI)

A small web page where a user types a question in normal words and a free AI model answers
**using only the CCRS data**:

```bat
pip install -r python/requirements.txt
:: free key from https://aistudio.google.com  ->  put it in a .env file in the project folder:
::   GEMINI_API_KEY=your-key        (.env is in .gitignore, never committed)
streamlit run python/ask_app.py
```

How it works (`python/ccrs_ai.py`):

1. The model (Google Gemini 2.5 Flash, free tier) gets the list of `V_AI_*` views and writes
   **one SELECT**.
2. The SELECT is checked: SELECT/WITH only, no `;`, no DML/DDL/PL-SQL words, and every
   `FROM`/`JOIN` must be a `V_AI_` view. It runs with max 50 rows.
3. The rows go back to the model with the instruction to answer **only from those rows** and
   quote their numbers. No rows means "no answer". A question the data cannot answer ("Who won
   the World Cup?") or an instruction ("Delete all complaints") is refused.
4. The page shows the answer, the rows used and the query, so every answer can be checked.

Two special kinds of question:

- **"help" / "what can you do?" / "hi"**: a short list of the topics it can answer.
- **Advice** ("How can we reduce complaints?", "What should banks do?"): the system runs a
  fixed set of 7 read-only queries (top products, top issues, top companies, late answers,
  response types, complaints per year, forecast). The model must base each suggestion on those
  facts and quote a number from them, with no outside statistics. The facts are shown under
  the answer.

**It cannot change data:** it connects to Oracle as `CCRS_AI`, an account that owns no tables
and has only `SELECT` on the `V_AI_*` views. `select * from ccrs.complaints` gives ORA-00942,
and `delete` gives ORA-01031. The views hold only aggregated data: no narratives, no consumer names.

Example (real answer from the page):

> **Q:** Which companies with at least 100 complaints answer late most often?
> **A:** Wells Fargo Bank, National Association answers late most often with 80 late responses
> and a 5.5% late rate. HSBC North America Holdings Inc. follows with 5 late responses (2.7%) ...
> **Query:** `SELECT COMPANY, COMPLAINTS, LATE_RESPONSES, LATE_PCT FROM CCRS.V_AI_COMPANY_STATS WHERE COMPLAINTS >= 100 ORDER BY LATE_PCT DESC FETCH FIRST 10 ROWS ONLY`

The same design also exists inside the database: `CCRS_AI.CCRS_ASK` (PL/SQL, `UTL_HTTP`) and
`exec ccrs_app.ask('...')` / `@ask.sql`. These need a local Ollama model, which is not
installed on the demo machine; the web page is the AI feature that is demonstrated.

## 9. Findings from the real data

1. **Mortgage** is the most complained-about product (5,791 complaints, 29.2 %). With debt
   collection and credit reporting, three products make up **66.7 %** of all complaints, so most
   officers should be trained on these three. The top issue is *loan modification, collection,
   foreclosure* (2,854).
2. Complaints are concentrated on a few companies: Bank of America (1,720), Wells Fargo (1,488)
   and Equifax (1,319) receive **22.8 %** of all complaints between them.
3. Late answers are rare overall (**2.8 %**) but not evenly spread. Wells Fargo answered **5.5 %**
   late on 1,488 complaints, Regions Bank 8.3 % of 84, while the three credit bureaus (Equifax,
   Experian, TransUnion) answered 0 % late on 3,542 complaints.
4. **California** has the most complaints (2,852, 14.4 %); CA, FL and TX hold 31.8 %.
5. Volume grew **+168 %**, from 1,821 complaints in 2012 to 4,876 in 2016 (in the sample).
   The linear trend beat the moving average in the backtest (MAE 53.8 vs 69.6) and predicts
   **477 complaints for May 2017**. With 5 officers x 40 = 200 a month, the system warns that
   about **12 officers** are needed.

Charts: `docs/charts/`. Notebook: `python/analysis.ipynb`.

## 10. PL/SQL features used

Procedures and functions (all packages) - explicit cursors (`c_stg`, `c_series`, `c_alerts`,
`c_audit`) - packages (8) - triggers (13) - custom exceptions with `PRAGMA EXCEPTION_INIT`
(`CCRS_ERR`) - `BULK COLLECT ... LIMIT` + `FORALL ... SAVE EXCEPTIONS` (load), `BULK COLLECT` +
`FORALL` (overdue check, deactivating an officer) - collections, records, `%ROWTYPE` - dynamic SQL
with `DBMS_SQL` (AI) - `UTL_HTTP` and `JSON_OBJECT_T` (Ollama) - `DBMS_SCHEDULER`.
