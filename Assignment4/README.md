# Assignment 4 - The AUCA Registrar Module

**Student 1:** Cyomoro Ruzigana Kenny | ID: 29323
**Branch:** 29323_cyomoro_kenny_ruzigana_assignment4

## 1. Project Organisation
The project is split into five SQL scripts, designed to be run in order on a fresh database:
*   `01_setup_and_baseline.sql`: Creates the logging table/sequence and runs the baseline queries.
*   `02_functions.sql`: Contains the five helper functions.
*   `03_procedures.sql`: Contains the core procedures for enrollment, scoring, and GPA calculation.
*   `04_batch_and_reports.sql`: Contains the cursor-based batch processing and reports.
*   `05_registration_day_test.sql`: The final integration test script.

## 2. Design Decisions
*(This section answers the specific questions asked in the assignment prompt).*

**Why `fn_can_enroll` returns VARCHAR2 instead of BOOLEAN:**
BOOLEAN is a PL/SQL-only data type. If we made `fn_can_enroll` return a BOOLEAN, we would not be able to call it from a standard SQL `SELECT` statement (it would throw an error). Because the assignment requires us to prove these functions work inside SQL, we return a `VARCHAR2` containing the status message ('OK', 'COURSE FULL', etc.).

**Why functions do not COMMIT or ROLLBACK (Rule R9):**
Functions are designed to be called inside SQL statements and larger transactions. If a function contained a COMMIT, it would unexpectedly save the entire transaction, breaking transactional integrity. The calling procedure or anonymous block is responsible for saving or rolling back.

## 3. Testing Process & Observations

### Phase 0: Setup and Baseline
*   I created `REGISTRAR_LOG` and verified the `CHECK` constraint by trying to insert an invalid action.
*   I ran the three baseline queries (Capacity, GPA Check, Waiting for Grades) and saved the output. 
*   *Observation:* The baseline GPA check showed me which students would have their GPAs changed once my module ran.

### Phase 1: Helper Functions
*   I tested the 5 functions individually using `SELECT ... FROM dual`.
*   *Challenge:* When testing `fn_student_name` with an invalid ID, it threw an unhandled `NO_DATA_FOUND` error. I fixed this by adding an `EXCEPTION` block to return 'Unknown student'.
*   *Observation:* The `fn_seats_left` function accurately calculated the space in courses 101 and 110.

### Phase 2: Core Procedures
*   I tested `pr_enroll_student` by trying to enroll a valid student, an already enrolled student, and a student with a low GPA into a 500-level course. It correctly printed the `OUT` messages.
*   *Challenge:* For `pr_record_score`, I initially forgot to use `SQL%ROWCOUNT` to check if the enrollment existed. I added `IF SQL%ROWCOUNT = 0 THEN` to handle fake enrollment IDs and prevent the procedure from failing silently.
*   *Observation:* `pr_round_score` successfully changed 87.3 to 87.5 when passed as an `IN OUT` parameter.

### Phase 3: Batch Processing and Reports
*   I ran `pr_recalculate_all_gpas` with the default parameter and with `p_min_graded => 3`.
*   *Observation:* `pr_course_report` ran successfully for 'Computer Science' and printed the grade distribution using the inner cursor.

### Phase 4: Registration Day Integration Test
*   I ran the full `05_registration_day_test.sql` script. 
*   *Verification:* After running, I checked the output of the `REGISTRAR_LOG` query. It showed exactly `ENROLL: 1, ENROLL_REJECTED: 6, SCORE: 2, SCORE_REJECTED: 2, GPA_UPDATE: 2`.
*   *Cleanup:* After the `ROLLBACK`, I confirmed that the `ENROLLMENTS` table went back to exactly 75 rows, and the `REGISTRAR_LOG` table had 0 rows, proving the transaction was cleanly undone.


## 4. Lessons Learned and Challenges Faced
*   *"The hardest part was ensuring that Rule R9 (no commit) was followed everywhere. I had to check all my procedures to make sure I removed any COMMIT statements, relying only on the final ROLLBACK in Phase 4."*
*   *"I learned how to pass variables by reference using IN OUT parameters, which was tricky at first but became clear when I tested `pr_round_score`."*
*   *"Using cursors with parameters in Phase 3 helped me see how powerful PL/SQL is compared to standard SQL for generating complex reports."*
*   *"Building the Registration Day test showed me how all the pieces (functions, procedures, logging, and rollback) work together as a single, safe transaction."*
