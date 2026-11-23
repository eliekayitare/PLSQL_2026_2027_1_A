# Export Diversification in Rwanda: Tracking Trade Results, 2014–2025

**Semigabo Irakoze Klevis · 27974 · INSY 8311 Database Development with PL/SQL (AUCA) · Final project**

An Oracle and PL/SQL system that shows how Rwanda's trade changed from 2014 to 2025: whether exports
are becoming less dependent on a few products and buyers, which imported products Rwanda already
exports (import-replacement candidates), which countries supply them, and which imports are
expected to rise in 2026. People use it through a **chatbot website**: they ask questions in plain
English, and an AI answers using **only Oracle views**, always showing the SQL it ran. Every change
goes through **PL/SQL business rules**.

![Chatbot answer with chart and SQL](screenshots/05_chat_answer.png)

---

## Contents

1. [The problem and the users](#1-the-problem-and-the-users)
2. [The data](#2-the-data)
3. [Database design](#3-database-design)
4. [Loading and cleaning the data](#4-loading-and-cleaning-the-data)
5. [Business rules, roles and access](#5-business-rules-roles-and-access)
6. [Automatic actions and history (triggers)](#6-automatic-actions-and-history-triggers)
7. [Questions, charts and findings](#7-questions-charts-and-findings)
8. [Prediction for 2026](#8-prediction-for-2026)
9. [The chatbot website](#9-the-chatbot-website)
10. [How to run the project](#10-how-to-run-the-project)
11. [Files in this repository](#11-files-in-this-repository)

---

## 1. The problem and the users

Rwanda imports far more than it exports, and its exports rely on a few products and buyer
countries. *Made in Rwanda* and trade within Africa aim to change this, but there is no simple way
to check from trade data whether they worked.

| Role | What they can do |
|---|---|
| **Database manager** | Loads the data, runs the 2026 predictions, creates and deactivates accounts |
| **Policymaker** | Asks questions, sets import-growth alert thresholds, marks priority products with a decision note |
| **Local manufacturer** | Asks questions, keeps a personal watchlist of products with their 2026 warnings |

A new person can create their own account (policymaker or local manufacturer) from the sign-in page.

## 2. The data

**Source:** [UN Comtrade](https://comtradeplus.un.org/), free account: Rwanda's yearly goods trade,
2014–2025, by flow (export, import, re-export), partner country and HS 4-digit product, with value in
US$, weight and quantity.

| | |
|---|---|
| Rows | **242,014** in 4 CSV files (47 columns) |
| Partners | 224 countries and territories (+ "World" totals) |
| Products | 1,222 HS 4-digit codes, named in 3 HS versions (2012, 2017, 2022) |
| Extra reference data | 6 continents, each partner assigned by ISO code (UN M49 regions) |

## 3. Database design

20 tables, all with primary keys, foreign keys and named constraints, plus one external staging table.

![Relational model](Relational_1.png)

| Group | Tables |
|---|---|
| Trade data (10) | `CONTINENTS`, `COUNTRIES`, `PERIODS`, `FLOW_TYPES`, `CLASSIFICATIONS`, `PRODUCTS`, `PRODUCT_DESCRIPTIONS`, `QUANTITY_UNITS`, `TRADE_RECORDS`, `WORLD_TOTALS` |
| Users and their actions (9) | `ROLES`, `APP_USERS`, `ALERT_THRESHOLDS`, `ALERTS`, `PRIORITY_PRODUCTS`, `WATCHLIST`, `LOAD_BATCHES`, `REJECTED_ROWS`, `CHANGE_HISTORY` |
| Prediction (1) | `PREDICTIONS` |
| Staging | `STG_COMTRADE_EXT` (external table reading the CSV files unchanged) |

**PL/SQL packages**

| Package | Job |
|---|---|
| `ACCESS_PKG` | Checks who is acting: the user exists, is active and has an allowed role (rules 5 and 6) |
| `LOAD_PKG` | Moves the staging rows into the project tables with `BULK COLLECT … LIMIT` and `FORALL … SAVE EXCEPTIONS`, rejects bad rows with a reason, checks rule 2 and prints a load report |
| `ACTIONS_PKG` | Every user action (thresholds, priorities, watchlist, accounts, self-registration), each with its role check and business rules |
| `PREDICT_PKG` | Calculates the 2026 import prediction with two methods and keeps the better one |

## 4. Loading and cleaning the data

1. The CSV files are read, unchanged, through the external table `STG_COMTRADE_EXT`.
2. 12 profiling checks (`05_profile_staging.sql`) found the real problems in the data.
3. `LOAD_PKG.RUN_FULL_LOAD` checks every row, stores clean data, keeps any bad row in `REJECTED_ROWS`
   with its reason, and records the result in `LOAD_BATCHES`.

The 14 problems and the decision taken for each are explained in
[`cleaning_decisions.md`](cleaning_decisions.md). The main ones:

| Problem | Decision |
|---|---|
| 29,227 "World" rows mixed with partner rows | Stored separately in `WORLD_TOTALS` (rule 2) |
| Partner rows vs World totals differ by cents | Up to 1 US$ counts as a match; larger differences are flagged |
| Unit "N/A" with quantity 0 | Stored as NULL ("not reported" is not zero) |
| Net weight 0 kg, CIF/FOB value 0 | Stored as NULL (not reported) |
| Product names change between HS versions | Each name stored with its HS version |
| Quantities in 11 different units | Never added across units; US$ value is the common measure |

**Load result:** 242,014 rows read, **242,014 loaded** (212,787 trade rows + 29,227 World totals),
**0 rejected**, **0 rule 2 mismatches** ([`load_report.txt`](load_report.txt)).

![Load report](screenshots/01_load_report.png)

## 5. Business rules, roles and access

All rules are enforced in PL/SQL, never in the website code. Every action checks the person's role,
whether it is called from the website or directly in SQL Developer.

| # | Rule | Where it is enforced |
|---|---|---|
| 1 | Trade data is read-only after loading | Triggers `TRG_TRADE_READ_ONLY`, `TRG_WORLD_READ_ONLY` (-20060, -20061) |
| 2 | For each year and flow, partner rows must add up to the World total; World rows are not stored as a partner | `LOAD_PKG` (checked and reported at load time) |
| 3 | Re-exports never count as Rwandan exports | Every view uses flow `X` only for exports |
| 4 | Alert thresholds must be 5–500%, start year before end year, both within 2014–2025 | `ACTIONS_PKG.SET_THRESHOLD` (-20020, -20021, -20022) and table constraints |
| 5 | Every action checks the user's role | `ACCESS_PKG.REQUIRE_ROLE` in every procedure (-20003) |
| 6 | Inactive accounts can't act, and the database manager can't deactivate their own account | `ACCESS_PKG` (-20002), `ACTIONS_PKG.SET_USER_ACTIVE` (-20052) |

Self-registration (`ACTIONS_PKG.REGISTER_SELF`) has its own checks: valid username (-20055), full
name (-20057), unique username (-20050), and only policymaker or local manufacturer can be chosen (-20056).

29 rule tests (`10_test_rules.sql`) all pass. `10b_rule_tests_rerunnable.sql` repeats the 21 tests that change nothing, so the rules can be re-checked at any time (for example during the demo).

![Rule tests](screenshots/02_rule_tests.png)

## 6. Automatic actions and history (triggers)

**5 automatic actions**, each reacting to a real event:

| # | Trigger | Event | What it does |
|---|---|---|---|
| 1 | `TRG_TRADE_READ_ONLY` | Update or delete on `TRADE_RECORDS` | Blocks it (rule 1) |
| 2 | `TRG_WORLD_READ_ONLY` | Update or delete on `WORLD_TOTALS` | Blocks it (rule 1) |
| 3 | `TRG_THRESHOLD_ALERTS` | A policymaker saves a threshold | Creates an alert for every exported product whose imports grew more than the threshold (or started from zero) |
| 4 | `TRG_WATCHLIST_FILL` | A manufacturer adds a product to the watchlist | Fills the row with the product's 2026 prediction and warning at that moment |
| 5 | `TRG_PRIORITY_STATUS` (+ `TRG_ALERT_STATUS_FILL`) | A product is marked or unmarked as a priority | Sets the status of all its alerts to PRIORITY or back to NEW; new alerts for a priority product start as PRIORITY |

**History:** `TRG_HIST_THRESHOLDS`, `TRG_HIST_PRIORITIES`, `TRG_HIST_WATCHLIST` and `TRG_HIST_USERS`
record in `CHANGE_HISTORY` who did what, to which record, and when (including self-registration).

![Trigger tests](screenshots/03_trigger_tests.png)

## 7. Questions, charts and findings

Each question is answered by a view (`13_views.sql`); the notebook
[`analysis.ipynb`](analysis.ipynb) draws the charts from those views.

| # | Question | View |
|---|---|---|
| 1 | How did exports, imports and the trade balance change each year? | `V_YEARLY_TRADE` |
| 2 | Are exports becoming less dependent on a few products and buyers? (top-5 share, HHI) | `V_EXPORT_CONCENTRATION` |
| 3 | Which products does Rwanda import that it also exports? | `V_IMPORT_REPLACEMENT` |
| 4 | Which countries supply those products, and how much from each? | `V_IMPORT_SUPPLIERS` |
| 5 | Which products' imports grew the most between two chosen years? | `V_PRODUCT_IMPORTS_BY_YEAR` |
| 6 | How did trade with African countries change compared with the rest of the world? | `V_TRADE_BY_CONTINENT` |

| | |
|---|---|
| ![Q1](charts/q1_yearly_trade.png) | ![Q2](charts/q2_export_concentration.png) |
| ![Q3](charts/q3_import_replacement_2024.png) | ![Q4](charts/q4_suppliers_1006_2024.png) |
| ![Q5](charts/q5_import_growth_2020_2024.png) | ![Q6](charts/q6_africa_share.png) |

### Findings

The full evidence is in the report.

1. **The trade gap grew even though exports grew faster.** Exports grew almost 5 times from 2014 to
   2024 ($0.62B → $3.04B), but imports started much higher ($2.19B → $6.39B), so the gap more than
   doubled ($1.58B → $3.34B).
2. **Export dependence rose because of gold, and most gold seems to pass through.** In 2024 half of
   exports were gold and half went to the United Arab Emirates, but Rwanda imported about as much gold
   as it exported.
3. **Staple goods are the real import-replacement candidates.** Rwanda already exports rice, sugar,
   palm oil and cement, but imports two to four times more of each than it exports.
4. **The share of exports going to Africa fell,** from more than half in 2014–2016 to a third in 2024,
   mainly because of gold sold to the United Arab Emirates.

## 8. Prediction for 2026

`PREDICT_PKG.RUN_PREDICTIONS` (database manager only) predicts **2026 imports** for every product with
at least 5 years of imports (1,069 products), using two methods written in PL/SQL:

| Method | How |
|---|---|
| 1. Linear trend | Least-squares line through the yearly imports |
| 2. Average growth | 2025 imports × (1 + average growth of the last 3 years) |

Each method is tested on 2023, 2024 and 2025, predicting each year only from the years before it
(mean absolute % error). The method with the smaller error is used for each product: the linear trend
won for 851 products and average growth for 218. A **warning** is raised when the prediction is
more than 10% above 2025 (552 products). The warnings are used in the system: they show on each
manufacturer's watchlist, are stored when a product is added, and the chatbot reports them.

| | |
|---|---|
| ![Prediction](charts/prediction1_2026_imports.png) | ![Methods](charts/prediction2_method_comparison.png) |

## 9. The chatbot website

**Option A: a Flask website** that calls the PL/SQL packages and shows PL/SQL error messages clearly.

- **Ask in normal words.** Google Gemini (free tier) chooses one of 11 ready-made queries on the views,
  or writes one read-only SELECT on the views for unexpected questions. Every answer shows a chart or
  table and the exact **SQL used**, which can be pasted into SQL Developer.
- **Only views, never changes.** The website connects as `CHATBOT_APP`, an Oracle user with **SELECT on
  15 views only** and **EXECUTE on `ACTIONS_PKG` only**: no table can be read or changed directly
  (`ORA-00942`).
- **Changes need a person.** The AI only *prepares* a PL/SQL call such as
  `BEGIN actions_pkg.set_threshold('policy1', 25, 2021, 2025, :threshold_id); END;`. Nothing changes
  until the signed-in person clicks **Confirm**; then `ACTIONS_PKG` checks the role and the rules, and
  any refusal is shown with its Oracle message.
- **No invented numbers.** The AI is told to use only numbers returned by the queries; every answer
  lists the queries it ran.

| | |
|---|---|
| ![Sign in](screenshots/04_signin.png) | ![Create account](screenshots/08_register.png) |
| ![Confirm a change](screenshots/06_action_confirm.png) | ![Refused by Oracle](screenshots/07_refused.png) |

## 10. How to run the project

**Requirements:** Oracle Database 21c XE (pluggable database `XEPDB1`), SQL Developer, Python 3.12+,
a free Gemini API key from [Google AI Studio](https://aistudio.google.com/).

### Database

1. As `SYSTEM`: create the user `FINAL_PROJECT`, and the directory `COMTRADE_DIR` pointing to the folder
   with the 4 CSV files (e.g. `C:\oracle_data\comtrade`), with read access for `FINAL_PROJECT`.
2. As `FINAL_PROJECT`, run in this order (F5 in SQL Developer):

| Script | What it does |
|---|---|
| `01_create_data_tables.sql` | 10 trade data tables |
| `02_create_user_tables.sql` | 9 user, action, load and history tables |
| `03_create_staging.sql` | External staging table on the CSV files |
| `04_seed_roles_users.sql` | 3 roles and 4 users |
| `05_profile_staging.sql` | 12 data profiling checks |
| `06_access_and_load_pkg.sql` | `ACCESS_PKG` and `LOAD_PKG` |
| `07_run_load.sql` | Role tests and the full load |
| `08_continents.sql` | Continents and partner assignment |
| `09_actions_pkg.sql` | `ACTIONS_PKG` (and the final `ACCESS_PKG`) |
| `10_test_rules.sql` | 29 business-rule tests (`10b_…` can be re-run any time) |
| `11_triggers.sql` | Read-only, alert and history triggers |
| `12_test_triggers.sql` | Trigger tests |
| `13_views.sql` | Views answering the 6 questions |
| `14_predictions.sql` | `PREDICTIONS`, `PREDICT_PKG`, `V_IMPORT_PREDICTIONS`, and the run |
| `15_create_chatbot_user.sql` | **As `SYSTEM`:** the `CHATBOT_APP` user |
| `16_app_views_and_grants.sql` | Website views and the grants to `CHATBOT_APP` |
| `18_self_registration.sql` | Self-registration history trigger and tests |
| `19_automatic_actions.sql` | Automatic actions 4 and 5 and their tests (`19b_…` is an extra test) |

### Notebook

```
pip install oracledb pandas matplotlib notebook
jupyter notebook analysis.ipynb
```

### Website

```
cd app
pip install flask google-genai python-dotenv oracledb
copy env.example .env        (then put your Gemini key in .env)
python app.py
```

Open http://localhost:5000. `python test_chatbot_user.py` proves what `CHATBOT_APP` can and cannot do.

## 11. Files in this repository

| Path | Contents |
|---|---|
| `01_…sql` – `19b_…sql` | All database scripts, in run order |
| `cleaning_decisions.md`, `load_report.txt` | Data cleaning decisions and the load report |
| `analysis.ipynb`, `charts/` | Notebook with the questions, findings and predictions, and the saved charts |
| `app/` | Flask website: `app.py` (pages), `ai.py` (Gemini), `tools.py` (queries and actions), `db.py` (Oracle) |
| `Relational_1.png` | Relational model from SQL Developer |
| `screenshots/` | Screenshots used in this README |
| `27974_semigabo_klevis_proposal.pdf` | Approved proposal |
