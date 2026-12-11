# Kliniki360 – Health Facility Access Registry for Sub-Saharan Africa

**Student:** Alida Umubyeyi (26459)

Kliniki360 keeps one trusted, up-to-date register of public health facilities in sub-Saharan Africa.
Citizens find the nearest suitable facility (website, USSD for basic phones, AI questions), facility
managers keep their facility current, health officers approve changes and follow coverage, and the
system predicts where coverage will fall as populations grow.

Built with Oracle Database XE 21c (PL/SQL), Python, Streamlit and Ollama.

## Data

| Dataset | Source | Rows |
|---|---|---|
| Public health facilities in sub-Saharan Africa (`ssa_mfl.csv`, sheet "SSA MFL" of `00_SSA_MFL_130219.xlsx`) | Maina et al. (2019), KEMRI-Wellcome Trust Research Programme / WHO Global Malaria Programme, figshare, CC BY 4.0 | 98,745 |
| Population, total (`population.csv`, indicator SP.POP.TOTL) | World Bank, World Development Indicators | 1,274 (49 countries, 2000–2025) |

## How each project requirement is met

| # | Requirement | Where |
|---|---|---|
| 1 | Well-designed database (26 tables, PK, FK, CHECK, UNIQUE) | `01_create_tables.sql`, `02_seed_reference.sql` |
| 2 | Real data, clean: external table → staging → PL/SQL cleaning, rejected rows kept with reasons, load report | `03_external_table.sql`, `04_kl_load.sql`, `15_population_forecast.sql` |
| 3 | Business rules in PL/SQL with clear error messages | `06_kl_app.sql` (rules list in the header) |
| 4 | Users, roles and access checked in PL/SQL; inactive accounts stopped | `05_kl_security.sql`, `13_web_user.sql` |
| 5 | Automatic actions (10 triggers) | `07_triggers.sql`, `15_population_forecast.sql` |
| 6 | History: who, what, when | `07_triggers.sql` (AUDIT_LOG, FACILITY_STATUS_HISTORY) |
| 7 | Answers to the proposal questions, charts, findings | `10_views.sql`, `16_findings.sql`, website *Insights* |
| 8 | Prediction with two methods compared, used to warn users | `15_population_forecast.sql` (`KL_FORECAST`, alert trigger) |
| 9 | Ask your system: AI reads only views, never changes data, never invents | `website/ask_kliniki.py`, account `KLINIKI_AI` |
| 10 | Website (Option A, Streamlit) calling the PL/SQL packages | `website/app.py`, `12_kl_web.sql` |

Required PL/SQL features: procedures and functions (all packages), cursors (`KL_LOAD`, `KL_FORECAST`,
`KL_APP` SYS_REFCURSOR functions), packages, triggers (`07_triggers.sql`), custom exceptions
(`PRAGMA EXCEPTION_INIT`, error codes listed in `05_kl_security.sql`), BULK COLLECT with FORALL
(`KL_LOAD.load_facilities`, `KL_FORECAST.load_population`).

## Files

| File | Account | Content |
|---|---|---|
| `00_setup_user.sql` | DBA | Schema `KLINIKI`, AI account `KLINIKI_AI`, directory `KLINIKI_DATA_DIR` |
| `01_create_tables.sql` | KLINIKI | 26 tables with keys and constraints |
| `02_seed_reference.sql` | KLINIKI | Roles, ownership categories and the 20 raw spellings, coordinate sources, services, settings, USSD menu |
| `03_external_table.sql` | KLINIKI | External table over `ssa_mfl.csv` |
| `04_kl_load.sql` | KLINIKI | `KL_CTX`, `KL_UTIL`, `KL_LOAD`, load-report views |
| `05_kl_security.sql` | KLINIKI | `KL_SECURITY`: login, session tokens, role / active / area checks, user management |
| `06_kl_app.sql` | KLINIKI | `KL_APP`: one procedure or function per user action, all business rules |
| `07_triggers.sql` | KLINIKI | Automatic actions, history, daily scheduler jobs |
| `08_seed_users.sql` | KLINIKI | Administrator and staff accounts |
| `09_test_rules.sql` | KLINIKI | Tests of rules, roles and triggers (PASS / FAIL) |
| `10_views.sql` | KLINIKI | Views answering the proposal questions, grants to `KLINIKI_AI` |
| `11_kl_ussd.sql` | KLINIKI | `KL_USSD`: USSD menu for basic phones |
| `12_kl_web.sql` | KLINIKI | `KL_WEB` (staff read actions with role checks), lookup views |
| `13_web_user.sql` | DBA | Website account `KLINIKI_WEB` (execute packages, read public views only) |
| `get_population.py` | – | Downloads World Bank population into `population.csv` |
| `15_population_forecast.sql` | KLINIKI | Population load, `KL_FORECAST`, forecast views, alert trigger |
| `16_findings.sql` | KLINIKI | Findings from the data |
| `17_reset_admin.sql` | KLINIKI | Gives the administrator a new random password (when needed) |
| `website/` | – | Streamlit website and AI module (see `website/README_website.md`) |

## Build order

1. `00_setup_user.sql` as a DBA (set the directory path to a folder on the database server).
2. Place `ssa_mfl.csv` in that folder.
3. As `KLINIKI`: `01` → `02` → `03` → `04`, then `EXEC kl_load.load_facilities;`
4. As `KLINIKI`: `05` → `06` → `07` → `08` → `09` → `10` → `11` → `12`.
5. `13_web_user.sql` as a DBA.
6. Run `get_population.py`, place `population.csv` in the same folder, then as `KLINIKI`: `15` → `16`.
7. Website: see `website/README_website.md`.

## Accounts created by `08_seed_users.sql`

| Username | Password | Role | Area |
|---|---|---|---|
| admin | Admin#2026 | Administrator | all |
| rw.officer | Officer#2026 | Health officer | Rwanda |
| zw.officer | Officer#2026 | Health officer | Zimbabwe |
| kabutare.manager | Manager#2026 | Facility manager | Kabutare District Hospital |
| muhima.manager | Manager#2026 | Facility manager | Muhima Health Centre |
| old.officer | Officer#2026 | Health officer | Rwanda (inactive) |

Passwords in this repository are for the local development database only.

## Results

* Facility load: 98,745 rows read, 98,425 loaded, 320 rejected (317 duplicates within 100 m, 3 exact
  duplicates), 31,288 flagged (unknown owner, missing or suspect location).
* Tests (`09_test_rules.sql`): 31 passed, 0 failed.
* Population load: 1,274 rows loaded, 0 rejected; forecast for 2030 for 49 countries (Zanzibar has no
  World Bank code). The constant-growth-rate method was more accurate (1.16 % average error on the
  5 hidden years, against 1.54 % for the straight-line trend).

## Files created on the computer that runs the project

`setup_mac.sh` creates the Python environment (`website/.venv`) and downloads `population.csv`
from the World Bank. Run it once from the project folder: `bash setup_mac.sh`.

The original dataset is kept in `source_data/00_SSA_MFL_130219.xlsx`; `ssa_mfl.csv` is its
"SSA MFL" sheet saved as CSV.
