# Assignment 4: The AUCA Registrar Module

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Uwingeli Romeo  
**Student ID:** 28418  
**Database:** Oracle  
**Schema:** project

## 1. Project Overview

This assignment implements a university registrar module using Oracle PL/SQL.

The module manages student enrollment, records examination scores, calculates student GPAs, and generates course reports. It also maintains an activity log for important operations.

## 2. Project Files

| File | Description |
|---|---|
| 01_setup_and_baseline.sql | Creates the registrar log and runs baseline queries |
| 02_functions.sql | Contains five helper functions |
| 03_procedures.sql | Contains five core procedures |
| 04_batch_and_reports.sql | Contains batch GPA processing and course reporting |
| 05_registration_day_test.sql | Tests enrollment, scoring, GPA updates, logging, and rollback |
| README.md | Explains the project and execution instructions |
| 28418_uwingeli_romeo_assignment4.pdf | Assignment report and test evidence |

## 3. Requirements

- Oracle Database
- Oracle SQL Developer
- Access to the provided university database tables
- Permission to create functions, procedures, tables, and sequences

## 4. How to Run

Connect to the appropriate Oracle database schema.

Execute the SQL scripts in the following order:

1. `01_setup_and_baseline.sql`
2. `02_functions.sql`
3. `03_procedures.sql`
4. `04_batch_and_reports.sql`
5. `05_registration_day_test.sql`

Use **F5 (Run Script)** in Oracle SQL Developer.

The integration test script ends with a rollback to reverse its test data changes.

## 5. Main Features

### Student Enrollment

The module validates student and course information before enrollment. It checks student status, duplicate enrollment, available seats, and GPA requirements.

### Score Management

The module validates scores between 0 and 100, rounds valid scores to the nearest 0.5, and assigns letter grades.

### GPA Calculation

Student GPAs are calculated using graded course scores, with a maximum GPA of 4.00.

### Registrar Logging

Enrollment attempts, score updates, rejected operations, and GPA changes are recorded in the registrar log.

### Batch Processing and Reports

The module supports batch GPA recalculation and course reporting using PL/SQL cursors.

## 6. Testing

The registration-day test covers eleven scenarios, including successful operations, validation failures, and GPA recalculation.

Previous integration testing confirmed that the main procedures executed successfully and the final rollback restored the original enrollment and log counts.

## 7. Transaction Management

The procedures do not contain `commit` or `rollback` statements. Transaction control remains with the calling script.

## 8. Conclusion

This assignment demonstrates the use of Oracle PL/SQL functions, procedures, parameters, cursors, validation rules, exception handling, and transaction management to implement a university registrar module.