# HumanCare Africa - Integrated Humanitarian Health and Social Assistance Platform
INSY 8311 (Database Development with PL/SQL), AUCA | Mahamat Adam Hassan, ID 27667 | Branch `27667_Mahamat_Hassan_finalproject`

An Oracle PL/SQL platform that joins **health** and **social assistance** records for displaced populations, enforces 8 business rules in the database,
cleans real UNHCR data with PL/SQL (BULK COLLECT / FORALL), produces charts and a moving-average vs linear-regression forecast comparison,
and offers a read-only "Ask Your System" assistant and a Flask web interface.

> **Quick start (French):** see `QUICK_START.md` - one-file SQL setup in `database/ONE_CLICK/`, one-command launcher `RUN_ALL.ps1`, video script in `documentation/VIDEO_SCRIPT_3MIN.md`.
>
> **Honest status.** Everything was written and the Python parts were executed and unit-tested (37 tests pass). The build environment had **no Oracle database and no internet**, so
> the SQL/PL/SQL has **not been compiled or run**, the real UNHCR dataset has **not been downloaded**, and therefore no real findings, forecasts, charts or cleaning counts are included.
> Follow "Run order" below; each step produces the real evidence. See `documentation/STATUS_AND_NEXT_STEPS.md`.

## System requirements
Oracle Database 19c / 21c / 23ai (Free edition works; Oracle Database 23ai Free in Docker is fine) | SQL Developer or SQLcl | Python 3.10+ | internet for the UNHCR download.

## Dependencies
`pip install -r requirements.txt` (oracledb, pandas, numpy, matplotlib, flask, tabulate, jupyter, reportlab). Graphviz `dot` only to regenerate the ERD.

## Database configuration
1. As DBA (in your PDB, e.g. `ALTER SESSION SET CONTAINER = FREEPDB1;`): `@database/security/01_accounts_and_grants.sql` (creates `hca_owner`, `hca_app`, `hca_ask_ro`; change the passwords).
2. `cd database` then connect as `hca_owner` and run `@master_setup.sql`. It must end with **no rows** from `USER_ERRORS` / invalid objects. Fix any compile error it shows.
3. Environment variables:
```
export HCA_DSN=localhost:1521/FREEPDB1
export HCA_OWNER_PASSWORD=...  HCA_APP_PASSWORD=...  HCA_ASK_PASSWORD=...
export HCA_ANALYST_PASSWORD='ChangeMe#2026'  FLASK_SECRET=$(openssl rand -hex 24)
```

## Run order
```
# 1 Real data (internet)
python data_processing/run_pipeline.py --download            # or: --manual-csv path/to/population.csv
python data_processing/run_pipeline.py --offline             # optional: rule check without Oracle
python data_processing/run_pipeline.py --oracle              # stage -> PL/SQL cleaning -> export CSV + cleaning report
# 2 Synthetic operational demo data (SQL Developer)
EXEC pkg_synth.generate(300);
# 3 Analytics
python analytics/scripts/analysis.py --source oracle         # 7 charts, answers, findings.md
python analytics/scripts/forecast.py --source oracle         # method comparison + estimates
jupyter notebook analytics/notebooks/humancare_analysis.ipynb
# 4 Tests
python -m unittest discover -s testing -p "test_python_components.py" -v
@testing/plsql_tests.sql                                     # in SQL Developer; paste output into documentation/TEST_RESULTS.md
# 5 Web interface (Option A)
cd application && python app.py                              # http://localhost:5000  (demo users below)
```
Demo users (password `ChangeMe#2026`; synthetic): `admin1`, `org1`, `medic1`, `medic2`, `social1`, `social2`, `coord1`, `analyst1`, `inactive1`.
PL/SQL-only interface (Option B): in SQL Developer `SET SERVEROUTPUT ON; EXEC pkg_security.authenticate('coord1','ChangeMe#2026'); EXEC pkg_reports.regional_summary('RWA');` etc.

## Folder structure
```
database/ tables constraints* procedures functions packages triggers views indexes security master_setup.sql   (*constraints are declared inline in tables/)
data/ raw processed rejected          data_processing/ import cleaning reports run_pipeline.py
analytics/ notebooks scripts charts forecasting     application/ app.py ask_system.py templates
documentation/ diagrams (ERD) data_dictionary.md relationships.md BUSINESS_RULES_MAP.md TRIGGERS.md
               ARCHITECTURE_AND_SECURITY.md DATA_SOURCES.md TEST_RESULTS.md STATUS_AND_NEXT_STEPS.md reports/ screenshots/
testing/ python tests, plsql_tests.sql, evidence/
```
## Data source references
UNHCR Refugee Data Portal https://refugeedata.unhcr.org/ | API docs https://api-data.unhcr.org/docs | Population API https://api.unhcr.org/population/v1/ | HDX https://data.humdata.org/
Operational records are synthetic (`is_synthetic='Y'`). Licence/retrieval date/row counts are recorded by the pipeline in `data_batches` and `data/raw/*metadata*.json`.

## Git (instructor requirements)
```
git checkout -b 27667_Mahamat_Hassan_finalproject      # work ONLY on this branch
git add . && git commit -m "..." && git push origin 27667_Mahamat_Hassan_finalproject
```
Do not push to `main` and do not open a pull request.
