Jail Management — Jail Overcrowding Monitoring & Early Warning (Oracle PL/SQL)
--------------------------------------------------------------------------------

What I did

The project was built in eight steps, each one leaving files in this repository:

Profiled jdi_full_data.csv (2,610,462 rows, 1,532 jails, 45 states) and found its real problems: outliers, zero populations from scraper failures, dates after the last scrape, empty admissions/releases, decimal populations and statewide units.

Designed the database. 17 related tables with primary keys, foreign keys and constraints (01_schema.sql, docs/erd.png), plus reference data, roles and cleaning rules (02_seed_reference.sql).

Built the load. External table → staging table → clean tables with BULK COLLECT and FORALL. Every bad row is kept with its reason and a load report proves no row is lost (03_staging.sql, 05_pkg_etl.sql).

Added security and business rules. Login, role, scope and active-account checks on every action, 11 business rules with custom exceptions (04_pkg_errors_security.sql, 10_pkg_app.sql).

Added automatic actions and history. Triggers that fill values, raise alerts, update jail status, block forbidden actions and record every change in AUDIT_LOG (06_triggers.sql).

Built the prediction.back-tested on every jail; the better method is kept and a trigger warns when a jail is forecast to fill up (07_pkg_forecast.sql).


