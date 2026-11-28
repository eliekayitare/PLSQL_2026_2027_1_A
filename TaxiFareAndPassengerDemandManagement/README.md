# Taxi Fare and Passenger Demand Management System

**INSY 8311 — Database Development with PL/SQL** 

**Name:** `Cedrick Rukundo`

**ID:** `27946` 

**Project branch:** `27946_cedrick_rukundo_project`

## 1. Project Overview

I am developing an Oracle Database and PL/SQL system to organize and analyze New York City taxi trip records. My goal is to identify busy pickup locations and periods, analyze fares and trip distances, generate reports, and later predict passenger demand. I will also implement data cleaning, business rules, user access control, and a read-only AI question-answering feature.

## 2. Dataset Preparation

I downloaded the **NYC TLC Yellow Taxi Trip Data for January 2025**. The original Parquet dataset contains **3,475,226 records and 20 columns**. Using Jupyter Notebook, I examined its structure, converted it to CSV, and confirmed that the CSV had the same record and column counts.

I also prepared the **Taxi Zone Lookup CSV**, which contains **265 locations** and four columns: `LocationID`, `Borough`, `Zone`, and `service_zone`.

**Data source:** [NYC Taxi and Limousine Commission](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page)  
**Notebook:** [`notebooks/TaxiProject.ipynb`](notebooks/TaxiProject.ipynb)

The large raw datasets are kept locally rather than uploaded to GitHub.

## 3. Database Creation

I configured Oracle Database 21c XE and created my project schema, `TAXI_PROJECT`. I then used Oracle SQL Developer to create **16 related tables** with primary keys, foreign keys, and validation constraints.

| Area | Tables |
|---|---|
| Taxi information | `TAXI_ZONES`, `TAXI_TRIPS`, `VENDORS`, `RATE_CODES`, `PAYMENT_TYPES` |
| Import and cleaning | `IMPORT_BATCHES`, `STG_TAXI_TRIPS`, `DATA_REJECTION_LOG` |
| Users and security | `USER_ACCOUNTS`, `ROLES`, `USER_ROLE_ASSIGNMENTS`, `AUDIT_LOG` |
| Alerts and prediction | `ALERT_RULES`, `ALERTS`, `PREDICTION_RUNS`, `DEMAND_FORECASTS` |

![Creating TAXI_ZONES](screenshots/01_create_taxi_zones.png)

**Figure 1: Creating the TAXI_ZONES table.** I executed the table definition successfully in Oracle SQL Developer.

![All database tables](screenshots/16_all_database_tables.png)

**Figure 2: Verifying the 16 database tables.** I queried Oracle to confirm that the tables exist in my project schema.

**SQL script:** [`sql/01_create_tables.sql`](sql/01_create_tables.sql)

## 4. Populating Reference Tables

I used SQL `INSERT INTO` statements to add descriptions from the official TLC data dictionary. These descriptions explain the numeric codes that appear in the trip dataset.

![Vendor records](screenshots/17_vendor_records.png)

**Figure 3: Vendor reference data.** I inserted and verified four technology-provider records.

![Rate-code records](screenshots/18_rate_code_records.png)

**Figure 4: Fare rate categories.** I inserted and verified seven rate-code records.

![Payment-type records](screenshots/19_payment_type_records.png)

**Figure 5: Payment methods.** I inserted and verified seven payment-type records.

**SQL script:** [`sql/02_insert_lookup_data.sql`](sql/02_insert_lookup_data.sql)

## 5. Importing Taxi Zones from CSV

Unlike the three small reference tables, I imported the **265 taxi zones directly from a CSV file** using SQL Developer's Import Data Wizard.

![CSV preview](screenshots/03_csv_data_preview.png)

**Figure 6: Previewing the taxi zone CSV.** I confirmed that SQL Developer correctly read the four source columns.

I selected the **Insert** method and matched each source column with the existing Oracle table:

| CSV column | Oracle column |
|---|---|
| `LocationID` | `LOCATION_ID` |
| `Borough` | `BOROUGH` |
| `Zone` | `ZONE_NAME` |
| `service_zone` | `SERVICE_ZONE` |

![Final column mapping](screenshots/12_final_column_mapping.png)

**Figure 7: Confirming the column mapping.** I checked all four mappings before importing the records.

![Successful import](screenshots/13_import_success.png)

**Figure 8: Successful CSV import.** SQL Developer confirmed that the import completed and was committed.

## 6. Verifying the Imported Data

I ran SQL queries to verify the number and completeness of the imported taxi zones. The results showed **265 records, 265 unique location IDs, and non-null values in all four columns**.

![Imported taxi zones](screenshots/14_imported_zones.png)

**Figure 9: Checking the imported locations.** The query confirmed that 265 taxi zone records were stored in Oracle.

I also checked the total records across the four populated reference tables:

![Lookup data summary](screenshots/20_lookup_data_summary.png)

**Figure 10: Summary of populated reference tables.** The database contains 4 vendors, 7 rate codes, 7 payment types, and 265 taxi zones — **283 reference records in total**.

Additional screenshots of the import wizard and individual field mappings are available in the [`screenshots`](screenshots/) folder.

## 7. Current Progress and Next Steps

| Completed | Still to implement |
|---|---|
| Dataset exploration and CSV preparation | Import large taxi trip CSV into staging |
| Creation of 16 Oracle tables | PL/SQL validation and rejection logging |
| Population of vendor, rate, and payment lookups | Business rules, triggers, and security checks |
| Import and verification of 265 taxi zones | Reports, findings, and prediction |
| SQL scripts committed to GitHub | AI question answering and final demonstration |

**Next, I will prepare the large taxi trip import, load raw records into `STG_TAXI_TRIPS`, and clean them with PL/SQL before transferring accepted records into `TAXI_TRIPS`.**

## 8. Tools and Repository

I am using **Oracle Database 21c XE**, **Oracle SQL Developer**, **VS Code**, **Python/Jupyter Notebook**, **Git**, and **GitHub**. I save my SQL scripts in `sql/`, notebooks in `notebooks/`, implementation evidence in `screenshots/`, and final reports in `reports/`.

I update this README and push completed work regularly to show my development progress.
So I'm `Currently in development progress`