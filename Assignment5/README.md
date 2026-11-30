# AUCA – Database Development with PL/SQL

## Assignment 5: Registrar Module 2.0 – Packages

**Student Name:** Desiree Monconjay Jacobs  
**Student ID:** 25902  
**Branch:** `25902_desiree_jacobs_assignment5`  


---

## 1. Project Overview

This assignment rebuilds the Registrar Module using Oracle PL/SQL packages. The purpose is to organize related functions, procedures, and constants into reusable packages, hide routines that should only be used internally, and manage registrar activities through package session variables.

The system supports student enrollment, score recording, GPA recalculation, tuition calculation, student transcripts, and course reports. The implementation follows the assignment's ten business rules and leaves transaction control to the calling program.

## 2. Project Files

The `Assignment5` folder contains the following files:

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Conditionally creates the registrar log table and sequence when missing, then displays baseline information. |
| `02_reg_constants_pkg.sql` | Defines shared constants. |
| `03_reg_util_pkg.sql` | Contains reusable utility functions and overloaded functions. |
| `04_registrar_pkg.sql` | Handles enrollment, scores, GPA, logging, and session management. |
| `05_report_pkg.sql` | Handles tuition calculations, transcripts, and course reports. |
| `06_integration_test.sql` | Tests the registrar module and transaction rollback. |
| `07_package_management.sql` | Checks package status, dependencies, recompilation, and removal of old routines. |
| `README.md` | Explains the package design, dependencies, test results, challenges, and assignment questions. |
| `25902_desiree_jacobs_assignment5.pdf` | Contains the assignment report and selected SQL Developer evidence screenshots. |

The SQL scripts are arranged in numerical order and are intended to be executed in the `DESIREE` schema in `XEPDB1`.

## 3. Design Decisions and Package Structure

### 3.1 REG_CONSTANTS_PKG

This package specification stores the shared constants used by the registrar module:

- Grade boundaries and pass mark.
- Score limits and rounding step.
- GPA divisor and maximum GPA.
- Minimum GPA for 500-level courses.
- Tuition per credit.
- Student and enrollment status values.
- The five registrar log action names.

It contains a specification only because it declares constants and does not need executable package-body routines.

### 3.2 REG_UTIL_PKG

This package contains reusable functions:

- `letter_grade` – determines the letter grade from a score and returns `NULL` for a null score.
- `round_score` – rounds a score to the nearest 0.5.
- `student_name` – retrieves a student's name by ID or formats a first/last name pair.
- `seats_left` – calculates available course seats using either course ID or course code.
- `format_rwf` – formats monetary amounts in Rwandan francs.

The overloaded `student_name` and `seats_left` functions demonstrate how Oracle selects a routine based on parameter types. The course-code version of `seats_left` delegates to the course-ID version so the seat calculation is implemented once. The utility functions are data-reading helpers and do not modify database records.

### 3.3 REGISTRAR_PKG

This package manages the main registrar operations.

**Public elements**

| Public routine | Purpose |
|---|---|
| `enroll_student` (course ID version) | Enrolls a student using a course ID. |
| `enroll_student` (course code version) | Enrolls a student using a course code. |
| `record_score` | Validates, rounds, and records a score. |
| `recalculate_gpa` | Calculates and updates a student's GPA. |
| `print_session_summary` | Displays the current session activity counters. |
| `reset_session` | Resets the session counters. |

These routines are public because they are the operations that other programs or users of the registrar module need to access.

**Private elements and justification**

| Private element | Purpose | Why it is private |
|---|---|---|
| `can_enroll` | Checks student existence, active status, course existence, duplicate enrollment, available seats, and GPA eligibility. | It is an internal validation routine. Callers should use `enroll_student` rather than bypassing the enrollment process. |
| `log_action` | Inserts registrar activities into `REGISTRAR_LOG`. | Logging is an internal implementation detail managed automatically by public registrar operations. |
| `v_enrolled` | Counts successful enrollments during the session. | It is session state and should only be changed by package operations. |
| `v_rejected` | Counts rejected enrollment requests. | It prevents external programs from changing session statistics directly. |
| `v_scores_saved` | Counts successfully recorded scores. | It is maintained internally whenever a score is saved. |
| `v_scores_rejected` | Counts rejected score requests. | It is maintained internally to keep the session summary accurate. |
| `v_gpas_updated` | Counts successful GPA updates. | It is maintained by the package rather than exposed for external modification. |
| `v_session_start` | Stores the time the current package session started. | It is internal session information used by `print_session_summary`. |
| `v_current_semester` | Stores the semester read from `COURSES`. | It is used internally for enrollment messages and does not need to be changed by callers. |

Keeping these elements private protects the package's internal logic and ensures that its public routines control operations and session state.

### 3.4 REPORT_PKG

This package provides reporting and tuition operations.

| Public routine | Purpose |
|---|---|
| `tuition_for_student` | Calculates tuition using a student's active enrolled credits. |
| `tuition_for_credits` | Calculates tuition for a specified number of credits. |
| `student_transcript` | Displays a student's academic transcript. |
| `course_report` | Displays course information and grade distributions, optionally filtered by department. |

The package reuses functions from `REG_UTIL_PKG` and constants from `REG_CONSTANTS_PKG`.

## 4. Package Dependencies and Management

### 4.1 Package Dependencies

The dependencies were examined using Oracle's `USER_DEPENDENCIES` view.

| Dependent object | Referenced object |
|---|---|
| `REGISTRAR_PKG` body | `REG_CONSTANTS_PKG` specification |
| `REGISTRAR_PKG` body | `REG_UTIL_PKG` specification |
| `REG_UTIL_PKG` body | `REG_CONSTANTS_PKG` specification |
| `REG_UTIL_PKG` body | `REG_UTIL_PKG` specification |
| `REPORT_PKG` body | `REG_CONSTANTS_PKG` specification |
| `REPORT_PKG` body | `REG_UTIL_PKG` specification |

The `REG_UTIL_PKG` body appearing as dependent on its own specification is a normal package dependency: the body is compiled against its public specification.

### 4.2 Package Initialization and Session State

The initialization section of `REGISTRAR_PKG` records the session start time, reads the current semester from `COURSES`, initializes the counters, and displays:

`registrar_pkg loaded for Fall 2024`

Testing confirmed that the initialization section executes when the package is first referenced in a database session. A second call in the same session did not display the initialization message again and retained the original session start time. After disconnecting and reconnecting, the message appeared again and a new session start time was recorded.

### 4.3 Package Recompilation

The registrar package body was recompiled using:

`ALTER PACKAGE registrar_pkg COMPILE BODY;`

After recompilation, both the `REGISTRAR_PKG` specification and body remained `VALID`. Recompiling the body does not change the public interface. Changing the specification can affect dependent objects because it defines the public interface.

### 4.4 Removal of Old Standalone Routines

The package management script checked dependencies before removing the old standalone Assignment 4 routines. The following 12 routines were removed:

- `FN_LETTER_GRADE`
- `FN_STUDENT_NAME`
- `FN_SEATS_LEFT`
- `FN_STUDENT_AVERAGE`
- `FN_CAN_ENROLL`
- `PR_LOG_ACTION`
- `PR_ROUND_SCORE`
- `PR_ENROLL_STUDENT`
- `PR_RECORD_SCORE`
- `PR_RECALCULATE_GPA`
- `PR_RECALCULATE_ALL_GPAS`
- `PR_COURSE_REPORT`

The final verification returned no rows for the retired standalone routines. All seven package objects remained `VALID`.

## 5. Testing and Actual Results

### 5.1 Phase 0 – Setup and SQL Baseline

The connection check confirmed user `DESIREE` and container `XEPDB1`. The `REGISTRAR_LOG` table and `REGISTRAR_LOG_SEQ` sequence already existed, so the setup logic preserved them rather than recreating them.

The existing `REGISTRAR_LOG` definition was inspected and confirmed these columns: `LOG_ID`, `ACTION`, `STUDENT_ID`, `COURSE_ID`, `DETAILS`, `LOGGED_BY`, and `LOGGED_AT`. The `DETAILS` column is `VARCHAR2(400)`, `LOGGED_BY` defaults to `USER`, and `LOGGED_AT` defaults to `SYSDATE`. The action check constraint permits `ENROLL`, `ENROLL_REJECTED`, `SCORE`, `SCORE_REJECTED`, and `GPA_UPDATE`.

**Initial table counts**

| Table | Actual rows |
|---|---:|
| `STUDENTS` | 50 |
| `COURSES` | 15 |
| `ENROLLMENTS` | 75 |
| `REGISTRAR_LOG` | 0 |

**Tuition baseline for students 1001–1010**

The baseline query used a left join to include students even if they had no active enrollments, and calculated tuition at RWF 150,000 per active credit.

| Student | Active enrollments | Active credits | Tuition |
|---|---:|---:|---:|
| Alice Johnson (1001) | 4 | 14 | RWF 2,100,000 |
| Bob Smith (1002) | 3 | 10 | RWF 1,500,000 |
| Carol White (1003) | 3 | 10 | RWF 1,500,000 |
| David Green (1004) | 3 | 9 | RWF 1,350,000 |
| Emma Davis (1005) | 3 | 10 | RWF 1,500,000 |
| Frank Miller (1006) | 3 | 11 | RWF 1,650,000 |
| Grace Wilson (1007) | 3 | 10 | RWF 1,500,000 |
| Henry Moore (1008) | 3 | 9 | RWF 1,350,000 |
| Ivy Taylor (1009) | 3 | 10 | RWF 1,500,000 |
| Jack Anderson (1010) | 2 | 7 | RWF 1,050,000 |

**Computer Science grade distribution**

The CASE-based query returned 10 CS courses and counted ungraded active enrollments separately from grades A–F. Selected baseline results:

| Course | A | B | C | D | F | Ungraded |
|---|---:|---:|---:|---:|---:|---:|
| CS101 | 2 | 5 | 3 | 0 | 0 | 0 |
| CS201 | 4 | 4 | 1 | 0 | 0 | 0 |
| CS202 | 2 | 5 | 1 | 0 | 0 | 2 |
| CS301 | 1 | 4 | 1 | 0 | 0 | 0 |
| CS302 | 3 | 2 | 1 | 0 | 0 | 0 |
| CS401 | 1 | 2 | 1 | 0 | 0 | 0 |
| CS402 | 0 | 2 | 1 | 0 | 0 | 1 |
| CS403 | 1 | 2 | 1 | 0 | 0 | 0 |
| CS404 | 0 | 1 | 1 | 0 | 0 | 1 |
| CS501 | 2 | 0 | 0 | 0 | 0 | 0 |

The baseline query output was captured successfully. The package-object query at this stage returned seven package objects, all `VALID`.

### 5.2 Phase 1 – Constants Package

The `REG_CONSTANTS_PKG` specification was created successfully and verified as `VALID`. It centralizes fixed values so the same business rules do not need to be repeated throughout the other packages. No package body is required.

### 5.3 Phase 2 – Utility Package

The utility package specification and body compiled successfully and were tested using SQL SELECT statements.

| Function test | Actual result |
|---|---|
| `letter_grade(87.3)` | B |
| `round_score(87.3)` | 87.5 |
| `student_name(1001)` | Alice Johnson |
| `student_name('Alice', 'Johnson')` | Alice Johnson |
| `seats_left(103)` before integration enrollment | 15 |
| `seats_left('CS202')` before integration enrollment | 15 |
| `format_rwf(1500000)` | RWF 1,500,000 |
| Unknown student ID | `Unknown student` |
| Invalid course ID | `NULL` seat result |

The two versions of `student_name` returned the same formatted name. The two versions of `seats_left` provided the same calculation through different parameter types.

### 5.4 Phase 3 – Registrar Package

The registrar package specification and body compiled successfully. The tests verified enrollment by course ID and course code, duplicate prevention, 500-level GPA eligibility, inactive-student rejection, course-capacity enforcement, invalid-course rejection, score validation and rounding, GPA recalculation, session summary, and counter reset.

The exact integration-test outcomes are summarized in Section 5.6.

### 5.5 Phase 4 – Reporting Package

The reporting package specification and body compiled successfully.

The transcript for student 1001, Alice Johnson, displayed active courses, scores, grades, GPA, credits, and tuition. Actual transcript results included:

- GPA: 3.80.
- Total active credits: 14.
- Tuition: RWF 2,100,000.

The Computer Science course report displayed 10 courses, available seats, and grade distributions.

### 5.6 Phase 5 – Integration Test

The integration test was executed using the required P1–P15 calls.

| Test | Expected result | Actual result |
|---|---|---|
| P1 – Enroll student 1010 in course 103 | Enrolled | Successful; enrollment ID 81 |
| P2 – Duplicate enrollment | Rejected: `ALREADY ENROLLED` | Rejected: `ALREADY ENROLLED` |
| P3 – GPA eligibility | Rejected: `GPA TOO LOW` | Rejected: `GPA TOO LOW` |
| P4 – Inactive student | Rejected: `STUDENT NOT ACTIVE` | Rejected: `STUDENT NOT ACTIVE` |
| P5 – Course capacity | Rejected: `COURSE FULL` | Rejected: `COURSE FULL` |
| P6 – Invalid course code | Rejected: `COURSE NOT FOUND` | Rejected: `COURSE NOT FOUND` |
| P7 – Seats left | Both overloads return 14 | Course ID 103: 14; course code CS202: 14 |
| P8 – Valid score | Score saved: 87.5 (B) | 87.3 rounded to 87.5 (B) |
| P9 – Invalid score | Rejected; existing score unchanged | Rejected: `INVALID SCORE`; score remained 80 |
| P10 – GPA recalculation | 2.80 → 3.05 | Old GPA 2.80; new GPA 3.05 |
| P11 – Tuition | Alice RWF 2,100,000; Jack RWF 1,500,000 | Both values matched |
| P12 – Session summary | Enrolled 1, rejected 5, scores saved 1, scores rejected 1, GPA updates 1 | All counters matched |
| P13 – Reset session | All counters 0 | All five counters reset to zero |
| P14 – Private routine access | `PLS-00302` compilation error | Expected `PLS-00302` received |
| P15 – After rollback | 75 enrollments; no test log rows | 75 enrollments; 0 registrar log rows |

**P12 – Session summary**

The actual counters were: Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, and GPAs updated 1.

**P13 – Reset session**

After calling `reset_session`, all five counters returned to zero.

**P14 – Private routine access**

An attempt to call `registrar_pkg.can_enroll(1010, 103)` from outside the package produced:

`PLS-00302: component 'CAN_ENROLL' must be declared`

This confirmed that `can_enroll` is private and is not part of the package's public interface.

**P15 – Rollback verification**

The integration test was rolled back. Final database verification showed:

- Total enrollments: 75.
- Registrar log rows: 0.
- Student 1010 status: Active; GPA: 2.80.
- Student 1049 status: Active; GPA: 3.70.
- Course 115 capacity: 35.
- Student 1010's original enrollments remained unchanged.

The transaction rollback restored the original database records and removed the test changes. Package session variables are separate from transactional table data, so the rollback does not reset them. In this run the counters were already zero because `reset_session` was called in P13, before the rollback.

## 6. Answers to the Assignment README Questions

### Q1. Explain why this package has no body, and what would have to be recompiled if the tuition rate changed next year.

`REG_CONSTANTS_PKG` has no body because it contains only constant declarations. It does not contain procedures or functions that require executable implementation.

The tuition rate is stored in `c_tuition_per_credit`, so changing the rate requires updating the package specification. The dependency query showed that `REG_UTIL_PKG`, `REGISTRAR_PKG`, and `REPORT_PKG` bodies depend on `REG_CONSTANTS_PKG`. Those dependent objects should be checked for invalidation and recompiled if necessary after the specification changes.

### Q2. Explain when the initialization section runs, and what you observed when you called the package a second time in the same session and then again in a new session.

The package initialization section runs when the package is first referenced in a database session.

During testing, the initialization message was:

`registrar_pkg loaded for Fall 2024`

When I called the package again in the same session, the initialization section did not run again and the original session start time remained unchanged. After disconnecting and reconnecting, the initialization message appeared again, and a new session start time was recorded. This confirmed that initialization occurs once per database session.

### Q3. After the ROLLBACK, run print_session_summary again (before reset_session). Explain why the counters did or did not go back to their earlier values.

In my test run, `reset_session` was called in P13 before the ROLLBACK, so every counter was already 0 (Enrolled 0, Rejected 0, Scores saved 0, Scores rejected 0, GPAs updated 0) when the rollback ran. The zeros are therefore the result of `reset_session`, not of the rollback.

The counters do not go back to their earlier values on a rollback because they are package variables stored in the current database session. A SQL `ROLLBACK` reverses transactional database changes, such as inserts and updates, but it does not reset package variables in memory. They only change when `reset_session` is called or the database session ends.

### Q4. Explain why changing a package body does not force the objects that call the package to be recompiled, while changing its specification can.

Other objects depend on the package specification because it defines the public interface they use. They do not depend directly on the internal implementation in the package body.

Therefore, changing the package body does not normally force callers to be recompiled, provided the specification remains unchanged. Changing the specification can affect the public interface, so dependent objects may become invalid and require recompilation.

This was tested by executing:

`ALTER PACKAGE registrar_pkg COMPILE BODY;`

After recompilation, both the `REGISTRAR_PKG` specification and body remained `VALID`.

## 7. Challenges and Lessons Learned

The main technical challenges addressed during the assignment included:

**1. DDL implicit commits**

Oracle DDL statements can cause implicit commits. This means a `ROLLBACK` cannot undo changes committed by DDL. Setup, package compilation, and integration testing therefore need to be run in a careful order so the test transaction can be rolled back correctly.

**2. Leftover records from an earlier test run**

An earlier integration-test attempt left an enrollment record and registrar log rows in the database. The records were inspected and cleaned up before the corrected integration test. The starting state was then verified as 75 enrollments and zero registrar log rows.

**3. Understanding package visibility**

Routines needed by other programs belong in the package specification, while internal routines such as `can_enroll` and `log_action` belong in the package body. The external `PLS-00302` test confirmed this visibility boundary.

**4. Understanding session state**

Package variables keep their values during a database session. A transaction rollback does not reset those variables, which is why the counters are not restored by a rollback and only change through `reset_session` or a new session.

**5. Understanding package dependencies**

Using `USER_DEPENDENCIES`, `USER_OBJECTS`, and `USER_SOURCE` helped verify how package specifications and bodies relate to other database objects and how recompilation affects validity.

## 8. Business Rules Implemented

| Rule | Description |
|---|---|
| R1 | Only students whose status is Active may enroll. |
| R2 | A student cannot enroll twice in the same course while an active enrollment exists. |
| R3 | Active enrollments cannot exceed a course's maximum capacity. |
| R4 | 500-level courses require a GPA of at least 3.0. |
| R5 | Scores must be between 0 and 100 and are rounded to the nearest 0.5. |
| R6 | Grades are assigned using the required score ranges: A, B, C, D, and F. |
| R7 | GPA is the average of graded scores divided by 25, rounded to two decimal places, and cannot exceed 4.00. |
| R8 | Enrollment, rejected enrollment, score changes, and GPA changes are recorded in `REGISTRAR_LOG`. |
| R9 | Packaged routines do not commit or roll back transactions. |
| R10 | Tuition is RWF 150,000 per active credit. |

## 9. Conclusion

Assignment 5 reorganized the Registrar Module into four Oracle PL/SQL packages. The packages centralize constants, provide reusable utility functions, manage enrollment and score operations, and generate tuition and academic reports.

The integration tests confirmed the required enrollment checks, score validation, GPA recalculation, session management, private routine protection, and rollback behavior. The final database verification confirmed that the database returned to 75 enrollments and zero registrar log rows after rollback. All seven package objects remained valid.
