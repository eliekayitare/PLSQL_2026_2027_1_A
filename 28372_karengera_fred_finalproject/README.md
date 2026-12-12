# Kigali Building Stock and Housing Monitoring System

Karengera Fred - 28372
INSY 8311 Database Development with PL/SQL - final project

## About the project

Kigali is growing very fast and the city needs to know where. I built an Oracle database that loads the real Kigali building stock dataset, cleans it with PL/SQL, and lets 3 kinds of users work with it:
- **planner**: sees all the reports, forecasts and warnings, but can't change anything
- **inspector**: adds and updates buildings and records inspections, only in his own sector
- **admin**: manages users and loads the data

I loaded 224,655 buildings. The city went from 168,788 buildings in 2008-09 to 211,456 in 2015 (+25.3%). My 2015 number is exactly the one published by the dataset authors.

## Data

- Buildings: Building stock and building typology of Kigali (DLR, Univ. of Tubingen, IGC, MININFRA and City of Kigali, 2019). https://zenodo.org/records/3239271 (paper: https://doi.org/10.3390/data4030105)
- Sectors: Rwanda administrative boundaries, level 3, from HDX. https://data.humdata.org/dataset/cod-ab-rwa

The building file had no sector column, so I wrote `data_prep/prepare_csv.py`. It takes the centre point of each building, finds the sector it falls in, and saves everything to one csv (224,657 rows, 31 sectors). All the cleaning is done in PL/SQL.

## Files

- `data_prep/prepare_csv.py` - shapefile to csv, adds sector and district
- `sql/00_setup_as_system.sql` - run as SYSTEM: kigali user, the directory, the read-only AI user
- `sql/00_run_all.sql` - runs files 01 to 10
- `sql/01_create_tables.sql` - the 16 tables
- `sql/02_reference_data.sql` - roles, building types, change types, first admin
- `sql/03_staging.sql` - external table and staging table
- `sql/04_core_pkgs.sql` - my exceptions and the access check
- `sql/05_triggers.sql` - triggers
- `sql/06_load_pkg.sql` - cleaning and loading
- `sql/07_business_pkgs.sql` - admin and inspector procedures
- `sql/08_predict_pkg.sql` - forecast
- `sql/09_views.sql` - views for the questions and for the AI
- `sql/10_ui_pkg.sql` - the procedures used in SQL Developer (option B)
- `sql/11_demo_and_tests.sql` - demo and rule tests
- `notebook/kigali_analysis.ipynb` - charts, findings, prediction and AI
- `Project_Report.pdf` - the report
- `screenshots/` - all the screenshots below

## Database

I made 16 tables, all with primary keys, foreign keys and check/unique constraints:
- lookups: roles, districts, sectors, building_types, change_types, survey_periods
- main: app_users, buildings, building_observations, inspections
- filled by triggers: sector_stats, alerts, predictions
- history: audit_log
- loading: load_runs, rejected_rows

plus the 2 staging tables (stg_buildings_ext and stg_buildings).

![Tables](screenshots/00_er_diagram.png)

One building has one row in `buildings` and one row per survey in `building_observations` (type and height). The unique key on (building_id, period_id) stops a building from being added twice for the same year.

Everything compiled without errors:

![Objects 1](screenshots/01_objects_1.png)
![Objects 2](screenshots/01_objects_2.png)
![Objects 3](screenshots/01_objects_3.png)
![Objects 4](screenshots/01_objects_4.png)
![Objects 5](screenshots/01_objects_5.png)
![Objects 6](screenshots/01_objects_6.png)

## Cleaning the data

The csv goes into the external table, then into `stg_buildings` as text, then `kb_load_pkg.clean_and_load` checks every row. It reads 5,000 rows at a time with BULK COLLECT and LIMIT, and inserts them with FORALL and SAVE EXCEPTIONS.

Rows I reject: missing or duplicate UID, type code not 0-9 (or 0 in both years), change code not 1-6, area missing or under 5 m2 or over 100,000 m2, height not a number or negative or over 120 m, and rows with no sector or coordinates outside Kigali.

Rows I fix instead: height 0 or empty (I keep the building with height null), perimeter 0 or negative (null), name that doesn't match the code (I keep the code), decimal commas and extra spaces.

Result: 224,657 rows read, 224,655 buildings loaded, 2 rejected (one duplicate UID and one with type code -1) and 1,177 fixed. The rejected rows are kept in `rejected_rows` with the reason.

![Load report](screenshots/02_load_report.png)

## Users, roles and rules

Every procedure calls `kb_sec_pkg.check_access` first. It checks that the user exists, is active, and that his role allows the action. For inspectors it also checks the sector.

![Users](screenshots/03_users.png)

The rules I enforce in PL/SQL:
1. inactive users can't do anything
2. only the admin manages users and roles
3. inspectors only edit buildings in their sector
4. planners are read only
5. area at least 5 m2, height more than 0 (max 120 m)
6. type and sector must exist
7. no duplicate buildings
8. every change is saved in audit_log

I also added a trigger that blocks deactivating the last admin.

I tested every rule. Each one stops with a clear message:

![Rules 1](screenshots/09_rules_1.png)
![Rules 2](screenshots/09_rules_2.png)
![Rules 3](screenshots/09_rules_3.png)
![Rules 4](screenshots/09_rules_4.png)

## Triggers (automatic actions)

- `trg_obs_floors`: calculates the floors from the height (about 3 m per floor)
- `trg_obs_stats`: keeps the totals per sector in `sector_stats` up to date
- `trg_obs_highrise`: creates an alert when a high-rise or a 30 m+ building is added
- `trg_insp_status`: an inspection changes the building status (alert if demolished)
- `trg_users_keep_admin`: can't deactivate the last admin
- `trg_pred_growth`: warning when a sector is forecast to grow 25% or more
- `trg_aud_*`: history

Here an inspector updates building 12 to a 42 m high-rise. The floors were calculated (14), and a HIGH_RISE alert was created automatically:

![Inspector update](screenshots/07_inspector_update.png)
![High-rise alert](screenshots/08_highrise_alert.png)

## History

Every change is saved with who did it, the old value, the new value and when:

![History 1](screenshots/10_history_1.png)
![History 2](screenshots/10_history_2.png)

## Answers to my questions

**Q1 and Q2 - growth per sector.** Gisozi gained the most buildings (+6,038), then Kinyinya (+5,769) and Bumbogo (+5,094). The fastest growing were Nduba (+413%) and Bumbogo (+181%), both in Gasabo.

![Sector growth](screenshots/04_sector_growth.png)
![Growth chart](screenshots/11_chart_growth.png)

**Q3 - building types.** Basic buildings are by far the most common (170,803 in 2015). Villas tripled (1,544 to 4,781) and high-rises almost doubled (212 to 371).

![Types chart](screenshots/12_chart_types.png)

**Q4 - footprint.** The total roof area in 2015 is 22.05 km2. Kimironko has the largest total (1.80 km2), and Nyarugenge has the biggest buildings on average (183 m2).

![Footprint chart](screenshots/13_chart_footprint.png)

**Q5 - multi-storey buildings.** Remera has the most (293), then Kimironko and Nyarugenge. Nyarugenge has the highest share (4.2%).

![Multi-storey](screenshots/05_multistorey.png)
![Multi-storey chart](screenshots/14_chart_multistorey.png)

## My 3 findings

1. The city grew from 168,788 to 211,456 buildings (+25.3% in about 6 years). 24.9% of all building records are new buildings on empty land, and 5.9% were demolished.
2. Growth is concentrated: Gisozi, Kinyinya and Bumbogo account for 40% of all net new buildings, while the centre (Nyarugenge) barely changed.
3. Basic (informal) buildings were 82.0% of the stock in 2008-09 and still 80.8% in 2015, so most new housing is still informal.

![Findings](screenshots/16_findings.png)

(The notebook shows 211,457 for 2015 because it also counts the test building I added in the demo.)

## Prediction

With only 2 years of data, I compared 2 methods: linear (the same number of new buildings every year) and compound (the same growth % every year). For 2025, linear gives 282,570 buildings and compound gives 398,756. Compound gives unrealistic numbers for small sectors that grew fast (Nduba: 59,865 against 9,189 with linear), so I use linear for the warnings. 16 sectors got a growth warning, for example Gahanga (+99%), Ndera (+72%) and Jabana (+55%).

![Forecast chart](screenshots/15_chart_forecast.png)
![Forecast alerts](screenshots/06_forecast_alerts.png)

## AI part

The AI connects as `kigali_ai`. This user can only select from my 4 `v_ai_` views. I send the data from these views to Ollama (llama3.2, free and local) and tell it to answer only from that data, and to say "I don't know from the data" if the answer isn't there. I tested a delete with this user and it was blocked:

![AI read only](screenshots/17_ai_readonly.png)

## How to run it

1. Download the shapefile from Zenodo and the sector boundaries from HDX.
2. `pip install geopandas pyogrio`, then
   `python data_prep/prepare_csv.py --buildings EO4Kigali.shp --sectors rwa_admin3.shp --out C:\kigali_data\kigali_buildings.csv`
3. As SYSTEM on XEPDB1, run `00_setup_as_system.sql`.
4. As kigali, run `00_run_all.sql`, then `11_demo_and_tests.sql`.
5. For the notebook: `ollama pull llama3.2`, `pip install oracledb pandas matplotlib requests ipykernel`, then Run All.

Example commands (option B):
```sql
SET SERVEROUTPUT ON
EXEC kb_ui_pkg.show_city_summary('alice_planner');
EXEC kb_ui_pkg.show_sector_growth('alice_planner', 10);
EXEC kb_ui_pkg.update_building('jean_insp', 12, 6, 42);
EXEC kb_ui_pkg.deactivate_user('fred_admin', 'grace_insp');
```
