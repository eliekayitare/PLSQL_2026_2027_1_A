# Registrar Module 2.0 – Packages: README

Course:INSY 8311 – Database Development with PL/SQL
Assignment:5 Project: – Registrar Module 2.0 – Packages
Author: Uwimbabazi Alliance | ID: 28756
Database: XEPDB1, user `lecturer`

## How the module is organised

Registrar Module 2.0 replaces the twelve standalone Assignment 4 routines with four packages. Each package has one job, and the dependencies run in one direction only.

reg_constants_pkg      (no dependencies, no body)
        ^
        |
reg_util_pkg           (uses reg_constants_pkg + tables students, courses, enrollments)
        ^
        |
registrar_pkg          (uses reg_constants_pkg + reg_util_pkg + tables + registrar_log)
report_pkg             (uses reg_constants_pkg + reg_util_pkg + tables)

`registrar_pkg` and `report_pkg` do not use each other. The dependencies below come from `USER_DEPENDENCIES` (script 07):

| Referenced package | Used by |
|---|---|
| `reg_constants_pkg` | `registrar_pkg` (body), `reg_util_pkg` (body), `report_pkg` (body) |
| `reg_util_pkg` | `registrar_pkg` (body), `report_pkg` (body), and its own body (the body refers to its own specification) |

Status and size from `USER_OBJECTS` and `USER_SOURCE` (all VALID):

| Package | Specification lines | Body lines |
|---|---|---|
| `reg_constants_pkg` | 34 | none (no body) |
| `reg_util_pkg` | 16 | 123 |
| `registrar_pkg` | 23 | 309 |
| `report_pkg` | 11 | 160 |

## What I did

The module was built in six phases. Phase 0 kept the existing log table and took three SQL snapshots of the data. Phase 1 put every fixed value in one constants package with no body. Phase 2 created the shared read-only functions with two overloaded pairs (`student_name`, `seats_left`). Phase 3 built `registrar_pkg` with a small public interface, two private routines, private session counters and an initialization section. Phase 4 built the tuition functions, a transcript (cursor FOR loop) and a course report (explicit outer cursor with an inner cursor with a parameter). Phase 5 ran an integration test that ends with `ROLLBACK`, and a DBA script that checks status and dependencies, recompiles `registrar_pkg` and retires the old standalone objects.

| File | Phase | Content | Depends on |
|---|---|---|---|
| `01_setup_and_baseline.sql` | 0 | log table and sequence (only if missing), 3 baseline queries | tables `STUDENTS`, `COURSES`, `ENROLLMENTS` |
| `02_reg_constants_pkg.sql` | 1 | all `c_` constants (specification only) | none |
| `03_reg_util_pkg.sql` | 2 | `letter_grade`, `round_score`, `student_name` (2), `seats_left` (2), `format_rwf` | Phase 1 |
| `04_registrar_pkg.sql` | 3 | enrollment, scores, GPA, session state | Phases 0, 1, 2 |
| `05_report_pkg.sql` | 4 | tuition, transcript, course report | Phases 1, 2 |
| `06_integration_test.sql` | 5.1 | tests P1–P15 in one transaction, rolled back | all packages |
| `07_package_management.sql` | 5.2 | status, dependencies, recompile, retire old objects | all packages |

The scripts must run in the order of their numbers, and script 06 in a single session, because the session counters live in the session.

### Business rules and where each one lives

| Rule | Description | Where it is stored |
|---|---|---|
| R1 | Only `Active` students can enroll | `c_student_active`, checked in `registrar_pkg.can_enroll` |
| R2 | No double enrollment | `can_enroll` |
| R3 | Active enrollments may not exceed `max_students` | `reg_util_pkg.seats_left`, checked in `can_enroll` |
| R4 | 500-level courses need GPA 3.0 | `c_min_gpa_500`, checked in `can_enroll` |
| R5 | Score 0–100, rounded to 0.5 | `c_score_min`, `c_score_max`, `c_round_step`, `reg_util_pkg.round_score`, `record_score` |
| R6 | Letter grades | `c_grade_a_min` … `c_grade_d_min`, `reg_util_pkg.letter_grade` |
| R7 | GPA = average / 25, 2 decimals, max 4.00 | `c_gpa_divisor`, `c_gpa_max`, `recalculate_gpa` |
| R8 | Everything logged | private `log_action`, `c_act_*` constants |
| R9 | No COMMIT or ROLLBACK in packages | none of the four packages contains one |
| R10 | RWF 150,000 per credit on Active enrollments | `c_tuition_per_credit`, `report_pkg.tuition_for_credits` |

## Public and private elements

### Public

| Package | Public elements |
|---|---|
| `reg_constants_pkg` | all `c_` constants: grade bounds A–D, pass mark, score range, rounding step, GPA divisor and maximum, 500-level minimum GPA, tuition per credit, status values, five log action names |
| `reg_util_pkg` | `letter_grade`, `round_score`, `student_name` (2 versions), `seats_left` (2 versions), `format_rwf` |
| `registrar_pkg` | `enroll_student` (2 versions), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` |
| `report_pkg` | `tuition_for_credits`, `tuition_for_student`, `student_transcript`, `course_report` |

### Private (in the body of `registrar_pkg`) and why

| Private element | Why it is private |
|---|---|
| `can_enroll` | It is the eligibility check used inside `enroll_student`. If it were public, other programs could run the check and then insert enrollments some other way, skipping the rules. Keeping it private means the only route to a new enrollment is `enroll_student`, which also logs the result and updates the counters. The test P14 shows that calling it from outside fails with `PLS-00302`. |
| `log_action` | Only the package should write to `REGISTRAR_LOG`. If anyone could call it, the log could contain entries for events that never happened, which breaks rule R8. |
| `g_enrolled`, `g_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updates` | These are the session counters. They must only change when one of the public procedures really does the work, so outside code must not be able to write to them. The only ways to read or clear them are `print_session_summary` and `reset_session`. |
| `g_start_time`, `g_semester` | Values set once by the initialization section. No other program needs them, and nobody should be able to change the semester shown in the enrollment message. |
| `c_advanced_level` | The digit (`'5'`) that marks a 500-level course in rule R4. It is not in the rules table of the constants package, and only `can_enroll` uses it, so it stays inside the body. It could also be moved to `reg_constants_pkg` if other packages ever needed it. |

## Design decisions

* `can_enroll` returns `VARCHAR2`, not `BOOLEAN`.** The text is `'OK'` or the first failing rule. The same text becomes the rejection message and the log detail, so the reason is written once. A `BOOLEAN` could only say yes or no.
* The course-code `enroll_student` calls the course-id one.** It only finds the id (or rejects with `COURSE NOT FOUND`). All the enrollment logic exists once, so a rule change is made in one place.
* `seats_left(course_code)` calls `seats_left(course_id)`.** The calculation is never repeated.
* Public functions only read data.** `reg_util_pkg` and `report_pkg` functions change nothing, so they can be used inside `SELECT` statements (shown in Phase 2 and Phase 4).
* No COMMIT or ROLLBACK inside the packages (R9).** The caller decides. Only the test script uses `ROLLBACK`.
* Constants and SQL.** A package constant can be used in PL/SQL code, but not directly inside a plain SQL statement. Inside the package bodies this is fine. In the standalone test query of Phase 2 I had to write the rate as a literal.
* The current semester.** The initialization section reads `max(semester)` from `COURSES`. In my data this gave `Fall 2024`.
* Reasons are the same in the message and the log.** `Rejected: [reason]` is built once and logged as it is.

## My data

When I ran the tests the database held:

| Table | Rows |
|---|---|
| `STUDENTS` | 50 |
| `COURSES` | 15 |
| `ENROLLMENTS` | 13 (ids 96–108, students 1001–1006) |
| `EMPLOYEES` | 40 |
| `DEPARTMENTS` | 6 |
| `REGISTRAR_LOG` | 0 |

The assignment expects 75 enrollments. My `ENROLLMENT_SEQ` is at 141, so more rows existed at some point. I did not add or change data to force the expected values, so tests P5, P7, P10, P11 and P12 differ from the expected column. The reasons are listed under "Differences from the expected results".

## My challenges

* `ORA-00904` on `COURSES.DEPARTMENT_ID`.** My first Computer Science query joined `COURSES` to `DEPARTMENTS` with a column that does not exist. I checked the columns in `USER_TAB_COLUMNS` and found that `COURSES` stores the department as text in `DEPARTMENT`, so the query filters on `c.department = 'Computer Science'`.
* `ORA-06553 / PLS-221` in the proof query of Phase 2.** The `SELECT` used `reg_constants_pkg.c_tuition_per_credit`, which SQL does not accept. I replaced it by the literal 150000 in that test query only.
* The wrong expected values in the integration test.** With 13 enrollments instead of 75, course 115 was never full (P5), seats left was 21 instead of 14 (P7), and the GPA and tuition values of P10 and P11 differed. I recorded the real values instead of changing the data.
* No enrollment with id 5.** P9 as written uses enrollment 5, which does not exist in my data. I find an existing graded enrollment with SQL (the lowest id, 96), so the test checks the real rule: the out-of-range score is rejected and the score stays 92.5.
* The drop step removed too many objects.** My first drop loop dropped every unused function and procedure in the schema: 33 objects instead of the 12 from Assignment 4. The other 21 were exercises from earlier chapters and Oracle `LOGMNR$` helper functions. The script now drops only the 12 named Assignment 4 objects, and only when no package uses them. [ADD: what you did to restore the other objects, for example re-running your earlier scripts.]
* The order of the scripts changed the Phase 0 evidence.** Query 3 of Phase 0 lists the standalone functions and procedures. After script 07 has dropped them it returns no rows, so the evidence for that query is the list printed by step 4a of script 07 on my first run (33 rows).
* Session state after a recompile.** The first runs of `registrar_pkg` printed different start times (09:08:52 and 09:18:36) because recompiling the package discards its session state, so the initialization section ran again.

## Lessons learned

* A specification is the contract and the body is the implementation. I could change the body of `registrar_pkg` and recompile it without any other package becoming invalid, while the contract stayed the same.
* Keeping every fixed value in `reg_constants_pkg` means the grade bounds, the rate and the status names exist in one place. A change is made once and the dependent packages are recompiled.
* Overloading lets staff enroll by id or by code with the same procedure name. Oracle picks the version from the number and datatype of the parameters, which is why two versions with one `NUMBER` parameter each would not work.
* Package variables belong to the session and not to the database. `ROLLBACK` removed the enrollments and the log rows but not the counters.
* Hiding `can_enroll` and `log_action` makes the public interface small, and `PLS-00302` proves that nobody can bypass `enroll_student`.
* The result of a test depends on the data. I compared every difference with my own data instead of editing the data to match the expected value.
* A script that drops objects must name them. A loop over everything in the schema is dangerous.

## README questions

### Question 1: why does `reg_constants_pkg` have no body, and what must be recompiled if the tuition rate changes?

A package body holds executable code: procedure and function bodies and the initialization section. `reg_constants_pkg` contains only constant declarations. A constant already has its value in the specification, so there is nothing for a body to contain, and `USER_OBJECTS` shows one row of type `PACKAGE` and no `PACKAGE BODY`.

If the tuition rate changes, `c_tuition_per_credit` is edited in the specification and the specification is recompiled. Every object that refers to the package depends on it. `USER_DEPENDENCIES` shows three: the bodies of `reg_util_pkg`, `registrar_pkg` and `report_pkg`. Those become invalid and have to be recompiled (Oracle does it automatically on the next call, or I can do it with `ALTER PACKAGE … COMPILE`). `report_pkg.tuition_for_credits` is the only routine that uses the rate directly, and anything that calls it depends on the value indirectly. [ADD your own observation: change the rate temporarily, recompile the specification, check `USER_OBJECTS`, then change it back.]

### Question 2: when does the initialization section run?

The initialization section runs once per session, the first time anything in the package is used in that session (the first call to a public routine or the first reference to a public variable). It does not run again for later calls in the same session, because the package state is kept in memory.

What I observed:

* In my first run the first call printed `registrar_pkg loaded for Fall 2024` and the summary showed the start time `2026-11-23 09:08:52`.
* After I recompiled the package, the state was discarded, so the next run printed the message again and the start time became `09:18:36`.
* When I ran the integration test (`06_integration_test.sql`) afterwards in the same session, the message was not printed again and the summary still showed `09:18:36`. `reset_session` set the counters to 0 but did not change the start time, because it does not run the initialization section.


### Question 3: why did the counters not go back after the `ROLLBACK`?

The counters are private package variables, and package variables live in the memory of the session, not in a table. `ROLLBACK` undoes only the changes made to the database in the transaction: the new enrollments, the changed scores and GPA, the log rows and the two test conditions. In my run the summary after the `ROLLBACK` was identical to the summary before it (enrolled 2, rejected 4, scores saved 1, scores rejected 1, GPA updates 1), although the database was back to 13 enrollments and 0 log rows. Only `reset_session` (test P13) set them back to 0.

### Question 4: why does a body change not force callers to be recompiled, while a specification change can?

A calling object depends on what the specification declares: the names, parameters and types of the public routines. It does not depend on the code inside the body. When I change only the body, the specification is unchanged, so every caller is still correct and stays valid. After `ALTER PACKAGE registrar_pkg COMPILE BODY` both the specification and the body were `VALID`. When the specification changes (a new or removed routine, a changed parameter, a changed constant), the callers were compiled against the old contract, so Oracle marks the dependent objects invalid and they have to be recompiled. [ADD your own observation: recompile the specification of `reg_util_pkg` and look at the status of `registrar_pkg` and `report_pkg` in `USER_OBJECTS`.]

## Test results per phase

The full code of every script is in the `.sql` files of this folder and in the PDF report. The tables below list what I ran, what I expected and what I actually got. The screenshots are in the PDF.


### PHASE 0: Setup and SQL Baseline (`01_setup_and_baseline.sql`)


Query 3 (functions and procedures) was captured in step 4a of script 07 on my first run (33 rows, including the 12 Assignment 4 objects `FN_CAN_ENROLL`, `FN_LETTER_GRADE`, `FN_SEATS_LEFT`, `FN_STUDENT_AVERAGE`, `FN_STUDENT_NAME`, `PR_COURSE_REPORT`, `PR_ENROLL_STUDENT`, `PR_LOG_ACTION`, `PR_RECALCULATE_ALL_GPAS`, `PR_RECALCULATE_GPA`, `PR_RECORD_SCORE`, `PR_ROUND_SCORE`). After script 07 it returns no rows.

| Test | What I ran | Expected | Actual result | Status |
|---|---|---|---|---|
| 0.1 | log table script | keep existing table and sequence | both "already exists - kept" | PASS |
| 0.2a | tuition baseline 1001–1010 | no-enrollment students show 0 | 1001–1006 have tuition, 1007–1010 show 0 | PASS |
| 0.2b | CS grade distribution with CASE | A–F and ungraded counts | 10 courses listed, CS202 has 2 ungraded | PASS |
| 0.2c | FUNCTION and PROCEDURE list | objects the packages replace | listed in step 4a of script 07 | PASS (see note above) |

### PHASE 1: Constants Package (`02_reg_constants_pkg.sql`)


| Test | What I ran | Expected | Actual result | Status |
|---|---|---|---|---|
| 1.1 | compile the specification | no errors | compiled, no errors | PASS |
| 1.2 | `USER_OBJECTS` | one PACKAGE row, no PACKAGE BODY | `REG_CONSTANTS_PKG`, PACKAGE, VALID, no body row | PASS |
| 1.3 | read constants from PL/SQL | values readable | 150000, 90, ENROLL | PASS |

### PHASE 2: Shared Functions and Overloading (`03_reg_util_pkg.sql`)


[ATTACH: screenshot of the output of the one-query proof (the first `select` after the package body), which calls every function on the enrollments of students 1001–1010.]

| Test | What I ran | Expected | Actual result | Status |
|---|---|---|---|---|
| 2.1 | `student_name(999999)` | Unknown student | Unknown student | PASS |
| 2.2 | `student_name('  aLICE ', ' mUGISHA ')` | trimmed, proper case | Alice Mugisha | PASS |
| 2.3 | `round_score(87.3)` | 87.5 | 87.5 | PASS |
| 2.4 | `letter_grade(null)` | null | null | PASS |
| 2.5 | `seats_left(103)` and `seats_left('CS202')` | the same value | 22 and 22 | PASS (25 − 3 on my data) |
| 2.6 | `seats_left('XX999')` | null | null | PASS |
| 2.7 | `format_rwf(1500000)` | RWF 1,500,000 | RWF 1,500,000 | PASS |
| 2.8 | every function in one `SELECT` on real rows | works in SQL | [ADD from your screenshot] | [ADD] |

### PHASE 3: Private Routines, State and Initialization (`04_registrar_pkg.sql`)


| Test | What I ran | Expected | Actual result | Status |
|---|---|---|---|---|
| 3.1 | compile specification and body | no errors | both compiled, no errors | PASS |
| 3.2 | first call in the session | initialization message | `registrar_pkg loaded for Fall 2024` | PASS |
| 3.3 | `enroll_student(1010, 103)` | `Enrolled: [name] in [code] ([semester])` | `Enrolled: Jack Anderson in CS202 (Fall 2024)` | PASS |
| 3.4 | `record_score(…, 87.3)` | `Score saved: 87.5 (B)` | `Score saved: 87.5 (B)` | PASS |
| 3.5 | `recalculate_gpa(1010)` | GPA recalculated (R7) | 2.8 -> 3.5 (one graded course: 87.5 / 25) | PASS |
| 3.6 | `print_session_summary` | counters and start time | enrolled 1, rejected 0, scores saved 1, scores rejected 0, GPA updates 1 | PASS |

### PHASE 4: Reports and Tuition (`05_report_pkg.sql`)


| Test | What I ran | Expected | Actual result | Status |
|---|---|---|---|---|
| 4.1a | `tuition_for_student` in a `SELECT`, 1001–1010 | same as Phase 0 baseline | identical values | PASS |
| 4.1b | `MINUS` in both directions against the baseline | no rows | no rows selected (both) | PASS |
| 4.2a | `student_transcript(1001)` | one line per course, then GPA, credits, tuition | 3 courses, GPA 3.80, 10 credits, RWF 1,500,000 | PASS |
| 4.2b | `student_transcript(1010)` | no courses, tuition 0 | no course lines, GPA 2.80, RWF 0 | PASS |
| 4.2c | `student_transcript(999999)` | unknown student message | `Unknown student: 999999` | PASS |
| 4.3a | `course_report('Computer Science')` | agrees with Phase 0 query 2 | all ten courses match line by line | PASS |
| 4.3b | `course_report` (all departments) | every department printed | 5 departments printed | PASS |

### PHASE 5: Integration test and package management


(The "log rows before rollback" line was added to the script after this run. When it is run again it prints the number of log rows the tests wrote before they were rolled back.)

| Test | Call | Expected | Actual result | Status |
|---|---|---|---|---|
| P1 | `enroll_student(1010, 103, …)` | Enrolled | Enrolled: Jack Anderson in CS202 (Fall 2024) | PASS |
| P2 | `enroll_student(1001, 'CS101', …)` | Rejected: ALREADY ENROLLED | Rejected: ALREADY ENROLLED | PASS |
| P3 | `enroll_student(1016, 'CS501', …)` | Rejected: GPA TOO LOW | Rejected: GPA TOO LOW | PASS |
| P4 | `enroll_student(1049, 104, …)` | Rejected: STUDENT NOT ACTIVE | Rejected: STUDENT NOT ACTIVE | PASS |
| P5 | `enroll_student(1020, 'ENG101', …)` | Rejected: COURSE FULL | Enrolled: Tom Clark in ENG101 (Fall 2024) | DIFF (course 115 has no enrollments in my data) |
| P6 | `enroll_student(1030, 'XX999', …)` | Rejected: COURSE NOT FOUND | Rejected: COURSE NOT FOUND | PASS |
| P7 | `seats_left(103)` and `seats_left('CS202')` | both 14 | 21 and 21 | DIFF (25 − 3 existing − 1 from P1) |
| P8 | `record_score(P1 enrollment, 87.3, …)` | Score saved: 87.5 (B) | Score saved: 87.5 (B) | PASS |
| P9 | `record_score(existing id, 105, …)` | Rejected, score unchanged | Rejected: SCORE MUST BE BETWEEN 0 AND 100; enrollment 96 score 92.5 -> 92.5 | PASS (enrollment 5 does not exist in my data) |
| P10 | `recalculate_gpa(1010, …)` | 2.80 -> 3.05 | 2.80 -> 3.50 | DIFF (one graded course only) |
| P11 | `tuition_for_student(1001)` and `(1010)` | RWF 2,100,000 and RWF 1,500,000 | RWF 1,500,000 and RWF 450,000 | DIFF (different enrollments in my data) |
| P12 | `print_session_summary` | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 | Enrolled 2, Rejected 4, Scores saved 1, Scores rejected 1, GPA updates 1 | DIFF (follows from P5) |
| P13 | `reset_session`, then summary | all 0 | all counters 0 | PASS |
| P14 | `registrar_pkg.can_enroll(1010, 103)` from outside | PLS-00302 | `ORA-06550 … PLS-00302: component 'CAN_ENROLL' must be declared` | PASS |
| P15 | after `ROLLBACK` | 75 enrollments, no test rows in log | 13 enrollments, 0 log rows; 1049 and course 115 restored | PASS for the rollback, DIFF for 75 (my data has 13) |

#### Differences from the expected results

* P5, P12. Course 115 (ENG101) has no enrollments in my data. Setting `max_students` to 3 therefore leaves 3 free seats and student 1020 is enrolled. This also changes P12 from Enrolled 1 / Rejected 5 to Enrolled 2 / Rejected 4.
* P7. Course 103 has `max_students` 25 and 3 Active enrollments (22 seats). After P1 there are 21. The expected 14 needs 10 Active enrollments before P1.
* P10. Student 1010 had no enrollments in my data, so after P1 and P8 the only graded score is 87.5 and the GPA is 87.5 / 25 = 3.50. The expected 3.05 needs another graded course.
* P11.Student 1001 has 10 credits (RWF 1,500,000) and 1010 has one 3-credit course (RWF 450,000).
* P15. The rollback is correct (13 before and 13 after), but the expected number 75 needs the full data set.

All of these follow from the data. None of them comes from the packages, which applied the rules correctly to the data they found.


| Step | Expected | Actual result | Status |
|---|---|---|---|
| list the four packages | specification and body with status and lines | 7 rows, all VALID | PASS |
| dependencies | which packages use `reg_constants_pkg` and `reg_util_pkg` | 6 rows (see Public/private and dependency sections) | PASS |
| `ALTER PACKAGE registrar_pkg COMPILE BODY` | still VALID | `Package REGISTRAR_PKG altered`, both VALID | PASS |
| do packages use the standalone objects? | no | no rows selected | PASS |
| drop the Assignment 4 objects | only those 12 | first run also dropped 21 others (see challenges); the script now names the 12 | corrected |
| final `USER_OBJECTS` list | four packages only | 7 rows, no function or procedure | PASS |



### Why a Plain SQL Baseline Matters

The three queries of Phase 0 are a snapshot of the data before the packages were built. The tuition baseline matched `report_pkg.tuition_for_student` row for row (both `MINUS` queries returned no rows), and the Computer Science grade distribution matched `course_report('Computer Science')` line by line. This shows that the packages give the same answers as the plain SQL, using the real database results.
