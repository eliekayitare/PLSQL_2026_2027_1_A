# Taxi Fare and Passenger Demand Management System

**Course:** INSY 8311 - Database Development with PL/SQL  
**Student:** Cedrick Rukundo  
**Student ID:** 27946  
**Project branch:** `27946_cedrick_rukundo_project`  
**Status:** Oracle data processing, forecasting, the local Flask website, role-based access, trip management, and question-based visualizations implemented and tested; AI chatbot remains to be developed

## 1. Project Overview

I am developing a Taxi Fare and Passenger Demand Management System using Oracle Database and PL/SQL. The system is designed to organize New York City taxi trip records and help users understand passenger demand, busy pickup locations and periods, fare patterns, and trip distances.

The database foundation is implemented, including the original 16 project tables, a database-login mapping table, reusable PL/SQL packages, role-based security procedures, audit triggers, and an automated, recoverable batch-import workflow. **At the original import verification, all 3,475,226 January 2025 source records had been staged and evaluated:** 3,253,310 were accepted for the project's normal-trip analytics, 221,916 were rejected under its validation policy, and none remain pending. The database import used **37 completed batches**. The January reports include 3,253,288 accepted trips with pickup times from 1 January up to, but excluding, 1 February 2025. The other 22 accepted trips fall outside this period.

Two historical passenger-demand methods have been compared, and a follow-on forecast and forecast-based alerts have been generated and tested. The local Flask website now connects to Oracle, provides role-controlled pages, supports trip entry and management, and displays charts and findings for the five project questions. The website and its database operations have been tested, including a separate application login. The next major feature is a read-only AI question-answering chatbot. Business validations and access rules remain in Oracle PL/SQL; Python supports the user interface.

## 2. Dataset and Python Preparation

I downloaded the **NYC TLC Yellow Taxi Trip Data for January 2025**, supplied in Parquet format. It contains **3,475,226 trip records and 20 columns**. I also obtained the **Taxi Zone Lookup** CSV, which contains **265 locations and four columns** (`LocationID`, `Borough`, `Zone`, and `service_zone`).

**Data source:** [NYC Taxi and Limousine Commission](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page)  
**Notebook:** [`notebooks/TaxiProject.ipynb`](notebooks/TaxiProject.ipynb)

I used **Python and Jupyter Notebook** to understand and prepare the data before accessing it from Oracle. Jupyter Notebook allowed me to run code in individual cells and inspect the results. The large original datasets are stored locally and are not committed to GitHub.

### 2.1 Loading the original Parquet dataset

![Loading the original Parquet dataset](screenshots/01_python_parquet_loading.png)

**Figure 1: Reading the original taxi dataset and inspecting its metadata.** I used PyArrow to locate the Parquet file and examine its metadata without loading all the trip records into memory. The output confirmed **3,475,226 records and 20 columns**.

### 2.2 Inspecting sample taxi trips

![Inspecting five sample taxi trips](screenshots/02_python_sample_records.png)

**Figure 2: Examining five sample trips.** I selected pickup and drop-off times, pickup and drop-off location IDs, trip distance, and fare amount. Reading only five records helped me understand the information stored in an individual trip without processing the full dataset.

### 2.3 Loading the taxi zone lookup file

![Loading the taxi zone lookup CSV](screenshots/03_python_zone_lookup_loading.png)

**Figure 3: Exploring the taxi zone lookup data.** I used Python's CSV library to read the location reference file and display sample records. It contains **265 zones** and four fields, allowing numerical taxi location IDs to be interpreted as actual zone names.

### 2.4 Matching location IDs with zone names

![Mapping taxi location identifiers to zone names](screenshots/04_python_location_id_mapping.png)

**Figure 4: Mapping pickup and drop-off IDs to readable names.** I created a Python dictionary that matches `LocationID` with `Zone` and used it to display the pickup and drop-off names for sample trips. This helped me understand how the trip dataset relates to the zone lookup dataset.

### 2.5 Checking location identifiers

![Validating pickup and drop-off identifiers](screenshots/05_python_location_validation.png)

**Figure 5: Checking for unmatched taxi zone identifiers.** I processed the trip dataset in batches of 50,000 and compared pickup and drop-off IDs with the lookup dictionary. The results showed **zero unmatched pickup IDs and zero unmatched drop-off IDs**. This was an initial location check, not a full validation of every taxi field.

### 2.6 Converting Parquet to CSV

![Converting Parquet to CSV](screenshots/06_python_parquet_to_csv.png)

**Figure 6: Converting the original taxi dataset to CSV.** I used PyArrow to read and write the dataset in batches of 50,000 records. This helped control memory usage and produced a CSV file that could be accessed using Oracle's external table feature. The conversion process reported **3,475,226 records written**.

### 2.7 Verifying the converted CSV

![Verifying the converted CSV](screenshots/07_python_csv_verification.png)

**Figure 7: Comparing the converted CSV with the original Parquet dataset.** I reopened the CSV using Python, counted its data records, checked its column names, and compared the row count against the Parquet metadata. The output confirmed **3,475,226 records, 20 columns, and matching record counts**. This verifies the expected structure and record count, but not every field value individually.

**Outcome:** The original trip data and taxi zone information were explored and prepared for Oracle. The initial 10,000-record pilot was followed by a complete, numbered-source import of all 3,475,226 records. Python preparation and the production import workflow are documented separately below.

## 3. Oracle Database Creation and Design

I configured **Oracle Database 21c XE** and created the `TAXI_PROJECT` schema. I then created **16 related project tables** with primary keys, foreign keys, and validation constraints.

| Area | Tables |
|---|---|
| Taxi information | `TAXI_ZONES`, `TAXI_TRIPS`, `VENDORS`, `RATE_CODES`, `PAYMENT_TYPES` |
| Import and data cleaning | `IMPORT_BATCHES`, `STG_TAXI_TRIPS`, `DATA_REJECTION_LOG` |
| Users and security | `USER_ACCOUNTS`, `ROLES`, `USER_ROLE_ASSIGNMENTS`, `AUDIT_LOG` |
| Alerts and prediction | `ALERT_RULES`, `ALERTS`, `PREDICTION_RUNS`, `DEMAND_FORECASTS` |

![Creating the TAXI_ZONES table](screenshots/01_create_taxi_zones.png)

**Figure 8: Creating the TAXI_ZONES table.** Oracle SQL Developer successfully executed the table creation statement.

![Verifying database tables](screenshots/16_all_database_tables.png)

**Figure 9: Verifying the database structure.** I checked that the 16 main project tables exist in the `TAXI_PROJECT` schema.

**SQL script:** [`sql/01_create_tables.sql`](sql/01_create_tables.sql)

### 3.1 Entity-relationship diagram (ERD)

I used **Oracle SQL Developer Data Modeler** to import the existing `TAXI_PROJECT` tables and create a relational diagram from their real primary-key and foreign-key definitions. The import reported **16 imported objects and zero failures**.

The full diagram is large, so I documented it in three overlapping sections to make key columns and relationships easier to read. In the simplified diagram, **P** identifies primary keys, **F** foreign keys, and **U** unique keys. The diagram displays key columns while the complete model retains the other table details.

**Part 1 - Taxi trips, reference data, and import processing**

![ER diagram part 1](screenshots/33_erd_part_1.png)

**Figure 10: Taxi records and related data-processing tables.** `TAXI_TRIPS` references `VENDORS`, `RATE_CODES`, `PAYMENT_TYPES`, and `TAXI_ZONES`. The two separate zone relationships identify pickup and drop-off locations. `STG_TAXI_TRIPS` is linked to `IMPORT_BATCHES`, and `DATA_REJECTION_LOG` references the staging records so rejected trips can be traced.

**Part 2 - Forecasts, alerts, and user references**

![ER diagram part 2](screenshots/33_erd_part_2.png)

**Figure 11: Prediction, alert, and user-related relationships.** `DEMAND_FORECASTS` references `PREDICTION_RUNS` and `TAXI_ZONES`; `ALERTS` can reference a rule, location, forecast, and acknowledging user. `PREDICTION_RUNS` also identifies the user who created a prediction run. These relationships support the prediction and alert features documented in Section 16.

**Part 3 - User roles and audit history**

![ER diagram part 3](screenshots/33_erd_part_3.png)

**Figure 12: User, role-assignment, and audit relationships.** `USER_ROLE_ASSIGNMENTS` connects `USER_ACCOUNTS` and `ROLES`, while `AUDIT_LOG` references the application user associated with an action. These tables provide the structure for later PL/SQL authorization checks and auditing.

The visual export is saved at [`docs/taxi_database_erd_backup.svg`](docs/taxi_database_erd_backup.svg). The editable Data Modeler design consists of [`docs/Taxi_Database_Model.dmd`](docs/Taxi_Database_Model.dmd) and its companion `docs/Taxi_Database_Model/` folder.

### 3.2 Database constraints verification

I queried Oracle's `USER_CONSTRAINTS` view to verify the constraints actually created in the database.

![Database constraint counts](screenshots/34_database_constraints_summary.png)

**Figure 13: Verified Oracle constraint counts.** The query returned the following results:

| Constraint type | Total |
|---|---:|
| Primary keys | 16 |
| Foreign keys | 20 |
| CHECK / NOT NULL | 120 |
| Unique constraints | 7 |

The **120 CHECK / NOT NULL** total includes both value-check conditions and mandatory-column constraints; it does **not** mean the project has 120 separate business rules. I also queried the foreign-key metadata to identify the actual parent and child columns used in the ER diagram.

## 4. Populating Reference Tables

I populated the small reference tables using SQL `INSERT INTO` statements, based on the published TLC code descriptions. These records make vendor IDs, rate codes, and payment type values easier to interpret.

![Vendor reference records](screenshots/17_vendor_records.png)

**Figure 14: Vendor reference records.** I inserted and verified **four vendors**.

![Rate code reference records](screenshots/18_rate_code_records.png)

**Figure 15: Rate-code reference records.** I inserted and verified **seven rate codes**.

![Payment type reference records](screenshots/19_payment_type_records.png)

**Figure 16: Payment-type reference records.** I inserted and verified **seven payment types**.

**SQL script:** [`sql/02_insert_lookup_data.sql`](sql/02_insert_lookup_data.sql)

## 5. Importing and Verifying Taxi Zones

Unlike the smaller lookup tables, I imported the **265 taxi zone records** from `taxi_zone_lookup.csv` using the Oracle SQL Developer Import Data Wizard.

![Previewing the taxi zone CSV](screenshots/03_csv_data_preview.png)

**Figure 17: Previewing the zone CSV file.** I confirmed that Oracle SQL Developer recognized the four source columns.

I selected the **Insert** method and mapped each CSV field to its corresponding Oracle column:

| CSV column | Oracle column |
|---|---|
| `LocationID` | `LOCATION_ID` |
| `Borough` | `BOROUGH` |
| `Zone` | `ZONE_NAME` |
| `service_zone` | `SERVICE_ZONE` |

![Checking the CSV column mapping](screenshots/12_final_column_mapping.png)

**Figure 18: Confirming the column mapping** before importing the CSV records.

![Successful taxi zone import](screenshots/13_import_success.png)

**Figure 19: Successful taxi zone import.** SQL Developer confirmed that the import completed and was committed.

![Verifying imported taxi zone records](screenshots/14_imported_zones.png)

**Figure 20: Verifying the imported zones.** Oracle queries confirmed **265 records, 265 unique location IDs**, and non-null values in all four imported fields.

![Summary of populated lookup tables](screenshots/20_lookup_data_summary.png)

**Figure 21: Summary of the reference data.** The four reference tables contain **4 vendors + 7 rate codes + 7 payment types + 265 taxi zones = 283 records**.

Additional screenshots from the import wizard are available in the [`screenshots/`](screenshots/) folder.

## 6. Reading the Main Trip Dataset with an Oracle External Table

Because the main taxi CSV contains millions of records, I configured an Oracle directory object named `TAXI_DATA_DIR` to give Oracle access to a local copy of the CSV file at `C:\TaxiData`. I then created an external table named `TAXI_TRIPS_EXT`.

An **external table** allows Oracle to query records stored in the CSV without first copying all of them into a regular Oracle table. The initial external table was used for exploration and the first manually staged batches. For the complete import, I created the numbered CSV and `TAXI_TRIPS_NUMBERED_EXT` so every source record could be imported once using a stable source-row number.

![Reading trip details from the external table](screenshots/26_external_table_trip_details.png)

**Figure 22: Reading sample trip details from the CSV through Oracle.** I retrieved taxi vendor IDs, pickup times, pickup location IDs, and fares from `TAXI_TRIPS_EXT`.

![Reading pickup locations and fares](screenshots/27_external_table_location_fares.png)

**Figure 23: Inspecting sample pickup-location IDs and fares** in the external table.

![Counting all records in the external table](screenshots/28_external_table_record_count.png)

**Figure 24: Confirming the main dataset record count.** Running `SELECT COUNT(*) FROM TAXI_TRIPS_EXT` returned **3,475,226**, matching the Python verification.

**SQL script:** [`sql/03_create_external_table.sql`](sql/03_create_external_table.sql)

**Current implementation:** Both the original (`TAXI_TRIPS_EXT`) and numbered (`TAXI_TRIPS_NUMBERED_EXT`) external tables were used in the workflow. **All 3,475,226 source records are now staged**, and all 37 import batches are completed. See [Section 15](#15-automated-full-dataset-import-and-data-quality-audit) for the final verification.

![Oracle service folder permissions](screenshots/25_oracle_service_folder_permissions.png)

**Oracle file-access setup:** The Windows folder permissions were checked for the Oracle service account so Oracle could read the local CSV through `TAXI_DATA_DIR`.

## 7. Preparing Import, Staging, Trip, and Rejection Identifiers

I created and verified four Oracle sequences to generate unique identifiers for batch registration, staging, accepted trips, and rejection-log entries.

| Sequence | Purpose | Setting |
|---|---|---|
| `SEQ_IMPORT_BATCHES` | Generate IDs in `IMPORT_BATCHES` | `START WITH 1`, `INCREMENT BY 1`, `NOCACHE` |
| `SEQ_STG_TAXI_TRIPS` | Generate IDs in `STG_TAXI_TRIPS` | `START WITH 1`, `INCREMENT BY 1`, `CACHE 1000` |
| `SEQ_DATA_REJECTION_LOG` | Generate IDs in `DATA_REJECTION_LOG` | `START WITH 1`, `INCREMENT BY 1`, `NOCACHE` |
| `SEQ_TAXI_TRIPS` | Generate IDs in `TAXI_TRIPS` | `START WITH 1`, `INCREMENT BY 1`, `CACHE 1000` |

![Verifying the import batch sequence](screenshots/29_import_batch_sequence.png)

**Figure 25: Verifying the import batch sequence.** Oracle confirmed that `SEQ_IMPORT_BATCHES` exists.

![Verifying the staging record sequence](screenshots/30_staging_sequence_verification.png)

**Figure 26: Verifying the staging sequence.** Oracle confirmed that `SEQ_STG_TAXI_TRIPS` exists with a cache size of 1,000.

![Verifying rejection log and import sequences](screenshots/40_sequence_verification.png)

**Figure 27: Verifying the rejection-log sequence and previously created import sequences.** SQL Developer confirmed the configured identifier generators. The `SEQ_TAXI_TRIPS` sequence was separately verified with increment 1 and cache size 1,000.

**SQL script:** [`sql/07_sequences_and_triggers.sql`](sql/07_sequences_and_triggers.sql). The identifier sequences are implemented; four operational triggers were subsequently created and tested, as documented in Section 14.

## 8. Initial Taxi Data Import and Quality Assessment

After configuring the Oracle external table and creating Import Batch 1, I loaded the first **1,000 taxi trip records** from `TAXI_TRIPS_EXT` into `STG_TAXI_TRIPS`.

The records were imported in groups of 250 using a PL/SQL cursor, `BULK COLLECT`, and `FORALL`. Each record received a unique staging identifier and was associated with Import Batch 1. The raw values were preserved in staging before validation.

### 8.1 Staging Import Verification

![Successful staging import](screenshots/35_staging_import_1000_records.png)

**Figure 28: Successful staging import of 1,000 raw taxi records.** The loading block fetched and inserted the data in groups of 250.

![Staging record verification](screenshots/36_staging_import_verification.png)

**Figure 29: Verification of imported staging records.** Oracle confirmed 1,000 records, 1,000 unique source row numbers, and a source row range of 1 to 1,000.

### 8.2 Initial Import Batch Tracking

Before cleaning, I registered the import in `IMPORT_BATCHES` and updated its total record count to 1,000. At that point, all records were still pending, and the batch status was `RUNNING`.

![Initial import batch statistics](screenshots/37_import_batch_statistics.png)

**Figure 30: Import Batch 1 before cleaning.** This historical screenshot shows the initial import statistics; the batch was subsequently completed by the cleaning procedure.

### 8.3 Data Quality Assessment Before Cleaning

I used SQL queries to examine the staged records and identify potential problems before defining the PL/SQL validation rules.

![Staging data quality profile](screenshots/38_staging_data_quality_profile.png)

**Figure 31: Initial data-quality profile.** The investigation found 13 records with negative fares and 6 records with zero or negative trip distances. No missing or invalid pickup/drop-off timestamps or location IDs were found in the initial checks.

![Detailed data quality investigation](screenshots/39_data_quality_issue_details.png)

**Figure 32: Detailed inspection of potentially invalid taxi records.** The query identified 19 distinct records requiring investigation.

Additional checks found zero invalid vendor, rate-code, payment-type, pickup-zone, and drop-off-zone references; no negative passenger counts; and no invalid store-and-forward flags. There were 14 records with zero passengers, which were treated as possible unknown values rather than automatically rejected. One trip had identical pickup and drop-off timestamps. No candidate duplicates were found using the seven fields compared, and no trips exceeded the three-hour review threshold; the longest measured duration was 95.33 minutes.

These checks guided the rules used by the cleaning procedure. Negative fare transactions were excluded from the normal trip-analysis table under the project's defined cleaning policy, while their original staging values and rejection reasons were retained.

**SQL scripts:**
- [`sql/02_import_staging_tables.sql`](sql/02_import_staging_tables.sql)
- [`sql/11_load_staging_data.sql`](sql/11_load_staging_data.sql)
- [`sql/12_update_import_batch.sql`](sql/12_update_import_batch.sql)
- [`sql/13_profile_staging_data_quality.sql`](sql/13_profile_staging_data_quality.sql)
- [`sql/14_load_batch_2.sql`](sql/14_load_batch_2.sql)
- [`sql/15_process_batch_2.sql`](sql/15_process_batch_2.sql)

## 9. PL/SQL Data Cleaning, Rejection Logging, and Verification

I implemented and successfully tested the reusable `PRC_CLEAN_TAXI_BATCH(p_batch_id)` procedure in [`sql/08_packages_and_procedures.sql`](sql/08_packages_and_procedures.sql). It processes pending staging records for a specified import batch using an explicit cursor and `BULK COLLECT` with a fetch limit of 200.

For each staged record, the procedure validates the raw values, inserts accepted trips into `TAXI_TRIPS`, and marks rejected records in `STG_TAXI_TRIPS`. Each applicable problem is written separately to `DATA_REJECTION_LOG`, allowing one record to have more than one rejection reason. Original raw staging values are retained. Once the processing finishes, it updates `IMPORT_BATCHES` and commits; an unexpected error triggers a rollback of that run.

### 9.1 Validation Rules Implemented

| Validation area | Processing rule |
|---|---|
| Pickup and drop-off timestamps | Require parseable timestamps and reject missing or invalid required values |
| Trip chronology | Reject drop-off before pickup or identical pickup and drop-off timestamps |
| Trip distance | Require a positive numeric distance |
| Fare amount | Require a numeric fare and reject negative fares under the trip-analysis policy |
| Total amount | Require a present, numeric total amount |
| Passenger count | If provided, require a nonnegative integer within the database field range; zero is allowed |
| Reference IDs | Check vendor, rate code, payment type, pickup zone, and drop-off zone against their lookup tables when applicable; pickup and drop-off zones are required |
| Store-and-forward flag | Allow `Y` or `N` when provided |
| Numeric conversion | Log invalid numeric values before attempting to load them |
| Duplicate processing | Select only `PENDING` staging records and prevent a completed batch from being processed again |

A rate code of `99`, payment type of `5`, and location IDs `264` and `265` are not automatically rejected solely because they represent unknown or special reference values: they exist in the lookup tables. Unusual fares, passenger counts, and trip durations can be reviewed separately from hard rejection rules.

### 9.2 Batch 1 Cleaning Results

![Cleaning procedure execution and summary](screenshots/41_cleaning_procedure_execution.png)

**Figure 33: Successful execution of the taxi cleaning procedure.** SQL Developer reported the processing of 1,000 staged records, with 981 accepted trips, 19 rejected records, and 20 recorded rejection reasons.

| Metric | Verified result |
|---|---:|
| Raw staged records processed | 1,000 |
| Accepted trips inserted into `TAXI_TRIPS` | 981 |
| Rejected staged records | 19 |
| Rejection-log entries | 20 |
| Remaining pending records | 0 |
| Acceptance rate | 98.1% |
| Rejection rate | 1.9% |
| Final import batch status | `COMPLETED` |

![Verification of accepted trips, rejected records and log entries](screenshots/42_cleaning_results_verification.png)

**Figure 34: Database verification after cleaning.** The staging status totals, Import Batch 1 statistics, rejection reasons, and accepted trip count were checked with independent SQL queries.

| Rejection error code | Log entries | Distinct affected records |
|---|---:|---:|
| `NEGATIVE_FARE` | 13 | 13 |
| `INVALID_DISTANCE` | 6 | 6 |
| `ZERO_DURATION` | 1 | 1 |
| **Total** | **20** | **19 unique rejected records across categories** |

The 20 reasons affect 19 distinct taxi records because one zero-duration record also has an invalid distance. This verifies the multiple-rejection-reasons design.

### 9.3 Duplicate-Prevention Verification

I executed `PRC_CLEAN_TAXI_BATCH(1)` a second time after the batch had been completed. The procedure returned `No pending records in batch 1` without loading any additional trips or creating new rejection logs.

![Duplicate prevention test output](screenshots/43_duplicate_prevention_verification.png)

**Figure 35: Re-running a completed batch without duplicating data.** Oracle confirmed that the accepted trip count remained at 981 and the rejection reason count remained at 20.

| Verification | Result |
|---|---|
| Second procedure execution | Successful |
| Pending records in Batch 1 | 0 |
| Accepted trips after second execution | 981 (unchanged) |
| Rejection-log entries after second execution | 20 (unchanged) |

### 9.4 Batch 2 Import and Cleaning Results

After verifying Batch 1, I registered Import Batch 2 and imported the next **9,000 source records**, covering source rows **1,001 to 10,000**. The import used a PL/SQL cursor with `BULK COLLECT` and `FORALL`, fetching and inserting records in groups of 250. Oracle confirmed 9,000 staged records, 9,000 unique source row numbers, and the expected first and last source rows.

![Batch 2 import execution](screenshots/44_batch_2_import_execution.png)

**Figure 36: Batch 2 import execution.** The import script completed successfully after inserting 9,000 records and left Batch 2 in `RUNNING` status while the records awaited cleaning.

![Batch 2 import verification](screenshots/45_batch_2_import_verification.png)

**Figure 37: Batch 2 staging verification.** Oracle confirmed 9,000 staged records, 9,000 unique source rows, and a source-row range from 1,001 to 10,000.

I then reused `PRC_CLEAN_TAXI_BATCH(2)` to validate the second batch. The procedure processed all 9,000 records and updated the staging statuses and import-batch statistics.

![Batch 2 cleaning execution](screenshots/46_batch_2_cleaning_execution.png)

**Figure 38: Batch 2 cleaning execution.** The procedure examined 9,000 records, accepted 8,670, rejected 330, and logged 344 rejection reasons.

![Batch 2 processing status](screenshots/47_batch_2_processing_status.png)

**Figure 39: Batch 2 processing-status and rejection verification.** The query results show 8,670 accepted records, 330 rejected records, and Batch 2 marked `COMPLETED`. The rejection categories recorded for this batch were 217 `NEGATIVE_FARE` entries and 127 `INVALID_DISTANCE` entries.

### 9.5 Combined Results for 10,000 Source Records

The final verification combined the results from both completed batches.

![Overall 10,000-record summary](screenshots/48_dataset_10000_records_summary.png)

**Figure 40: Combined 10,000-record processing summary.** Oracle confirmed that all 10,000 staged records were processed, with 9,651 accepted trips, 349 rejected records, and no pending records.

| Metric | Batch 1 | Batch 2 | Combined total |
|---|---:|---:|---:|
| Staged records | 1,000 | 9,000 | **10,000** |
| Accepted trips | 981 | 8,670 | **9,651** |
| Rejected records | 19 | 330 | **349** |
| Rejection-log entries | 20 | 344 | **364** |
| Pending records | 0 | 0 | **0** |
| Batch status | `COMPLETED` | `COMPLETED` | Both completed |

The 364 rejection-log entries represent 349 rejected records because some records have more than one validation issue. The accepted-trip total is the number of records inserted into `TAXI_TRIPS`; the rejected records remain available in staging with their rejection reasons recorded in `DATA_REJECTION_LOG`.

**Implementation outcome:** The staging-to-cleaned-data workflow is operational and verified across two batches. The reusable procedure processed 10,000 staged source records, inserted 9,651 accepted trips, and recorded 349 rejected records with 364 rejection-log entries.

## 10. Required PL/SQL Programming Features and Website Plan

The project uses the programming features specified for the course. The table below summarizes the database implementation through the January reporting milestone. Later prediction and alert additions are described in Section 16.

| Required feature | Planned use in this project | Current status |
|---|---|---|
| Procedures | Import and clean taxi batches, manage processing, and support reports | `PRC_CLEAN_TAXI_BATCH`, `PRC_IMPORT_NEXT_TAXI_BATCH`, and `PRC_IMPORT_ALL_REMAINING` implemented and tested |
| Functions | Reusable calculations and validation operations | Reusable functions implemented in processing, analytics, and security packages; protected Analyst metrics are documented in Section 16 |
| Cursors | Read staged records for controlled processing | Explicit cursors implemented in import and cleaning workflows |
| Packages | Organize related data-processing, security, and reporting procedures and functions | `PKG_TAXI_PROCESSING`, `PKG_TAXI_ANALYTICS`, `PKG_USER_SECURITY`, and `PKG_TAXI_PERIOD_REPORTS` compiled and tested |
| Triggers | Perform automatic database actions and support audit history | Four initial triggers passed 26 tests; additional forecast and alert-status triggers are documented in Section 16 |
| Custom exceptions | Raise clear application-specific errors when business rules or operations fail | Application-specific validation, authorization, and import errors implemented and tested |
| `BULK COLLECT` and `FORALL` | Fetch and insert staging records in groups to reduce row-by-row processing | Used in the automated full-dataset import and validated in the completed batch workflow |

### Website Interface (Selected Option A)

I selected **Flask** for the website backend and **Plotly** for interactive charts. The local website now provides authenticated, role-controlled access to dashboards, reports, forecasts, alerts, trip management, and administration. Business validation and authorization remain in Oracle PL/SQL. The completed website work and tests are described in Sections 17–21.


## 11. Taxi Processing Package, Functions, and Custom Exception Tests

I created the `PKG_TAXI_PROCESSING` package to organize reusable taxi-processing functions and a batch-processing entry point. The package specification and package body were compiled successfully in Oracle Database 21c XE and both objects were verified with status `VALID`.

**SQL scripts:**
- [`sql/16_create_taxi_processing_package.sql`](sql/16_create_taxi_processing_package.sql)
- [`sql/17_test_taxi_processing_package.sql`](sql/17_test_taxi_processing_package.sql)

### 11.1 Functions Implemented

| Function | Purpose |
|---|---|
| `CALCULATE_TRIP_DURATION` | Calculates the duration between pickup and drop-off timestamps in minutes. It raises an application-specific error when either timestamp is missing or drop-off is not later than pickup. |
| `IS_VALID_STORE_FLAG` | Checks whether a store-and-forward value is `Y` or `N`; a missing value is treated as allowed by this function. |
| `IS_VALID_PASSENGER_COUNT` | Checks whether a supplied passenger count is a nonnegative integer within the database field range. A missing value is treated as allowed by this function. |

### 11.2 Package Procedure

The package also exposes `PROCESS_BATCH(p_batch_id)`. It checks that the supplied batch ID is positive and exists in `IMPORT_BATCHES`, then calls the existing `PRC_CLEAN_TAXI_BATCH` procedure. This reuses the tested cleaning implementation instead of maintaining a second copy of the cleaning logic.

The package procedure compiled as part of the package body and was subsequently used successfully in automated full-dataset cleaning of 37 batches.

### 11.3 Custom Exceptions

The package declares two application-specific exceptions:

- `e_invalid_batch_id` (`-20010`) for an invalid or nonexistent import batch.
- `e_invalid_trip_time` (`-20011`) for missing timestamps or a drop-off time that is not later than pickup.

The invalid-trip-time exception was exercised in the package test script and produced the message `ORA-20011: Drop-off must occur after pickup.` Additional tests for the invalid-batch exception remain part of the next testing stage.

### 11.4 Package Compilation and Test Results

![Taxi processing package compilation](screenshots/49_taxi_processing_package_compilation.png)

**Figure 41: Successful compilation of the `PKG_TAXI_PROCESSING` package specification and body.** Oracle verified both package objects with status `VALID`.

![Taxi processing package tests](screenshots/50_taxi_processing_package_tests.png)

**Figure 42: Function and custom-exception test results.** The tests returned a 30-minute trip duration, accepted `Y` and `N` flags, identified `X` as invalid, accepted passenger counts of 4 and 0, rejected a passenger count of -2, and raised the expected invalid-trip-time exception. All eight test outputs completed successfully.

The package provides the first reusable function and package implementation for the system. Further packages will organize analytics, reporting, and user-security operations as those features are developed.


## 12. Taxi Analytics Package

I implemented the `PKG_TAXI_ANALYTICS` package to provide
reusable calculations and analytical results for the
Taxi Fare and Passenger Demand Management System.

### Functions Implemented

- `GET_TOTAL_TRIPS`: Counts accepted taxi trips.
- `GET_TOTAL_REVENUE`: Calculates total recorded trip revenue.
- `GET_AVERAGE_FARE`: Calculates the average taxi fare.
- `GET_AVERAGE_DISTANCE`: Calculates the average trip distance.

### Procedure Implemented

- `GET_TOP_PICKUP_ZONES`: Retrieves the busiest pickup
  locations and their trip counts using a SYS_REFCURSOR.

The procedure accepts a result limit and optional pickup timestamps. The date filter includes the start time and excludes the end time. The original call with a limit and a result cursor still covers all accepted trips.

### Analytics Test Results

The figures below come from the initial 10,000-record pilot, which had 9,651 accepted trips. Section 15.5 gives the verified January results for the complete import.

| Metric | Result |
|---|---:|
| Accepted taxi trips | 9,651 |
| Total recorded revenue | 257,551.79 |
| Average fare | 18.09 |
| Average trip distance | 2.98 miles |
| Busiest pickup location | East Village |
| East Village pickup trips | 533 |

The top ten pickup locations were also successfully retrieved.

The invalid result-limit test returned the expected
ORA-20021 application error.

Both the package specification and package body
compiled successfully.

![Analytics package compilation](screenshots/51_taxi_analytics_package_compilation.png)

**Figure 43: Successful compilation of the taxi analytics package.**

![Analytics package test results](screenshots/52_taxi_analytics_package_test_results.png)

**Figure 44: Execution results of taxi analytics functions and busiest-location analysis.**

### SQL Scripts

- `sql/18_create_taxi_analytics_package.sql`
- `sql/19_test_taxi_analytics_package.sql`

These analytics operations will provide data for the
website dashboard and its visualizations.


## 13. User Security and Role-Based Access Control

I implemented the first user-security module to control
application accounts, role assignments and access permissions.

The security system uses four existing Oracle tables:
`USER_ACCOUNTS`, `ROLES`, `USER_ROLE_ASSIGNMENTS`
and `AUDIT_LOG`.

### 13.1 System Roles

Three application roles were created and verified:

| Role | Responsibilities |
|---|---|
| ADMINISTRATOR | Manages users, roles and system operations |
| OPERATOR | Imports, cleans and manages taxi data |
| ANALYST | Views analytics, reports and demand predictions |

![Security roles verification](screenshots/53_security_roles_verification.png)

**Figure 45: Creation and verification of the three application security roles.**

### 13.2 User Security Package

I implemented `PKG_USER_SECURITY` with procedures
and functions for managing application security.

The package supports:

- Creating user accounts.
- Activating and deactivating accounts.
- Assigning roles to users.
- Revoking existing role assignments.
- Checking whether an account is active.
- Checking whether a user has an active role.
- Denying access when required permissions are missing.

New accounts are initially created as INACTIVE
and require activation before accessing protected operations.

The `SEQ_USER_ACCOUNTS` sequence was also created
to generate unique user identifiers.

### 13.3 Custom Security Exceptions

The package raises application-specific errors when:

- A user account is inactive.
- A required role is missing or inactive.
- A requested user or role does not exist.
- An account status is invalid.
- Duplicate usernames or emails are submitted.
- An unauthorized database connection attempts
  a restricted administrative operation.

### 13.4 Security Testing

Both the package specification and package body
compiled successfully and were verified as VALID.

![Security package compilation](screenshots/54_user_security_package_compilation.png)

**Figure 46: Successful compilation and verification of the user security package.**

The package was tested using a temporary application user.

| Test | Result |
|---|---|
| Create an inactive account | PASS |
| Verify initial inactive status | PASS |
| Assign the ANALYST role | PASS |
| Deny access to an inactive user | PASS |
| Activate the account | PASS |
| Permit access to the ANALYST role | PASS |
| Deny access to an unauthorized role | PASS |
| Revoke the assigned role | PASS |
| Verify account deactivation | PASS |

All nine security tests passed.

The temporary test account and its role assignment
were rolled back after testing. Oracle confirmed
that zero temporary test users remained.

![Security authorization tests](screenshots/55_user_security_authorization_tests.png)

**Figure 47: Successful verification of nine security tests and cleanup of the temporary test account.**

### 13.5 Website Security Integration

The website authenticates users with their Oracle login and connects that login to an active application account through the database mapping. Oracle checks application roles before protected actions are executed. A separate Analyst login was tested through the website and database: Analyst reports were allowed, while Operator and Administrator functions and direct access to the trip table were denied. The later website and role-assignment tests are described in Sections 17 and 20.

The schema-owner connection has its own database-owner privileges and should not be used as evidence of the restrictions applied to separate users.

### SQL Scripts

- `sql/20_setup_security_roles.sql`
- `sql/21_create_user_security_package.sql`
- `sql/22_test_user_security_package.sql`



## 14. Database Triggers and Audit History

Four database triggers were initially implemented and tested
to automate important operations in the Taxi Fare
and Passenger Demand Management System.

These triggers support user security auditing,
data consistency, automatic trip-duration calculations,
and staging record processing.

### 14.1 Account Status Audit Trigger

**Trigger:** `TRG_AUDIT_ACCOUNT_STATUS`

This trigger automatically records changes to user
account statuses in the `AUDIT_LOG` table.

It captures account activation and deactivation,
including the previous status, new status, database
username, affected record, and action timestamp.

The trigger ignores updates where the account
status remains unchanged.

The trigger compiled successfully and passed five tests.

![Account audit trigger compilation](screenshots/56_account_audit_trigger_compilation.png)

**Figure 48: Successful compilation and verification of the account status audit trigger.**

![Account audit trigger tests](screenshots/57_account_audit_trigger_tests.png)

**Figure 49: Account activation and deactivation audit records verified during testing.**

### 14.2 User Role Assignment Audit Trigger

**Trigger:** `TRG_AUDIT_ROLE_ASSIGNMENT`

This trigger tracks changes to application role
assignments.

It automatically records three important actions:

- ROLE_ASSIGNED
- ROLE_REVOKED
- ROLE_REACTIVATED

The audit records identify the affected user-role
assignment, action type, previous status, new status,
and database username.

Repeating an already-active role assignment does not
create an unnecessary audit record.

The trigger compiled successfully and passed six tests.

![Role audit trigger compilation](screenshots/58_role_audit_trigger_compilation.png)

**Figure 50: Successful compilation and verification of the role assignment audit trigger.**

![Role audit trigger tests](screenshots/59_role_audit_trigger_tests.png)

**Figure 51: Verification of role assignment, revocation, reactivation, and automatic audit history.**

### 14.3 Automatic Trip Duration Trigger

**Trigger:** `TRG_SET_TRIP_DURATION`

This trigger automatically calculates trip duration
using pickup and drop-off timestamps.

The result is stored in the
`TRIP_DURATION_MINUTES` column of `TAXI_TRIPS`.

The calculation considers days, hours, minutes,
and seconds, converting the total duration into minutes.

The trigger also rejects trips where the drop-off
time is earlier than or equal to the pickup time.

The trigger was tested using an existing accepted trip.
All temporary changes were rolled back successfully.

The trigger compiled successfully and passed eight tests.

![Trip duration trigger compilation](screenshots/60_trip_duration_trigger_compilation.png)

**Figure 52: Successful compilation of the automatic taxi trip duration trigger.**

![Trip duration trigger tests](screenshots/61_trip_duration_trigger_tests.png)

**Figure 53: Successful verification of duration calculations, invalid time rejection, and restoration of the original trip.**

### 14.4 Automatic Staging Processing Timestamp Trigger

**Trigger:** `TRG_SET_STAGING_PROCESSED_AT`

This trigger automatically maintains the
`PROCESSED_AT` timestamp in `STG_TAXI_TRIPS`.

Its behavior depends on the processing status:

| Processing Status | Automatic Action |
|---|---|
| PENDING | Clears the processing timestamp |
| ACCEPTED | Records the processing timestamp |
| REJECTED | Records the processing timestamp |
| Repeated status | Preserves the existing timestamp |

This ensures that processing timestamps are
maintained consistently whenever staging records
change their processing status.

The trigger compiled successfully and passed
seven tests.

All temporary test records were rolled back.

![Staging timestamp trigger compilation](screenshots/62_staging_timestamp_trigger_compilation.png)

**Figure 54: Successful compilation and verification of the staging processing timestamp trigger.**

![Staging timestamp trigger tests](screenshots/63_staging_timestamp_trigger_tests.png)

**Figure 55: Verification of seven staging timestamp tests, temporary record cleanup, and unchanged dataset counts.**

### 14.5 Trigger Testing Summary

| Trigger | Tests Passed | Compilation |
|---|---:|---|
| TRG_AUDIT_ACCOUNT_STATUS | 5/5 | VALID |
| TRG_AUDIT_ROLE_ASSIGNMENT | 6/6 | VALID |
| TRG_SET_TRIP_DURATION | 8/8 | VALID |
| TRG_SET_STAGING_PROCESSED_AT | 7/7 | VALID |
| **Total** | **26/26** | **All VALID** |

The four initial triggers compiled successfully and were
verified as ENABLED.

The tests confirmed that the automatic actions
worked correctly without leaving temporary test data.

Immediately after the trigger tests, the database still contained the **initial pilot totals**: 10,000 processed staging records, 9,651 accepted records, and 349 rejected records. These values were later superseded by the successful full-dataset import in Section 15.

### 14.6 Audit History Implementation

The `AUDIT_LOG` table records account-status changes
and role-assignment activities automatically.

The `SEQ_AUDIT_LOG` sequence generates unique audit IDs.

Audit records include the affected record, action
type, database username, previous value, new value,
and timestamp.

At this initial milestone, the implementation identified the database
connection responsible for each change. The later mapped application-user
attribution and its database tests are described in Section 16. Website
authentication and end-to-end audit testing remain to be implemented.

### 14.7 SQL Scripts

The implementation and testing scripts are:

- `sql/23_create_account_audit_trigger.sql`
- `sql/24_test_account_audit_trigger.sql`
- `sql/25_create_role_assignment_audit_trigger.sql`
- `sql/26_test_role_assignment_audit_trigger.sql`
- `sql/27_create_trip_duration_trigger.sql`
- `sql/28_test_trip_duration_trigger.sql`
- `sql/29_create_staging_timestamp_trigger.sql`
- `sql/30_test_staging_timestamp_trigger.sql`


## 15. Automated Full-Dataset Import and Data Quality Audit

After testing the initial 10,000-record pilot, I expanded the Oracle workflow to process the entire January 2025 NYC TLC Yellow Taxi source dataset. The original 20 data fields were preserved in a numbered CSV containing an additional `SOURCE_ROW_NUMBER` column. Python checks confirmed **3,475,226 sequential source-row identifiers** and that all 20 original fields matched the unnumbered CSV. The source alignment of the first 110,000 staged records was also checked in Oracle with **zero mismatches**.

### 15.1 Numbered Source and Automated Batch Procedures

I created `TAXI_TRIPS_NUMBERED_EXT` to read the numbered CSV and implemented two reusable PL/SQL procedures:

| Object | Purpose |
|---|---|
| `PRC_IMPORT_NEXT_TAXI_BATCH` | Identifies the next unprocessed source range, creates its batch, stages records using an explicit cursor, `BULK COLLECT`, and `FORALL`, then invokes the existing PL/SQL processing package. |
| `PRC_IMPORT_ALL_REMAINING` | Repeatedly invokes the next-batch procedure, verifies source coverage and processing totals, and can recover a fully staged batch whose records are still all pending. |

The controller was tested separately for both **recovery of a staged batch** and **creation and processing of a new batch**. It stops on detected inconsistencies rather than silently restarting an unsafe state. Successful batches commit independently; the workflow is intended to run in a single import session rather than as a concurrent multi-worker system.

**Main SQL scripts:**

- [`sql/35_create_numbered_external_table.sql`](sql/35_create_numbered_external_table.sql)
- [`sql/36_verify_numbered_source_alignment.sql`](sql/36_verify_numbered_source_alignment.sql)
- [`sql/37_create_automated_batch_import.sql`](sql/37_create_automated_batch_import.sql)
- [`sql/38_test_automated_batch_import.sql`](sql/38_test_automated_batch_import.sql)
- [`sql/39_create_full_import_controller.sql`](sql/39_create_full_import_controller.sql)
- [`sql/40_test_full_import_controller.sql`](sql/40_test_full_import_controller.sql)
- [`sql/41_run_remaining_automated_import.sql`](sql/41_run_remaining_automated_import.sql)

![Automated batch import procedure compilation](screenshots/66_automated_batch_import_procedure.png)

**Figure 56: Automated import procedure compilation.** Oracle SQL Developer verified that `PRC_IMPORT_NEXT_TAXI_BATCH` compiled successfully with `VALID` status and no compilation errors.

![Full automated import execution](screenshots/67_full_automated_import_execution.png)

**Figure 57: Automated import execution.** The import controller verified the next numbered source range, registered a batch, staged 100,000 source records, and invoked PL/SQL cleaning.

### 15.2 Complete Source Dataset — Final Verified Results

The import began with the tested pilot batches and finished with an automated controller run for the remaining source records. **All 37 recorded batches completed successfully** and no source records remain unprocessed.

| Verification metric | Final result |
|---|---:|
| Original source rows | **3,475,226** |
| Source rows staged in Oracle | **3,475,226** |
| Unique staged source-row numbers | **3,475,226** |
| First and last source row | **1 — 3,475,226** |
| Accepted trips in `TAXI_TRIPS` | **3,253,310** |
| Rejected staging records | **221,916** |
| Pending staging records | **0** |
| Completed import batches | **37** |
| Remaining source records | **0** |
| Oracle schema segment allocation at final verification | **1,163.94 MB** |

The accepted and rejected counts add to the full source count, and the staged source-row identifiers are unique and contiguous. Approximately **93.61%** of source records were accepted under the project's normal-trip validation policy and **6.39%** were rejected.

![Automated import completion](screenshots/68_full_automated_import_completion.png)

**Figure 58: Full automated import completion.** The controller reported successful completion of the final batch, with all 3,475,226 records staged and zero source records remaining.

![Final dataset import verification](screenshots/69_final_dataset_import_verification.png)

**Figure 59: Independent Oracle verification of the completed dataset.** SQL queries confirmed 37 completed batches, correct source-row coverage, 3,253,310 accepted trips, 221,916 rejected records, zero pending records, and the final schema storage allocation.

### 15.3 Rejection Reasons and Flex Fare Investigation

All rejected records were retained in `STG_TAXI_TRIPS`, with one or more corresponding entries in `DATA_REJECTION_LOG`. The full-dataset rejection audit returned:

| Rejection code | Logged occurrences |
|---|---:|
| `NEGATIVE_FARE` | 144,118 |
| `INVALID_DISTANCE` | 90,893 |
| `ZERO_DURATION` | 1,927 |
| `INVALID_TIME_ORDER` | 124 |
| **Total rejection reasons** | **237,062** |

There are more reason entries than rejected records because a single record can fail multiple rules. Analysis of Batches 30–37 showed that rejection rates increased sharply from approximately 3% to above 20% beginning in Batch 32. This coincided with a much larger share of **payment type `0` (Flex Fare)** records containing negative fare amounts, nonpositive trip distances, or both. Individual examples confirmed these raw values. The association does **not** prove the original records were incorrectly reported: negative fares can be transaction adjustments, and a zero recorded distance can also indicate unavailable or special-case data. Such records are excluded by the project's defined normal-trip analysis rules but remain available for auditing.

**Data-quality audit SQL scripts:**

- [`sql/42_audit_data_rejections.sql`](sql/42_audit_data_rejections.sql)
- [`sql/43_analyze_rejection_reasons.sql`](sql/43_analyze_rejection_reasons.sql)

### 15.4 Initial Hourly Demand View Verification

The `VW_ANALYTICS_HOURLY_PICKUPS` view and its verification queries were created as part of the earlier analytical groundwork. The screenshots below document that initial testing. Section 15.5 uses a view that retains the calendar date and hour to verify hourly demand for January 2025.

![Initial hourly demand view](screenshots/64_hourly_demand_view_results.png)

**Figure 60: Initial hourly taxi demand view results.** Demonstrates the structure of the hourly pickup aggregation.

![Hourly demand view verification](screenshots/65_hourly_demand_verification.png)

**Figure 61: Initial hourly demand verification.** Shows independent verification of the earlier view output.

**SQL scripts:** [`sql/31_create_hourly_demand_view.sql`](sql/31_create_hourly_demand_view.sql) and [`sql/32_test_hourly_demand_view.sql`](sql/32_test_hourly_demand_view.sql).

### 15.5 January 2025 pickup demand, fares, and distances

I counted one pickup per accepted trip and assigned it to the zone where the trip started. Of the 3,253,310 accepted trips, 3,253,288 had a January 2025 pickup. All the results below use those trips. Recorded fare is the sum of `FARE_AMOUNT`. The earlier pilot's recorded revenue used `TOTAL_AMOUNT`, which also includes other charges.

| January measure | Verified result |
|---|---:|
| Accepted pickups in the reporting period | 3,253,288 |
| Average fare per trip | $18.22 |
| Average distance per trip | 5.51 miles |
| Total recorded fare | $59,272,730.71 |

**Where were pickups concentrated?** Midtown Center led with 161,347 pickups (4.96%). The ten busiest zones accounted for 1,238,414 pickups (38.07%). Nine were in Manhattan. JFK Airport in Queens ranked fourth.

![Top ten January pickup locations](screenshots/70_january_top_pickup_zones.png)

**Figure 62.** The January PL/SQL ranking matched the independent query on individual trips for all ten locations and counts.

**When were pickups busiest?** The busiest hour was 6 PM to 7 PM, with 236,524 trips (7.27%). Across January, 1,073,969 pickups (33.01%) occurred between 3 PM and 8 PM. The five Thursdays averaged 114,353 pickups each, followed by the four Saturdays at 112,864 each. I ranked weekdays by the average per observed day because January contained different numbers of each weekday. The weekday report accounted for all 31 days.

![Five busiest pickup hours in January](screenshots/71_january_peak_pickup_hours.png)

**Figure 63.** Each percentage uses all 3,253,288 January pickups as its denominator.

**Which pickup zones generated the largest recorded fares?** JFK Airport ranked first with $8,446,697.50 from 134,865 pickups and an average fare of $62.63. LaGuardia Airport ranked second with $4,512,023.82. Midtown Center had the most pickups and ranked third by recorded fares, with $2,431,848.37 and an average fare of $15.07.

![January fare summary and fare ranking checked against the trip records](screenshots/72_january_fare_reports.png)

**Figure 64.** The fare and distance test checked the summary and verified all ten fare-zone rows against an independent query on individual trips. The sum across all zones matched $59,272,730.71.

#### Reproducing the January results

`VW_ANALYTICS_ZONE_HOUR` summarizes pickups by zone and calendar hour. It stores sums and counts so the monthly averages give each trip equal weight. `PKG_TAXI_PERIOD_REPORTS` accepts a start day and an exclusive end day and returns its report rows through a cursor. For January I used 1 January and 1 February 2025.

| Report | Independent SQL | PL/SQL test |
|---|---|---|
| Top pickup zones | [44. Pickup demand](sql/44_verify_january_pickup_demand.sql) | [45. January pickup ranking](sql/45_test_january_top_pickup_zones.sql) |
| Peak hours | [46. Hourly demand](sql/46_verify_january_hourly_demand.sql) | [52. January peak hours](sql/52_test_january_peak_hours.sql) |
| Weekdays | [47. Weekday demand](sql/47_verify_january_weekday_demand.sql) | [53. January weekdays](sql/53_test_january_weekday_demand.sql) |
| Fares and distances | [48. Fare and distance summary](sql/48_verify_january_fare_and_distance.sql) | [54. January fare reports](sql/54_test_january_fare_reports.sql) |
| Zones by recorded fare | [49. Fare ranking](sql/49_verify_january_fares_by_pickup_zone.sql) | [54. January fare reports](sql/54_test_january_fare_reports.sql) |

For an existing loaded schema, compile the [updated pickup analytics package](sql/18_create_taxi_analytics_package.sql) before running script 45. Create the [zone and hour view](sql/50_create_zone_hourly_analytics_view.sql), then compile the [period reports package](sql/51_create_taxi_period_reports.sql) before running scripts 52–54.

## 16. Business Rules, Forecasts, and Alerts

This milestone extends the earlier import, security, and January reporting work with data-quality review, protected report actions, a historical prediction comparison, and forecast-based alerts. The saved runs and alerts described below were verified in the development database. The subsequent website integration and tests are described in Sections 17–21.

### 16.1 Reviewing accepted trip distances and charges

The review covered all **3,253,310 accepted trips**. The median recorded distance was **1.70 miles**, the 99th percentile was **19.58 miles**, the 99.9th percentile was **28.90 miles**, and the maximum was **276,099.95 miles**. The largest values in the accepted table matched their source values in staging. These observations show that unusual values in the source can affect averages.

`FN_IS_LONG_TRIP` and `VW_LONG_TRIP_REVIEW` flag distances **greater than 30 miles** for review. The boundary test returned `0` at 30 miles and `1` above 30 miles. The view identified **2,620 accepted trips** above the threshold. Flagged trips remain in the accepted data for further review.

![Long-trip review boundary and count](screenshots/73_long_trip_distance_review_rule.png)

The charge review compared recorded amounts across the accepted trips. For example, one source record contained a base fare of **$863,372.12**, and another had a total amount of **−$7.75**. `FN_CHARGE_REVIEW_REASON` and `VW_TRIP_CHARGE_REVIEW` identify negative amounts and values above field-specific review limits. The limits were informed by the distribution of positive amounts. The tests checked the rule boundaries and the two source examples. These flags identify amounts to investigate and do not automatically alter the trips.

![Charge review boundaries and source examples](screenshots/74_trip_charge_review_rule.png)

Payment codes were also checked across the accepted trips. All **3,253,310** matched a known payment code. The boundary test verified that a missing payment code and the registered code `5` (`Unknown`) are allowed, while an unregistered code is blocked by the payment foreign key.

![Payment-code boundary tests](screenshots/75_payment_code_boundary_tests.png)

The all-accepted-trip dashboard functions returned **$88,102,833.10** for the sum of `TOTAL_AMOUNT`, **$18.22** for average `FARE_AMOUNT`, and **5.51 miles** for average recorded distance. These values use all accepted trips, including the 22 pickups outside January. The January fare total in Section 15.5 uses `FARE_AMOUNT` and the January pickup-date range.

### 16.2 Protected actions and audit history

The database-session mapping in `TAXI_LOGIN_MAP` links an Oracle login to an application account. `PRC_REQUIRE_SESSION_ROLE` checks that the mapped account is active and has the required role. Protected Analyst entry points were added for the trip count, dashboard metrics, pickup-zone report, peak hours, weekday demand, fare and distance summary, and fare-zone ranking. Protected Operator and Administrator actions were also created for selected import, account, role, and alert operations.

Tests checked active, unauthorized, inactive, and unmapped account cases. A separate Oracle test login verified that an Analyst could call the protected trip-count report while Operator and Administrator actions and direct access to `TAXI_TRIPS` were denied. Separate-login tests also checked the Operator import entry point and Administrator account and role actions. The temporary test login and its test data were cleaned up afterward. The later protected report packages were tested through the `TAXI_PROJECT` session with temporary mapped application accounts.

![Separate Analyst login access tests](screenshots/82_separate_analyst_access_tests.png)

![Separate Administrator action and audit tests](screenshots/84_separate_admin_audit_tests.png)

Account-status and role-assignment history records the mapped application actor when available, the Oracle login, affected record, change, and timestamp. The separate Administrator test verified actor **15** and target **16** before the temporary test data was removed. The `database_session_analyst` account is a local database-session identity used to create the saved prediction and alert records. Its password-field marker is not a website login credential. The later website uses the mapped Oracle login for its database session and was tested with a separate Analyst account, as described in Section 20. The schema-owner connection retains its database-owner privileges.

The protected January report tests verified all five peak-hour rows, the fare and distance summary, all ten fare-zone rows, all ten pickup-zone rows, and the seven weekday rows. The access tests checked that inactive accounts and Operators without the Analyst role were denied the protected reports.

![Protected January report value tests](screenshots/87_protected_january_report_values.png)

![Protected Analyst dashboard metric tests](screenshots/89_protected_analyst_metrics_tests.png)

### 16.3 Historical demand prediction comparison

I compared two methods for predicting daily pickups by zone for **25–31 January 2025**. Both used counts from prior matching weekdays within **4–24 January**. For each test day, the previous-week method used the count seven days earlier. The three-week-average method averaged the counts from 7, 14, and 21 days earlier, then rounded to a whole pickup.

The evaluation included all **265 zones** for all seven days, giving **1,855 zone-day observations** per method. There were **231 zone-days with zero actual pickups**. MAE is the average absolute prediction error per zone per day. RMSE gives larger errors more weight. MAPE was left empty for these runs because the evaluation includes zero actual values.

| Method | Zone-days | MAE | RMSE |
|---|---:|---:|---:|
| Previous week | 1,855 | 50.29 | 162.79 |
| Three-week average | 1,855 | 42.05 | 132.96 |

The three-week average had lower MAE and RMSE on this seven-day historical test. Performance in other weeks and months remains to be tested.

![Historical forecast method comparison](screenshots/90_forecast_method_comparison.png)

`PRC_COMPARE_JANUARY_FORECASTS` stored both methods' predictions and scores. Its test verified **1,855 forecasts per run**, the reported scores, examples for JFK Airport and Midtown Center, and denied access for inactive accounts and Operators without the Analyst role.

![Forecast comparison procedure tests](screenshots/91_forecast_comparison_tests.png)

### 16.4 February follow-on forecast

The three-week average was selected for a follow-on forecast of **1–7 February 2025**, using the matching weekdays from **11–31 January**. The end of each date range is exclusive. This is a forecast of the period following the January dataset. February 2025 is a historical period, and this run has not been evaluated against a complete February dataset.

| Forecast day | Zones | Predicted pickups across zones |
|---|---:|---:|
| 1 February 2025 | 265 | 119,216 |
| 2 February 2025 | 265 | 100,978 |
| 3 February 2025 | 265 | 88,920 |
| 4 February 2025 | 265 | 110,150 |
| 5 February 2025 | 265 | 116,299 |
| 6 February 2025 | 265 | 126,372 |
| 7 February 2025 | 265 | 117,396 |

`PRC_FORECAST_FEBRUARY_WEEK` generated **1,855 zone-day forecasts**. In the local database, the previous-week comparison, three-week comparison, and February forecast were saved as run IDs **4, 5, and 6**, respectively. The February run has no MAE, RMSE, MAPE, or prediction bounds because those values have not been calculated for it. `PKG_ANALYST_FORECAST_REPORTS` provides protected access to saved runs, daily totals, and zone forecasts.

![Saved prediction runs and February daily totals](screenshots/93_saved_prediction_runs.png)

![Protected forecast report tests](screenshots/94_protected_forecast_report_tests.png)

### 16.5 Forecast alerts and operational triggers

The saved February forecasts had a 95th-percentile zone-day prediction of **2,847 pickups**. I used a threshold of **at least 2,847 predicted pickups per zone per day** as an illustrative high-demand rule for this dataset. The rule is stored in `ALERT_RULES` and can be applied to a completed forecast run. It is a demonstration threshold derived from the saved forecasts.

`TRG_FORECAST_COMPLETION_ALERTS` applies active daily forecast rules when a prediction run changes to `COMPLETED`. Alerts refer to the underlying forecast and rule, so their source run can be identified. The trigger applies to newly completed comparison runs as well as forecast runs when matching rules are active. Since the February run was completed before the rule was created, `PRC_OPERATOR_REFRESH_FORECAST_ALERTS` applied the rule to that existing run. The independent count and the saved result both returned **93 alerts**, all initially `NEW` with `HIGH` priority. A unique function-based index and repeat checks protect against duplicate rule/forecast alerts.

![Automatic forecast-alert trigger tests](screenshots/95_forecast_alert_trigger_tests.png)

`TRG_ALERT_STATUS_TIMESTAMPS` manages acknowledgment and resolution timestamps during alert-status changes and checks the Operator role. `TRG_AUDIT_ALERT_STATUS` records the actor and old and new statuses. `PKG_OPERATOR_ALERTS` provides protected actions to list a run's alerts and change alert status. Tests checked acknowledgment, resolution, reopening, invalid input, unauthorized and inactive accounts, audit entries, and preservation of the **93** saved alerts.

![Alert-status trigger and history tests](screenshots/98_alert_status_trigger_tests.png)

![Protected Operator alert action tests](screenshots/99_operator_alert_actions_tests.png)

The four operational triggers tested are `TRG_SET_TRIP_DURATION`, `TRG_SET_STAGING_PROCESSED_AT`, `TRG_FORECAST_COMPLETION_ALERTS`, and `TRG_ALERT_STATUS_TIMESTAMPS`. The account-status, role-assignment, and alert-status history triggers are additional.

### 16.6 Scripts and reproducibility

| Work | Main scripts |
|---|---|
| Distance and charge review | [Distance review](sql/57_create_distance_review_rule.sql), [charge review](sql/61_create_charge_review_rule.sql), [payment boundaries](sql/63_test_payment_code_boundaries.sql) |
| Protected reports and metrics | [Analyst reports](sql/95_create_protected_analyst_reports.sql), [report permissions](sql/96_test_analyst_report_permissions.sql), [report values](sql/97_test_protected_january_reports.sql), [Analyst metrics](sql/100_create_protected_analyst_metrics.sql), [metric tests](sql/101_test_protected_analyst_metrics.sql) |
| Prediction | [Method comparison](sql/104_compare_forecast_methods.sql), [prediction sequences](sql/107_create_prediction_sequences.sql), [comparison procedure](sql/108_create_forecast_comparison.sql), [February procedure](sql/110_create_february_forecast.sql), [forecast reports](sql/116_create_analyst_forecast_reports.sql) |
| Alerts | [Alert sequences](sql/120_create_alert_sequences.sql), [automatic alert action](sql/121_create_forecast_alert_action.sql), [trigger test](sql/122_test_forecast_alert_action.sql), [alert configuration](sql/127_configure_forecast_alerts.sql), [status triggers](sql/128_create_alert_status_triggers.sql), [Operator actions](sql/130_create_operator_alerts_package.sql), [action tests](sql/131_test_operator_alerts_package.sql) |

The SQL directory includes one-time setup scripts, rollback tests, scripts that commit demonstration data, and separate-login setup and cleanup scripts. Review a script and its connection requirements before running it. Sequence and index creation scripts can report that an object already exists if rerun. Verification scripts `115`, `117`, `127`, and `131` use the current database's run ID `6` or other local run IDs. Those IDs must be adjusted if the runs are recreated with different IDs. The temporary Oracle login used in scripts `79`–`93` was removed after testing and must be set up again before repeating those separate-login tests.

### 16.7 Progress after this milestone

The Flask website, authentication, protected website pages, trip management, question-based visualizations, and separate-login role tests have since been completed for the local project. The results and their limits are documented in Sections 17–21. The AI question-answering chatbot, final presentation, and submission checks remain to be completed.

## 17. Oracle-Powered Website

The website connects the existing Oracle database and PL/SQL logic to an interface that makes taxi demand, trip records, forecasts, and administration easier to use. Flask handles the web pages and database connection; Plotly displays the database results as interactive charts and a map.

The website is run locally in the development environment. Its reports use the Oracle data, so a change to an accepted trip can be reflected in applicable historical reports when the page is refreshed. Forecasts are saved results from their selected prediction runs; changing a trip does not automatically recalculate a previously saved forecast.

### 17.1 Main website pages

| Page | Purpose | Intended role |
|---|---|---|
| Dashboard | View overall taxi metrics, demand by zone, pickup hours, weekdays, and fare summaries. | Analyst |
| Trends & trip review | Explore daily trends, distance bands, and trips flagged for review. | Analyst |
| Forecasts | View saved prediction runs, comparisons, and zone/day forecasts. | Analyst |
| Questions & findings | Answer the five questions in the project proposal using charts and findings from the database. | Analyst |
| Operations & alerts | View operational information, data quality, and forecast alerts. | Operator |
| Trips & recently deleted | Add, edit, delete, search for, and restore trips within the available restore period. | Operator |
| Administration | Register a mapped application user, manage accounts and roles, and configure forecast rules. | Administrator |

Access depends on the active application roles assigned to the signed-in account. A user can have more than one role. The database performs the role checks for the protected operations; the interface presents the functions available to the user.

### 17.2 Authentication and application accounts

The website signs in using an Oracle login. `TAXI_LOGIN_MAP` connects that database login to an application account, and the PL/SQL security routines check the account and its assigned roles. This lets database audit records identify the application user and the Oracle session.

A database administrator must first create a dedicated Oracle login in the correct pluggable database and grant `CREATE SESSION`. The schema owner then grants the required execution privileges on the website entry points. An application Administrator uses **Register user** to create and link the corresponding application account and assign its role. The website registration form does not itself create the Oracle database login.

The local `TAXI_PROJECT` owner account was used for setup and demonstration. A separate dedicated login was also used to test the restrictions for an Analyst, as described in Section 20. The schema owner has broader database privileges than that separate login.

### 17.3 Running the website locally

The website depends on an existing Oracle database with the project's schema, packages, data, and appropriate login mapping and grants. In a terminal opened inside the `website` folder, install the project's declared requirements and start the application:

```powershell
python -m pip install -r requirements.txt
python run_local.py
```

Open `http://127.0.0.1:5000` in the browser and sign in with a mapped Oracle login. Use the same Python environment for installation and execution. If VS Code is using another interpreter, select the interpreter containing the installed packages or run its full Python path.

The development configuration uses `localhost`, port `1521`, and service `XEPDB1` by default. The database host, port, and service can be configured through `TAXI_DB_HOST`, `TAXI_DB_PORT`, and `TAXI_DB_SERVICE`. `TAXI_SESSION_SECRET` can be configured for the application session. Database credentials and secrets should be supplied securely and should not be committed to the repository.

### 17.4 Taxi-zone map

The map joins taxi-zone boundaries to pickup counts using location IDs. A darker zone represents a higher number of accepted trip pickups in the selected period. Hovering over a zone shows its information and pickup count. The accompanying bar chart makes it easier to compare the busiest zones by name.

The zone boundaries were prepared locally from the taxi-zone shapefile and saved as `website/data/taxi_zones.geojson`. The conversion produced **263 mapped boundaries**; the two lookup entries without a matching boundary remain available in the table. The geographic outlines provide location context, while the pickup counts come from Oracle. The OpenStreetMap background tiles require an internet connection and are attributed on the map.

To regenerate the GeoJSON when the shapefile ZIP is available in `website/data/`, install the conversion packages in the Python environment used for the conversion and run:

```powershell
python -m pip install pyshp pyproj
python prepare_taxi_zones.py
```

The output reports the destination file and the number of boundaries. Regeneration is not needed every time the website starts.

### 17.5 Website connection and access evidence

![Python-to-Oracle connection](screenshots/100_python_oracle_connection.png)

**Python-to-Oracle connection:** The Python application connects to the Oracle database and checks the connection needed for the website.

![Website sign-in](screenshots/101_website_login.png)

**Website sign-in:** Users access the application through the sign-in page using their Oracle login.

![Dashboard overview](screenshots/102_website_dashboard_overview.png)

**Dashboard overview:** The dashboard presents the project’s trip metrics and provides a starting point for exploring Oracle-backed analytics.

![Failed sign-in](screenshots/109_website_failed_login.png)

**Failed sign-in:** The website displays the result of an unsuccessful login attempt. Access to protected pages requires a successful sign-in.


## 18. Questions and Findings

The **Questions & findings** page organizes the visualizations around the five questions in the approved proposal. The selected start and end dates apply to the historical trip reports and include both days. The findings are calculated from the returned database report values for that period. The forecast section uses the period of the selected saved run.

### Question 1: Which locations have the highest taxi passenger demand?

- **Visuals:** Top pickup zones in a horizontal bar chart and an interactive taxi-zone map.
- **Measure:** Number of accepted trip pickups by pickup zone. It is a measure of trip demand and does not count individual passengers.
- **How to read it:** The longest bar shows the zone with the most pickups. Darker map areas show where more pickups occurred. The findings identify leading zones and summarize the share of pickups represented by the busiest zones.

### Question 2: During which hours and days are taxis used most?

- **Visuals:** Five busiest pickup hours and average pickups by weekday.
- **Measures:** Pickup counts by hour and average pickups per observed weekday.
- **How to read it:** The hourly chart identifies busy times. The weekday averages allow days occurring different numbers of times in the chosen period to be compared more fairly. A single selected day cannot establish which weekday is busiest across a full week.

### Question 3: What are the average taxi fares and trip distances?

- **Visuals:** Fare and distance summaries and comparisons across distance bands.
- **Measures:** Average recorded base fare and average trip distance for eligible trips in the selected period.
- **How to read it:** The findings summarize the values returned by Oracle. Some accepted trips contain unusual source values, so averages can be affected by outliers; the review flags identify values for further examination.

### Question 4: Which locations generate the highest recorded fare amounts?

- **Visual:** A comparison of pickup zones by total recorded base fare.
- **Measure:** Sum of `FARE_AMOUNT` for accepted trips grouped by pickup zone, using the selected period.
- **How to read it:** The leading zone has the highest recorded base-fare sum for the period. This measure excludes separately recorded tips and surcharges and is not a calculation of operator profit.

### Question 5: Based on previous trips, where and when is demand likely to be high?

- **Visuals:** Saved daily and zone/day forecast results and their associated findings.
- **Measure:** Predicted trip pickups by zone and day for the selected run.
- **How to read it:** The displayed results indicate the zones and days with the highest predictions in that run. The saved February 2025 forecast is a historical follow-on demonstration; it is not a live forecast of current demand. The two historical methods were compared using MAE and RMSE as described in Section 16.

### Evidence captured for the questions

The following screenshots show the selected period and the charts, map, and findings for each project question.

![January 2025 selected period](screenshots/124a_questions_selected_period_january_2025.png)

**January 2025 selected period:** The historical date filter sets the period used for the project-question reports. The selected forecast run retains its own forecast period.

![Question 1: highest pickup demand](screenshots/125_question1_top_pickup_zones_findings.png)

**Question 1: highest pickup demand:** The bar chart compares accepted pickups by zone. The findings identify leading pickup zones and summarize demand in the selected period.

![Question 1: pickup-demand map](screenshots/125a_question1_pickup_demand_map.png)

**Question 1: pickup-demand map:** The map places taxi zones geographically; darker shading represents more accepted pickups in that zone for the selected period.

![Question 2: busiest pickup hours](screenshots/126_question2_peak_hours_findings.png)

**Question 2: busiest pickup hours:** The hourly chart and findings show which reported pickup hours had the most trips in the chosen period.

![Question 2: weekday demand](screenshots/126a_question2_weekday_demand.png)

**Question 2: weekday demand:** Average pickups per observed day allow the weekdays in the selected period to be compared.

![Question 3: average fares and distances](screenshots/127_question3_fare_distance_findings.png)

**Question 3: average fares and distances:** The visual and findings present the recorded average base fare and trip distance for the chosen historical period.

![Question 4: recorded fares by location](screenshots/128_question4_recorded_fares_findings.png)

**Question 4: recorded fares by location:** The chart compares pickup locations by their sum of recorded base fare. This is not the operator’s profit.

![Question 5: forecast findings](screenshots/129_question5_forecast_findings.png)

**Question 5: forecast findings:** The forecast page summarizes expected pickups from the selected saved prediction run.

![Question 5: zone and day forecasts](screenshots/129a_question5_zone_day_forecasts.png)

**Question 5: zone and day forecasts:** The zone/day forecast view shows where and when the selected saved run predicts demand. The demonstration forecast refers to a historical period.


## 19. Operator Trip Entry, Editing, and Recycle Bin

### 19.1 Adding and validating a trip

An Operator can enter a trip through the website. The submission creates a form-sourced staging record and applies the existing database cleaning rules. Accepted records become taxi trips; rejected records provide the reasons for rejection. The workflow preserves the distinction between form submissions and file-import records.

The cleaning and submission logic was adapted to support the transaction used by the form. The file-import procedures were checked after this change, and the cleaning procedure, trip-entry package, and update-audit trigger compiled successfully. The `147_test_operator_submission.sql` test reported that:

1. A valid form record was accepted.
2. A negative-fare correction was rejected, included its reason, and left the original trip unchanged.
3. A valid correction kept the original trip ID and produced an audit record.
4. The test data was rolled back; sequence values could still advance.

The website initially reported a Python-to-Oracle CLOB binding error during form submission. After the application binding was corrected, the trip was successfully submitted through the website.

### Evidence: trip entry, validation, and recycle-bin setup

![Recycle-bin delete and restore tests](screenshots/110_recycle_bin_delete_restore_tests.png)

**Recycle-bin delete and restore tests:** The database tests exercise the deletion and restoration workflow for taxi trips.

![Recycle-bin cleanup schedule](screenshots/111_recycle_cleanup_job_schedule.png)

**Recycle-bin cleanup schedule:** Oracle shows the configured scheduled cleanup job for expired recycle-bin entries. The schedule is evidence of configuration, not proof that 30 days have elapsed.

![Operator trip list and recycle bin](screenshots/112_operator_trip_and_recycle_list.png)

**Operator trip list and recycle bin:** The Operator page displays active trips and recently deleted records for the trip-management workflow.

![Accepted trip submission](screenshots/113_trip_form_accepted.png)

**Accepted trip submission:** The website shows that a trip submitted through the form was accepted and saved.

![Rejected trip submission](screenshots/114_trip_form_rejection.png)

**Rejected trip submission:** The form displays a rejection when the submitted trip does not satisfy the database cleaning rules.

![Database check of the rejected submission](screenshots/114a_rejected_trip_database_check.png)

**Database check of the rejected submission:** The SQL result provides database evidence for the rejected form submission and its processing outcome.

![Successful trip edit](screenshots/115_trip_edit_success.png)

**Successful trip edit:** The website confirms that the Operator successfully updated a trip.

![Database audit of a trip update](screenshots/115a_trip_update_database_audit.png)

**Database audit of a trip update:** The database check shows the trip-update audit evidence for the correction.


### 19.2 Edit, delete, and restore

An Operator can search for a trip by its ID and edit its values. A successful edit retains the trip ID and records the update in `AUDIT_LOG`; rejected corrections do not change the accepted trip. Deleting a trip moves it to the recently deleted workflow. Eligible deleted trips can be restored within 30 days. The scheduled cleanup is configured to process expired recycle-bin entries; an actual 30-day wait and scheduled execution were not part of the immediate website demonstration.

For the website demonstration, trip **3366002** was entered with a pickup on **15 January 2025 at 18:30** in Midtown Center, a drop-off in Upper East Side South, a distance of 5 miles, and a base fare of $20. SQL Developer showed the trip, its accepted staging status, and `FORM` as its source. I then tested editing, rejection of an invalid correction, deletion, and restoration. The test trip was subsequently removed from active trips; a later database check returned zero active rows for it.

### 19.3 Checking that visualizations reflect trip changes

The following comparison used the same pickup-date filter, **15 January 2025**, before and after the new accepted trip. The counts and fare sum were independently checked in Oracle SQL Developer.

| Measure | Before insertion | After insertion | Change |
|---|---:|---:|---:|
| Trips on the selected day | 118,075 | 118,076 | +1 |
| Midtown Center pickups | 7,410 | 7,411 | +1 |
| Midtown Center recorded base fare | $112,450.84 | $112,470.84 | +$20.00 |
| Pickups during the 18:00 hour | 9,055 | 9,056 | +1 |

The website charts and findings were checked against the database results. The trip's fare was later edited to $25, and the corresponding checks, deletion, and restoration worked correctly in the website test. The $20 fare in the table above is the original inserted value.

### Evidence: trip changes and report comparisons

![Question 1 before the trip test](screenshots/119_questions_before_trip_test.png)

**Question 1 before the trip test:** The selected 15 January 2025 report establishes the pickup-zone results before adding the test trip; Midtown Center has 7,410 pickups.

![Question 2 before the trip test](screenshots/119a_peak_hours_before_trip_test.png)

**Question 2 before the trip test:** The selected-day report establishes the baseline for pickup hours; 18:00 has 9,055 pickups.

![Database baseline before insertion](screenshots/119b_database_baseline_before_trip_test.png)

**Database baseline before insertion:** SQL Developer shows the selected-day trip count, Midtown Center pickups and base fare, and 18:00 pickups before the test trip was added.

![Inserted trip in Oracle](screenshots/120_database_trip_added.png)

**Inserted trip in Oracle:** The database query identifies the new trip, its pickup and drop-off zones, recorded distance and fare, accepted status, and form source.

![Database totals after insertion](screenshots/120a_database_counts_after_trip_added.png)

**Database totals after insertion:** The same comparison query shows one more trip and pickup, one more pickup at 18:00, and a $20 increase in Midtown Center base fare.

![Question 2 after insertion](screenshots/120c_question2_after_trip_added.png)

**Question 2 after insertion:** The website’s time-based question is checked again after the test trip is added to the selected period.

![Trip moved to recently deleted](screenshots/121_trip_recently_deleted.png)

**Trip moved to recently deleted:** After deletion through the website, the test trip appears in the recently deleted workflow.

![Database check after trip deletion](screenshots/122_database_after_trip_delete.png)

**Database check after trip deletion:** The SQL check verifies the database state after the test trip is removed from active trips.

![Trip restored through the website](screenshots/123_trip_restored.png)

**Trip restored through the website:** The restore action returns the eligible test trip from recently deleted to active trips.

![Database check after restoration](screenshots/123a_database_trip_restored.png)

**Database check after restoration:** The database query confirms the trip state after the restore action.

![Test trip removed after demonstration](screenshots/124_test_trip_removed_from_active_records.png)

**Test trip removed after demonstration:** The final cleanup check shows that the demonstration trip was removed from active records.


### 19.4 Main scripts for the website trip workflow

| Script | Purpose |
|---|---|
| `sql/132_create_website_support.sql` | Database entry points for website support. |
| `sql/135_create_trip_recycle_package.sql` – `sql/140_create_operator_trip_list.sql` | Trip recycle, restore, cleanup, scheduling, and Operator trip-list support. |
| `sql/141_add_form_source.sql` | Distinguish form-sourced records from file imports. |
| `sql/142_create_transactional_cleaner.sql` | Adapt cleaning for the form submission transaction. |
| `sql/143_update_file_importer.sql` and `sql/144_update_file_controller.sql` | Keep the file-import workflow compatible with the source-kind changes. |
| `sql/145_create_trip_update_audit.sql` | Audit trip updates. |
| `sql/146_create_operator_submission.sql` and `sql/147_test_operator_submission.sql` | Submit trips and test acceptance, rejection, updates, and rollback. |
| `sql/148_create_analyst_insights.sql` and `sql/149_test_analyst_insights.sql` | Provide and test trend and distance-band insights. |
| `sql/150_create_admin_registration.sql` | Register and link an application account to an existing Oracle login. |
| `sql/151_grant_application_login_template.sql` | Template for granting website entry-point privileges to a dedicated login. |

Review script prerequisites and connection requirements before executing setup scripts. Substitute the actual existing Oracle username in the grant template; its example name is a placeholder.

## 20. Administrator and Role-Access Testing

### 20.1 Registering a dedicated test user

A separate Oracle login was created in `XEPDB1`, granted `CREATE SESSION`, and given the required `EXECUTE` privileges on the website entry points by the schema owner. The website Administrator registered and linked it to an active application account with the **Analyst** role. The Administration page displayed the registered account and its role.

The `EXECUTE` grants allow the login to reach protected entry points; the PL/SQL role checks determine whether a particular action is allowed. The separate login does not need direct access to the underlying trip table for protected reports.

### 20.2 Separate-login access checks

The website and database tests for the dedicated Analyst account produced the following results:

| Test | Result |
|---|---|
| Analyst report | Allowed |
| Operator trip list without the Operator role | Denied |
| Administrator user list without the Administrator role | Denied |
| Direct access to `TAXI_TRIPS` | Denied |

The Administrator subsequently assigned the Operator role to the test account, and confirmed that the Operator page became accessible. This demonstrates the change in access after assigning a role. The test account retained its Operator role after this assignment test.

Earlier database tests also covered account-status and role-assignment auditing, including unauthorized cases, as documented in Sections 13, 14, and 16. The later website test provides a separate end-to-end example using a dedicated login.

### 20.3 Administrator and access-test evidence

The following screenshots document registration, separate-user permissions, role assignment, and the inactive-account test. They describe the test outcomes at the time they were captured; an account’s current status and roles should be checked in the database.

![Administrator registers a test Analyst](screenshots/130_admin_register_test_analyst.png)

**Administrator registers a test Analyst:** The Administration page confirms the application account was created and linked, with the Analyst role shown.

![Database verification of registration](screenshots/130a_admin_registration_database_check.png)

**Database verification of registration:** The database check supports the application account and Oracle-login mapping used in the registration test.

![Analyst access allowed](screenshots/131_test_analyst_allowed_page.png)

**Analyst access allowed:** The separate Analyst account is able to open an Analyst page.

![Operator access denied to Analyst](screenshots/132_analyst_operator_access_denied.png)

**Operator access denied to Analyst:** The test shows the Analyst-only account is denied access to an Operator function before that role is assigned.

![Administrator access denied to Analyst](screenshots/133_analyst_admin_access_denied.png)

**Administrator access denied to Analyst:** The Analyst-only account is denied access to an Administrator function.

![Database role-access checks](screenshots/134_database_analyst_access_checks.png)

**Database role-access checks:** The database test reports the Analyst report allowed and the Operator trip list, Administrator user list, and direct trip-table access denied.

![Administrator assigns Operator role](screenshots/135_admin_assign_operator_role.png)

**Administrator assigns Operator role:** The Administrator assigns the Operator role to the dedicated test account.

![Database roles after assignment](screenshots/135a_database_roles_after_assignment.png)

**Database roles after assignment:** The database result verifies the test account’s roles following the assignment.

![Operator access after role assignment](screenshots/135b_test_user_operator_access_allowed.png)

**Operator access after role assignment:** The test user can access the Operator page after the Operator role is assigned.

![Test account deactivation](screenshots/136_admin_deactivate_test_account.png)

**Test account deactivation:** The Administrator changes the test application account’s status as part of the account-status test.

![Inactive user sign-in denied](screenshots/136a_inactive_test_user_signin_denied.png)

**Inactive user sign-in denied:** The sign-in test demonstrates that an inactive application account cannot use the website.


## 21. Verification Summary and Important Limits

| Area | Evidence or result |
|---|---|
| Dataset preparation | Python checks confirmed 3,475,226 source rows and 20 columns; location identifiers were compared with the lookup. |
| Full source import | The original import verification reported 3,475,226 staged, 3,253,310 accepted, 221,916 rejected, and zero pending across 37 completed batches. These are the original import snapshot, not a live count after subsequent form tests. |
| January reports | The original January pickup-date snapshot contained 3,253,288 accepted trips. Reports can change when active trip records are added, corrected, deleted, or restored. |
| Analyst insights | The read-only test reported 31 daily trend rows totaling 3,253,288 trips, and distance bands covering all 3,253,288 eligible trips. |
| Trip submission | The rollback test passed valid insertion, rejected correction, accepted correction, audit, and cleanup checks. |
| Website trip workflow | Tested insertion, database verification, update, rejection, delete, restore, and corresponding changes to the historical reports. |
| Access control | A dedicated Analyst login was allowed a protected Analyst report and denied Operator, Administrator, and direct-table operations until its assigned roles changed. |
| Forecasts and alerts | Saved historical comparisons, February forecasts, and forecast alerts were produced and tested. These forecasts are not automatically refreshed when a trip changes. |
| Review flags | Long distances and unusual charges are flagged for review; they are not automatically removed from accepted reports. |

Initial import totals, saved forecasts, and historical screenshot values are snapshots from particular tests. Live totals and generated IDs can differ as records and runs change. Date filters and each report's definition should be checked before comparing a website value with a SQL query.

### 21.1 Data-quality, forecast, and alert evidence

![Operator data-quality information](screenshots/138_operator_data_quality.png)

**Operator data-quality information:** The Operator page presents data-quality information from the database.

![Database data-quality check](screenshots/138a_database_data_quality_check.png)

**Database data-quality check:** The SQL Developer result provides database evidence for the data-quality information.

![Forecast runs and accuracy](screenshots/139_forecast_runs_and_accuracy.png)

**Forecast runs and accuracy:** The website presents saved prediction runs and their available comparison or accuracy information.

![Database verification of forecast runs](screenshots/139a_database_forecast_runs_check.png)

**Database verification of forecast runs:** The SQL result checks the saved forecast-run information displayed by the website.

![Operator forecast alerts](screenshots/140_operator_forecast_alerts.png)

**Operator forecast alerts:** The Operator page displays alerts generated from the saved forecasts.

![Database check of forecast alerts](screenshots/140a_database_forecast_alerts.png)

**Database check of forecast alerts:** The SQL result provides database evidence for the forecast-alert information.


## 22. Tools and Repository Organization

I am using the following tools to develop and manage the project:

- **Oracle Database 21c XE** – Database storage and management.
- **Oracle SQL Developer** – Writing and executing SQL and PL/SQL scripts.
- **Oracle SQL Developer Data Modeler** – Designing and documenting database relationships.
- **Python and Jupyter Notebook** – Dataset exploration, preparation, and conversion.
- **VS Code** – Managing project files and source code.
- **Git and GitHub** – To push and submit my work.
- **Flask + Plotly** – Local website backend and interactive charts, connected to Oracle PL/SQL operations.
- **python-oracledb** – Connects the Python website to Oracle Database.

The project is organized as follows:

- `sql/` – Oracle SQL and PL/SQL scripts for database creation, data import, cleaning, security, procedures, triggers, and reports.
- `notebooks/` – Python data preparation notebook.
- `docs/` – Editable Data Modeler design, supporting files, and exported ER diagram.
- `screenshots/` – Evidence of completed implementation, execution results, and verification activities.
- `reports/` – Final project report and related outputs when completed.
- `data/` – Data-related project documentation; large raw dataset files remain stored locally.
- `website/` – Flask application, database connection, page modules, templates, static assets, and local taxi-zone boundary data.

The sections above document the website integration and tests. The AI chatbot will be documented after it has been implemented and tested.

## 23. Remaining Work

- Design, implement, and test the **read-only AI chatbot** using the project's data and authorized database views or procedures. It has not yet been implemented.
- Complete the final project report, presentation, and final submission checks.
