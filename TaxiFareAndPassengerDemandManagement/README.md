# Taxi Fare and Passenger Demand Management System

**Course:** INSY 8311 - Database Development with PL/SQL  
**Student:** Cedrick Rukundo  
**Student ID:** 27946  
**Project branch:** `27946_cedrick_rukundo_project`  
**Status:** In development (5 December 2026)

## 1. Project Overview

I am developing a Taxi Fare and Passenger Demand Management System using Oracle Database and PL/SQL. The system is designed to organize New York City taxi trip records and help users understand passenger demand, busy pickup locations and periods, fare patterns, and trip distances.

The database structure, two staging imports, and PL/SQL data-cleaning workflow are implemented and tested on 10,000 source records. The wider system will also include role-based access control, audit history, reports, demand forecasting, and a read-only AI question-answering feature. I have selected a website as the user interface; its implementation and the other remaining features are planned for later development and testing.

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

**Outcome:** The original trip data and taxi zone information were explored and prepared for Oracle. The PL/SQL cleaning and rejection-handling process was implemented and tested across two import batches containing 10,000 source records.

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

**Figure 11: Prediction, alert, and user-related relationships.** `DEMAND_FORECASTS` references `PREDICTION_RUNS` and `TAXI_ZONES`; `ALERTS` can reference a rule, location, forecast, and acknowledging user. `PREDICTION_RUNS` also identifies the user who created a prediction run. These relationships support features that will be implemented later.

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

An **external table** allows Oracle to query records stored in the CSV without first copying all of them into a regular Oracle table. This is the starting point for our planned staging and PL/SQL cleaning process.

![Reading trip details from the external table](screenshots/26_external_table_trip_details.png)

**Figure 22: Reading sample trip details from the CSV through Oracle.** I retrieved taxi vendor IDs, pickup times, pickup location IDs, and fares from `TAXI_TRIPS_EXT`.

![Reading pickup locations and fares](screenshots/27_external_table_location_fares.png)

**Figure 23: Inspecting sample pickup-location IDs and fares** in the external table.

![Counting all records in the external table](screenshots/28_external_table_record_count.png)

**Figure 24: Confirming the main dataset record count.** Running `SELECT COUNT(*) FROM TAXI_TRIPS_EXT` returned **3,475,226**, matching the Python verification.

**SQL script:** [`sql/03_create_external_table.sql`](sql/03_create_external_table.sql)

**Current implementation:** `TAXI_TRIPS_EXT` can read all 3,475,226 CSV records. The first 10,000 source records have been imported into `STG_TAXI_TRIPS` across two batches and processed through the PL/SQL cleaning procedure. The remaining source records have not yet been staged.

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

**SQL script:** [`sql/07_sequences_and_triggers.sql`](sql/07_sequences_and_triggers.sql). The identifier sequences are implemented; trigger logic remains for a later stage.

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

The project will use all programming features specified for the course. The current implementation status is recorded below so that each requirement can be completed and tested explicitly.

| Required feature | Planned use in this project | Current status |
|---|---|---|
| Procedures | Import and clean taxi batches, manage processing, and support reports | `PRC_CLEAN_TAXI_BATCH` implemented and tested |
| Functions | Reusable calculations and validation operations | Three functions implemented and tested in `PKG_TAXI_PROCESSING`; further analytical functions remain planned |
| Cursors | Read staged records for controlled processing | Explicit cursor implemented in import and cleaning workflows |
| Packages | Organize related data-processing, security, and reporting procedures and functions | `PKG_TAXI_PROCESSING` specification and body compiled and verified as `VALID`; additional packages remain planned |
| Triggers | Perform automatic database actions and support audit history | To implement and test |
| Custom exceptions | Raise clear application-specific errors when business rules or operations fail | Two package exceptions declared; invalid-trip-time exception tested successfully; further exception tests remain |
| `BULK COLLECT` and `FORALL` | Fetch and insert staging records in groups to reduce row-by-row processing | Implemented in staging import scripts |

### Website Interface (Selected Option A)

I have selected a **website** as the project's user interface. The website will provide access to the system's main features, including user login, dashboards, trip and data-quality summaries, reports, forecasts, and alerts. It will communicate with the Oracle database through the application backend and the project's PL/SQL operations. The specific web technology stack and implementation will be documented when that development phase begins.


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

The package procedure compiled as part of the package body. Its runtime behavior will be included in the subsequent package integration tests.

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

The procedure validates its requested result limit and
raises a meaningful application error for invalid values.

### Analytics Test Results

The package was tested against the 9,651 accepted taxi trips.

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

The security package provides the database foundation
for the planned website.

The website will require backend authentication,
secure password hashing, authenticated sessions,
and permission enforcement before accessing
protected PL/SQL operations.

The current tests verify the database package's
authorization logic. Full end-to-end website
authentication and access control remain to be implemented.

### SQL Scripts

- `sql/20_setup_security_roles.sql`
- `sql/21_create_user_security_package.sql`
- `sql/22_test_user_security_package.sql`



## 14. Database Triggers and Audit History

Four database triggers were implemented and tested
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

All four triggers compiled successfully and were
verified as ENABLED.

The tests confirmed that the automatic actions
worked correctly without leaving temporary test data.

After testing, the database still contained:

- 10,000 processed staging records.
- 9,651 accepted staging records.
- 349 rejected staging records.
- 9,651 accepted records in `TAXI_TRIPS`.

### 14.6 Audit History Implementation

The `AUDIT_LOG` table records account-status changes
and role-assignment activities automatically.

The `SEQ_AUDIT_LOG` sequence generates unique audit IDs.

Audit records include the affected record, action
type, database username, previous value, new value,
and timestamp.

The current implementation identifies the database
connection responsible for each change.

Authenticated application-user attribution and
end-to-end audit testing remain part of the
planned website security integration.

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


## 15. Current Progress and Remaining Work

| Completed and verified | Remaining implementation |
| :--- | :--- |
| Approved project topic and selected the January 2025 NYC TLC public dataset | Stage and clean additional records if required for the lecturer's final dataset-size expectation |
| Completed Python exploration, taxi location mapping, Parquet-to-CSV conversion, and record-count verification | Perform additional performance and data-quality testing on larger datasets |
| Created 16 related database tables and a relational ER diagram | Review and finalize database integration with the website |
| Verified 16 primary keys, 20 foreign keys, 120 CHECK/NOT NULL constraints, and 7 unique constraints | Complete additional database integration and reliability testing |
| Populated 283 reference records for taxi zones, vendors, rate codes, and payment types | Extend analytical reporting and comparisons |
| Configured external table access to all 3,475,226 source taxi trip records | Produce comprehensive reports, interactive visualizations, and at least three analytical findings |
| Created six sequences for import batches, staging records, rejection logs, taxi trips, application users, and audit records | Create additional supporting database objects where required |
| Imported and processed 10,000 source records across two batches using `BULK COLLECT` and `FORALL` | Expand the dataset if additional valid records are required |
| Implemented and tested PL/SQL data validation, cleaning, and multi-reason rejection logging | Complete additional data-processing integration and exception testing |
| Verified Batch 1 and Batch 2: 10,000 processed records, 9,651 accepted, 349 rejected, 364 rejection reasons, zero pending; both batches `COMPLETED` | Continue performance testing and validate reporting accuracy |
| Verified that repeated batch processing does not duplicate accepted trips or rejection logs | Complete further integration and reliability testing |
| Created and tested `PKG_TAXI_PROCESSING` with three functions and a batch-processing procedure; both package components are `VALID`, and eight tests passed | Perform additional package integration and custom-exception tests |
| Created and tested `PKG_TAXI_ANALYTICS` with four analytical functions and a procedure for retrieving the busiest pickup locations | Expand analytics to include peak hours, daily demand trends, fare comparisons, revenue analysis, and location-based summaries |
| Verified analytics results for 9,651 accepted trips: total recorded revenue of 257,551.79, average fare of 18.09, and average trip distance of 2.98 miles | Develop SQL views and interactive visualizations for the website dashboard |
| Retrieved the ten busiest pickup locations, with East Village ranked first at 533 trips, and verified the invalid result-limit exception | Integrate analytical results with the website dashboard and reporting interface |
| Created and verified three application roles: `ADMINISTRATOR`, `OPERATOR`, and `ANALYST` | Integrate these roles with authenticated website sessions and protected operations |
| Verified the structures and constraints of `USER_ACCOUNTS`, `ROLES`, `USER_ROLE_ASSIGNMENTS`, and `AUDIT_LOG` | Complete integration of application-user identity with audit records |
| Created `SEQ_USER_ACCOUNTS` to generate unique application-user identifiers | Implement secure password hashing, authentication, and session management through the website backend |
| Implemented and successfully compiled `PKG_USER_SECURITY` for account creation, activation/deactivation, role assignment, role revocation, and permission checking | Integrate role-based security checks into protected business operations and website endpoints |
| Implemented two security functions, `IS_USER_ACTIVE` and `HAS_ACTIVE_ROLE`, for user and role validation | Perform end-to-end security testing with authenticated users and different role permissions |
| Verified inactive-user restrictions, unauthorized-role denial, role revocation, and account deactivation through nine successful security tests | Complete additional authorization and security integration testing |
| Verified that both the `PKG_USER_SECURITY` specification and package body are `VALID`, with no compilation errors | Implement and verify secure backend access to Oracle |
| Created `SEQ_AUDIT_LOG` to automatically generate unique audit record identifiers | Extend auditing where necessary for additional important business activities |
| Implemented `TRG_AUDIT_ACCOUNT_STATUS` to record user account activation and deactivation automatically | Integrate authenticated application-user attribution into audit history |
| Verified the account status audit trigger with five successful tests, including two audit records and prevention of unnecessary duplicate entries | Test committed audit records through the completed application |
| Implemented `TRG_AUDIT_ROLE_ASSIGNMENT` to record role assignment, revocation, and reactivation | Complete end-to-end auditing of application permission changes |
| Verified the role assignment audit trigger with six successful tests and three correctly generated audit records | Integrate role-change auditing with the website user-management interface |
| Implemented `TRG_SET_TRIP_DURATION` to automatically calculate taxi trip duration and reject invalid pickup/drop-off time ranges | Verify integration with future taxi data imports and reporting operations |
| Verified the trip duration trigger with eight successful tests, including automatic calculations, invalid-time rejection, and restoration of the original trip | Extend trip-duration analysis in reports and dashboard visualizations |
| Implemented `TRG_SET_STAGING_PROCESSED_AT` to automatically maintain staging processing timestamps according to record status | Test the timestamp trigger during additional real import and cleaning operations |
| Verified the staging timestamp trigger with seven successful tests, including status transitions, timestamp preservation, and temporary record cleanup | Complete additional staging and batch-processing integration testing |
| Successfully compiled and enabled all four database triggers, with no compilation errors and 26 successful tests | Continue auditing, integration, and performance testing as the application expands |
| Implemented automatic audit history for account-status and role-assignment changes using the existing `AUDIT_LOG` table | Complete application-level actor identification and audit-reporting functionality |
| Confirmed that trigger tests did not leave permanent temporary records or alter the existing dataset totals | Validate database consistency during future system operations |
| Implemented and tested nine reusable functions across three PL/SQL packages | Develop additional functions for forecasting, reporting, and advanced analytics |
| Completed the initial database foundation for the planned website and interactive dashboard | Build the website, dashboard charts, demand visualizations, reports, and user-management pages |
| Completed and documented verified development milestones with SQL scripts and screenshots | Implement and compare two demand-prediction methods, add read-only AI question answering, and complete final documentation |
| Regularly committed and pushed completed project milestones to the personal GitHub branch | Continue GitHub commits, complete full-system testing, prepare the final report, and demonstrate the completed application |

The project is **still under development**, but several important database implementation milestones have been successfully completed. Dataset preparation, database design, reference data population, external table configuration, data import, cleaning, validation, security management, and the required database triggers have been implemented and tested.

A total of **10,000 taxi records** have been processed across two import batches, resulting in **9,651 accepted trips**, **349 rejected records**, and **364 recorded rejection reasons**. All processed staging records have a final status, and both import batches are marked `COMPLETED`. The accepted records are available for analytical processing.

### PL/SQL Packages

Three PL/SQL packages have been implemented and successfully tested:

- `PKG_TAXI_PROCESSING` provides reusable validation functions, trip-duration calculations, and batch-processing operations.
- `PKG_TAXI_ANALYTICS` provides calculations for total trips, recorded revenue, average fare, average trip distance, and busiest pickup locations.
- `PKG_USER_SECURITY` provides account-management procedures, role assignment and revocation, account-status validation, and permission checking.

Across these packages, **nine reusable functions** have been implemented. All three package specifications and bodies have compiled successfully. The processing package passed eight function and exception tests, the analytics package produced verified results, and the security package passed nine authorization tests.

### User Security and Role-Based Access Control

The system now has three application roles: **Administrator, Operator, and Analyst**.

The security tests confirmed that inactive users are denied access, unauthorized roles are rejected, active role assignments are recognized, and revoked permissions are no longer active.

The current PL/SQL package provides the foundation for application security. However, secure website authentication, session management, and enforcement of these permissions across protected business operations still need to be implemented.

### Database Triggers and Audit History

Four database triggers have been implemented and verified:

1. **`TRG_AUDIT_ACCOUNT_STATUS`** automatically records account activation and deactivation in the audit log.
2. **`TRG_AUDIT_ROLE_ASSIGNMENT`** records user role assignments, revocations, and reactivations.
3. **`TRG_SET_TRIP_DURATION`** automatically calculates taxi trip duration from pickup and drop-off timestamps and rejects invalid time ranges.
4. **`TRG_SET_STAGING_PROCESSED_AT`** automatically maintains processing timestamps when staging records change status.

All four triggers compiled successfully and are **ENABLED and VALID**. A total of **26 trigger tests passed**, covering automatic calculations, audit-record creation, status changes, exception handling, and data restoration.

The `SEQ_AUDIT_LOG` sequence was created to generate unique audit identifiers. The two audit triggers successfully demonstrated automatic recording of security-related changes. Their tests used temporary records that were rolled back after verification.

The auditing implementation currently records the database username and affected records. Linking audit activity to authenticated website users, and testing persistent audit history through the finished application, remain part of the integration work.

After all trigger tests, the database still contained **9,651 accepted taxi trips**, with **9,651 accepted and 349 rejected staging records**. No permanent testing records were left behind.

### Remaining Development Work

The remaining work focuses on expanding the analytical capabilities and integrating the completed database functionality into a working application.

The next development stage will include **peak-hour analysis, daily demand trends, location-based demand comparisons, fare and revenue reports, and additional SQL analytical views**.

The project will then continue with **two demand-prediction methods and their comparison, interactive charts and dashboards, secure website authentication, a read-only AI question-answering feature, comprehensive system testing, and final project documentation**.

### Next Development Milestone

The next milestone is **Advanced Taxi Analytics and Reporting**.

This stage will extend `PKG_TAXI_ANALYTICS` with time-based and location-based analytical operations. The results will later support the interactive dashboard, reporting interface, and demand-prediction features of the selected website.



## 16. Tools and Repository Organization

I am using the following tools to develop and manage the project:

- **Oracle Database 21c XE** – Database storage and management.
- **Oracle SQL Developer** – Writing and executing SQL and PL/SQL scripts.
- **Oracle SQL Developer Data Modeler** – Designing and documenting database relationships.
- **Python and Jupyter Notebook** – Dataset exploration, preparation, and conversion.
- **VS Code** – Managing project files and source code.
- **Git and GitHub** – To push and submit my work.
- **Website interface (planned)** – The selected user interface will be a website connected to the Oracle database through the application's backend and PL/SQL operations.

The project is organized as follows:

- `sql/` – Oracle SQL and PL/SQL scripts for database creation, data import, cleaning, security, procedures, triggers, and reports.
- `notebooks/` – Python data preparation notebook.
- `docs/` – Editable Data Modeler design, supporting files, and exported ER diagram.
- `screenshots/` – Evidence of completed implementation, execution results, and verification activities.
- `reports/` – Final project report and related outputs when completed.
- `data/` – Data-related project documentation; large raw dataset files remain stored locally.

I will continue expanding and testing the dataset, implementing the remaining system features, documenting verified results, and pushing tested milestones to my personal project branch on GitHub.
