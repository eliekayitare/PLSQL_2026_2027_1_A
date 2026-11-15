# Assignment 4 - The AUCA Registrar Module

**Student 1:** Cyomoro Ruzigana Kenny | ID: 29323
**Branch:** 29323_cyomoro_ruzigana_kenny_assignment4

## 1. Project Organisation
The project is split into five SQL scripts to be run in order on a fresh database:
*   `01_setup_and_baseline.sql`: Creates the logging table/sequence and runs the Phase 0 baseline queries.
*   `02_functions.sql`: Contains the five helper functions.
*   `03_procedures.sql`: Contains the core procedures for enrollment, scoring, and GPA calculation.
*   `04_batch_and_reports.sql`: Contains the cursor-based batch processing and reports.
*   `05_registration_day_test.sql`: The final integration test script.

## 2. Design Decisions

**Why `fn_can_enroll` returns VARCHAR2 instead of BOOLEAN:**
BOOLEAN is a PL/SQL-only data type. If we made `fn_can_enroll` return a BOOLEAN, we would not be able to call it from a standard SQL `SELECT` statement (it would throw an error). Because we need to call these functions from SQL, we return a `VARCHAR2` containing the status message ('OK', 'COURSE FULL', etc.).

**Why functions do not COMMIT or ROLLBACK (Rule R9):**
Functions are designed to be called inside SQL statements and larger transactions. If a function contained a COMMIT, it would unexpectedly save the entire transaction (including any uncommitted work the user did before calling the function), which breaks transactional integrity. The calling procedure or anonymous block is responsible for saving or rolling back.

## 3. Testing Process & Observations

### Phase 0: Setup and Baseline
*   I created `REGISTRAR_LOG` and verified the `CHECK` constraint by trying to insert an invalid action.
*   I ran the three baseline queries (Capacity, GPA Check, Waiting for Grades) and saved the output. 
*   *Observation:* The baseline GPA check showed me which students would have their GPAs changed once my module ran.

### Phase 1: Helper Functions
*   I created the 5 functions and tested them individually using `SELECT ... FROM dual`.
*   *Challenge:* When testing `fn_student_name` with an invalid ID, it threw an unhandled `NO_DATA_FOUND` error. I fixed this by adding an `EXCEPTION` block to return 'Unknown student'.
*   *Observation:* The `fn_seats_left` function accurately calculated the space in courses 101 and 110.


