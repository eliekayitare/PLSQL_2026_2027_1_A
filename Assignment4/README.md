# The AUCA Registrar Module (PL/SQL)

**Institution:** Adventist University of Central Africa (AUCA)  
**Department:** Information Technology  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Assignment:** Assignment 4 – Procedures and Functions  
**Student Name:** Mutangana Benoni  
**Student ID:** 20252SEN412  

---

## 1. Project Overview

The **AUCA Registrar Module** is a modular PL/SQL database application developed to automate and enforce academic registration, score recording, and GPA management rules for the Registrar's Office. Instead of relying on manual table updates, this module centralizes business logic into standalone functions and stored procedures while maintaining an automated audit trail in `REGISTRAR_LOG`.

### Core Objectives
* **Rule Enforcement:** Programmatically validate student status, duplicate enrollments, course capacity, and GPA prerequisites for 500-level courses.
* **Code Reusability:** Encapsulate shared validation and calculation checks inside standalone helper functions invoked across procedures and SQL queries.
* **Audit Logging:** Automatically record every successful and rejected enrollment, score entry, and GPA recalculation in `REGISTRAR_LOG`.
* **Transaction Control:** Delegate `COMMIT` and `ROLLBACK` management to the calling test script so integration tests can be executed safely and reverted without altering baseline data.

---

## 2. Project Structure

The solution is organized into five sequential SQL scripts corresponding to the five implementation phases of the assignment:

| File Name | Phase | Description |
| :--- | :--- | :--- |
| `01_setup_and_baseline.sql` | **Phase 0** | Creates the `REGISTRAR_LOG` table (with action check constraints) and `REGISTRAR_LOG_SEQ` sequence, followed by baseline queries for course capacity, GPA discrepancies, and ungraded enrollments. |
| `02_functions.sql` | **Phase 1** | Creates and tests five standalone helper functions (`fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, and `fn_can_enroll`). |
| `03_procedures.sql` | **Phase 2** | Creates and tests five core procedures (`pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, and `pr_recalculate_gpa`) using `IN`, `OUT`, and `IN OUT` parameters. |
| `04_batch_and_reports.sql` | **Phase 3** | Implements batch GPA recalculation (`pr_recalculate_all_gpas`) and departmental course reporting (`pr_course_report`) using explicit and parameterized cursors. |
| `05_registration_day_test.sql` | **Phase 4** | Executes the end-to-end Registration Day integration test (Tests T1–T15) within a single transaction, verifies log counts and object validity, and concludes with a `ROLLBACK`. |

---

## 3. Database Objects Specification

### 3.1 Audit Table & Sequence (`01_setup_and_baseline.sql`)
* **`REGISTRAR_LOG`:** Records `log_id`, `action`, `student_id`, `course_id`, `details`, `logged_by`, and `logged_at`. Constrained to valid action types: `'ENROLL'`, `'ENROLL_REJECTED'`, `'SCORE'`, `'SCORE_REJECTED'`, and `'GPA_UPDATE'`.
* **`REGISTRAR_LOG_SEQ`:** Sequence starting at `1` (`INCREMENT BY 1`, `NOCACHE`) used to populate `log_id`.

### 3.2 Standalone Functions (`02_functions.sql`)
* **`fn_letter_grade(p_score IN NUMBER) RETURN VARCHAR2`**  
  Maps numeric scores to letter grades (`A`: $\ge 90$, `B`: $\ge 80$, `C`: $\ge 70$, `D`: $\ge 60$, `F`: $< 60$, or `NULL` if input is `NULL`).
* **`fn_student_name(p_student_id IN students.student_id%TYPE) RETURN VARCHAR2`**  
  Returns the student's full name (`first_name || ' ' || last_name`), or `'Unknown student'` if the ID does not exist.
* **`fn_seats_left(p_course_id IN courses.course_id%TYPE) RETURN NUMBER`**  
  Calculates remaining capacity (`max_students` minus count of `'Active'` enrollments), or `NULL` if the course is not found.
* **`fn_student_average(p_student_id IN students.student_id%TYPE) RETURN NUMBER`**  
  Computes the average of all non-null scores for a student rounded to two decimal places, ignoring ungraded enrollments.
* **`fn_can_enroll(p_student_id, p_course_id) RETURN VARCHAR2`**  
  Checks enrollment eligibility in strict priority order and returns `'OK'` or the first failing rule:
  1. `STUDENT NOT FOUND`
  2. `STUDENT NOT ACTIVE`
  3. `COURSE NOT FOUND`
  4. `ALREADY ENROLLED`
  5. `COURSE FULL`
  6. `GPA TOO LOW` (requires GPA $\ge 3.0$ for 500-level courses)

### 3.3 Stored Procedures (`03_procedures.sql` & `04_batch_and_reports.sql`)
* **`pr_log_action(...)`:** Inserts a standardized audit entry into `REGISTRAR_LOG`.
* **`pr_round_score(p_score IN OUT NUMBER)`:** Rounds a numeric score to the nearest `0.5` (`ROUND(p_score * 2) / 2`).
* **`pr_enroll_student(p_student_id, p_course_id, p_message OUT)`:** Validates eligibility via `fn_can_enroll`, inserts a new `'Active'` enrollment if valid, logs the outcome, and returns a status message.
* **`pr_record_score(p_enrollment_id, p_score, p_message OUT)`:** Validates that the score is within `[0, 100]`, rounds it via `pr_round_score`, determines the grade via `fn_letter_grade`, updates `ENROLLMENTS`, and logs the result.
* **`pr_recalculate_gpa(p_student_id, p_old_gpa OUT, p_new_gpa OUT)`:** Computes GPA using rule R7 ($\min(4.00, \text{ROUND}(\text{avg\_score} / 25, 2))$), updates `STUDENTS` if the value changed, and logs the update.
* **`pr_recalculate_all_gpas(p_min_graded IN NUMBER DEFAULT 1, p_changed OUT, p_unchanged OUT)`:** Processes all `'Active'` students having at least `p_min_graded` scored enrollments and outputs counts of changed and unchanged GPAs.
* **`pr_course_report(p_department IN VARCHAR2 DEFAULT NULL)`:** Uses an explicit outer cursor over `COURSES` and a parameterized inner cursor over `ENROLLMENTS` to print seat availability, graded counts, average scores, letter grade breakdowns (`A/B/C/D/F`), and department totals.

---

## 4. Setup & Execution Guide

### 4.1 Prerequisites
* **Database:** Oracle Database (11g or higher) with base schema objects (`STUDENTS`, `COURSES`, `ENROLLMENTS`, and `ENROLLMENT_SEQ`) already created and populated.
* **Client:** Oracle SQL Developer or SQL\*Plus with server output enabled (`SET SERVEROUTPUT ON;`).

### 4.2 Execution Order
Run the scripts in strict numerical sequence:

```sql
SET SERVEROUTPUT ON;

-- Phase 0: Create audit table, sequence, and run baseline queries
@01_setup_and_baseline.sql

-- Phase 1: Compile and verify helper functions
@02_functions.sql

-- Phase 2: Compile and verify core procedures
@03_procedures.sql

-- Phase 3: Compile and run batch GPA processing and course reports
@04_batch_and_reports.sql

-- Phase 4: Execute Registration Day integration test (includes final ROLLBACK)
@05_registration_day_test.sql
```

> **Important Note:** Ensure any prior unrelated transactions are committed or rolled back before executing `05_registration_day_test.sql`, as Phase 4 ends with a `ROLLBACK` statement to preserve the initial state of the database.

---

## 5. Registration Day Integration Test Summary (`05_registration_day_test.sql`)

| Test | Operation / Request | Expected Result |
| :--- | :--- | :--- |
| **T1** | Enroll Student `1010` in Course `103` | Enrolled (`Bob Mugisha` in `103`) |
| **T2** | Enroll Student `1001` in Course `101` | `Rejected: ALREADY ENROLLED` |
| **T3** | Enroll Student `1016` in Course `110` | `Rejected: GPA TOO LOW` |
| **T4** | Enroll Student `1049` (Suspended) in Course `104` | `Rejected: STUDENT NOT ACTIVE` |
| **T5** | Enroll Student `1020` in Course `115` (Capacity = 3) | `Rejected: COURSE FULL` |
| **T6** | Enroll Student `9999` in Course `101` | `Rejected: STUDENT NOT FOUND` |
| **T7** | Enroll Student `1030` in Course `999` | `Rejected: COURSE NOT FOUND` |
| **T8** | Record score `87.3` for Student `1010` in Course `103` | `Score saved: 87.5 (B)` |
| **T9** | Record score `91.2` for Enrollment `3` | `Score saved: 91 (A)` |
| **T10** | Record score `105` for Enrollment `5` | Rejected (`score must be between 0 and 100`), score unchanged |
| **T11** | Record score `80` for Enrollment `9999` | Rejected (`enrollment not found`) |
| **T12** | Recalculate GPA of Student `1001` | $3.80 \rightarrow 3.57$ |
| **T13** | Recalculate GPA of Student `1010` | $2.80 \rightarrow 3.05$ |
| **T14** | Verify `REGISTRAR_LOG` action counts before rollback | `ENROLL`: 1; `ENROLL_REJECTED`: 6; `SCORE`: 2; `SCORE_REJECTED`: 2; `GPA_UPDATE`: 2 |
| **T15** | Verify database state after `ROLLBACK` | Original `75` enrollments restored; `0` test rows in `REGISTRAR_LOG` |