# Taxi Fare and Passenger Demand Management System

**Course:** INSY 8311 - Database Development with PL/SQL  
**Student:** Cedrick Rukundo  
**Student ID:** 27946  
**Project branch:** `27946_cedrick_rukundo_project`  
**Status:** In development (1 December 2026)

## 1. Project Overview

I am developing a Taxi Fare and Passenger Demand Management System using Oracle Database and PL/SQL. The system is designed to organize New York City taxi trip records and help users understand passenger demand, busy pickup locations and periods, fare patterns, and trip distances.

The finished system will include data cleaning, business rules, role-based access control, audit history, reports, demand forecasting, and a read-only AI question-answering feature. These features are planned and will be implemented and tested in later stages.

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

**Outcome:** The original trip data and taxi zone information were explored and prepared for Oracle. The main record-cleaning and rejection-handling process will be implemented using PL/SQL, as required by the project.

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

**Current limitation:** At this stage, `TAXI_TRIPS_EXT` can read the CSV, but the taxi trip records have **not yet been loaded into `STG_TAXI_TRIPS` or processed into `TAXI_TRIPS`**.

## 7. Preparing Import Batch and Staging Identifiers

I created two Oracle sequences to generate unique identifiers during future data imports:

| Sequence | Purpose | Setting |
|---|---|---|
| `SEQ_IMPORT_BATCHES` | Generate IDs for records in `IMPORT_BATCHES` | `START WITH 1`, `INCREMENT BY 1`, `NOCACHE` |
| `SEQ_STG_TAXI_TRIPS` | Generate IDs for individual staging records | `START WITH 1`, `INCREMENT BY 1`, `CACHE 1000` |

![Verifying the import batch sequence](screenshots/29_import_batch_sequence.png)

**Figure 25: Verifying the sequence for import batch identifiers.** Oracle confirmed that `SEQ_IMPORT_BATCHES` exists.

![Verifying the staging record sequence](screenshots/30_staging_sequence_verification.png)

**Figure 26: Verifying the staging sequence.** Oracle confirmed that `SEQ_STG_TAXI_TRIPS` exists with a cache size of 1,000.

**SQL script:** [`sql/07_sequences_and_triggers.sql`](sql/07_sequences_and_triggers.sql) (currently contains the two completed sequence definitions; triggers will be implemented later).

No import batch has been registered yet. The next step is to create a test import batch, load an initial sample of 1,000 raw taxi records into staging, and develop the PL/SQL processing and rejection report.

## 8. Initial Taxi Data Import and Quality Assessment

After configuring the Oracle external table and creating the import batch, I successfully loaded the first **1,000 taxi trip records** from `TAXI_TRIPS_EXT` into `STG_TAXI_TRIPS`.

The records were imported in batches of 250 using PL/SQL `BULK COLLECT` and `FORALL`. Each record received a unique staging identifier and was associated with Import Batch 1.

### 8.1 Staging Import Verification

![Successful staging import](screenshots/35_staging_import_1000_records.png)

**Figure 27: Successful import of 1,000 raw taxi records into the staging table.**

![Staging record verification](screenshots/36_staging_import_verification.png)

**Figure 28: Verification of the imported staging records.** Oracle confirmed 1,000 records, 1,000 unique source row numbers, and source row numbers ranging from 1 to 1,000.

### 8.2 Import Batch Tracking

I updated the `IMPORT_BATCHES` table to record the first import operation. The batch currently contains 1,000 total records, while processing, accepted, and rejected counts remain zero because data validation has not yet been performed.

![Import batch statistics](screenshots/37_import_batch_statistics.png)

**Figure 29: Import batch statistics after the initial staging import.** The batch remains in RUNNING status while the data-cleaning process is being developed.

### 8.3 Initial Data Quality Assessment

I used SQL queries to examine the first 1,000 staged records before implementing the PL/SQL cleaning rules.

![Staging data quality profile](screenshots/38_staging_data_quality_profile.png)

**Figure 30: Initial data-quality profile of the 1,000 staged records.** The investigation identified 13 records with negative fare amounts and 6 records with zero or negative trip distances. The checked date and location fields had no missing or invalid values in this sample.

![Detailed data quality investigation](screenshots/39_data_quality_issue_details.png)

**Figure 31: Detailed inspection of records with negative fares and zero or negative distances.** The query returned 19 records requiring further investigation.

These findings will guide the implementation of the PL/SQL validation rules. The identified records have not yet been rejected or deleted. The next stage will implement validation, record rejection reasons in `DATA_REJECTION_LOG`, and transfer accepted records into `TAXI_TRIPS`.

**SQL scripts:**
- [`sql/02_import_staging_tables.sql`](sql/02_import_staging_tables.sql)
- [`sql/11_load_staging_data.sql`](sql/11_load_staging_data.sql)
- [`sql/12_update_import_batch.sql`](sql/12_update_import_batch.sql)
- [`sql/13_profile_staging_data_quality.sql`](sql/13_profile_staging_data_quality.sql)


## 9. Current Progress and Remaining Work

| Completed and verified | Remaining implementation |
| :--- | :--- |
| Approved project topic and public dataset selection | Complete the full dataset import and batch-processing workflow |
| Python data exploration, zone mapping, CSV conversion, and record-count verification | Complete PL/SQL data cleaning and validation |
| Creation of 16 related database tables and ER diagram | Implement at least six business rules with clear rejection reasons |
| Verification of 16 primary keys, 20 foreign keys, 120 CHECK/NOT NULL constraints, and 7 unique constraints | Transfer accepted records into TAXI_TRIPS and retain rejected records in DATA_REJECTION_LOG |
| Population of 283 reference records | Enforce at least three user roles using PL/SQL |
| External table successfully reading all 3,475,226 taxi trip records | Implement four trigger-driven actions and audit history |
| Creation and verification of two import/staging ID sequences | Produce analytics, reports, charts, three findings, and demand predictions |
| Registration of the first import batch and loading of 1,000 raw records into staging using BULK COLLECT and FORALL | Build read-only AI question answering and a usable interface |
| Verification of 1,000 unique staged records and their source row numbers | Complete full testing, reporting, demonstration, and GitHub documentation |
| Initial data-quality assessment identifying 13 negative fares and 6 zero or negative distances | Complete validation, rejection analysis, and import statistics for the full dataset |

The project is **still under development**. The database structure, reference data, external table access, initial staging import, and preliminary data-quality investigation have been completed and verified. The main PL/SQL cleaning procedures, security implementation, analytics, prediction features, and AI functionality remain to be developed and tested.



## 10. Tools and Repository Organization

I am using the following tools to develop and manage the project:

- **Oracle Database 21c XE** – Database storage and management.
- **Oracle SQL Developer** – Writing and executing SQL and PL/SQL scripts.
- **Oracle SQL Developer Data Modeler** – Designing and documenting database relationships.
- **Python and Jupyter Notebook** – Dataset exploration, preparation, and conversion.
- **VS Code** – Managing project files and source code.
- **Git and GitHub** – To push and submit my work.

The project is organized as follows:

- `sql/` – Oracle SQL and PL/SQL scripts for database creation, data import, cleaning, security, procedures, triggers, and reports.
- `notebooks/` – Python data preparation notebook.
- `docs/` – Editable Data Modeler design, supporting files, and exported ER diagram.
- `screenshots/` – Evidence of completed implementation, execution results, and verification activities.
- `reports/` – Final project report and related outputs when completed.
- `data/` – Data-related project documentation; large raw dataset files remain stored locally.

I will continue implementing the remaining system features, documenting completed activities, testing the results, and pushing verified changes to my personal project branch on GitHub.
