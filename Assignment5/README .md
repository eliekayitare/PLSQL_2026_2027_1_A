# Assignment 5 - Registrar Module 2.0 (Packages)

**Student:** KEZA NTIRIVAMUNDA Belyse | **ID:** 28953
**Course:** INSY 8311 - Database Development with PL/SQL
**Branch:** 28953_belyse_keza_ntirivamunda_assignment5

## 1. Folder contents

| File | Phase | What it does |
|---|---|---|
| 01_setup_and_baseline.sql | 0 | Keeps REGISTRAR_LOG, three baseline queries |
| 02_reg_constants_pkg.sql | 1 | Constants package (specification only) |
| 03_reg_util_pkg.sql | 2 | Shared read-only functions, overloaded |
| 04_registrar_pkg.sql | 3 | Enrollment, scores, GPA, session counters |
| 05_report_pkg.sql | 4 | Tuition functions, transcript, course report |
| 06_integration_test.sql | 5 | Integration test in one transaction, then ROLLBACK |
| 07_package_management.sql | 5 | DBA script: status, dependencies, recompile, drop old routines |

## 2. Phase 0 baseline
My database has **70 enrollments** (highest enrollment_id 75), not the 75 mentioned in the
handout. Before recording the baseline I deleted a leftover enrollment (id 82) and restored
a few values (GPAs of students 1001 and 1010, status of student 1049, max_students of
course 115) that my Assignment 4 tests had committed. 

## 3. How the four packages depend on each other

```
reg_constants_pkg   (no dependencies)
      ^
reg_util_pkg        (uses reg_constants_pkg)
      ^
registrar_pkg       (uses reg_util_pkg, reg_constants_pkg)
report_pkg          (uses reg_util_pkg, reg_constants_pkg)
```

`reg_constants_pkg` is the base: it holds the fixed values and depends on nothing. `reg_util_pkg` sits on top of it and uses its constants for grading, rounding and seat counts. `registrar_pkg` and `report_pkg` both sit on top of `reg_util_pkg` and `reg_constants_pkg`, and they don't depend on each other. The dependencies only go one way with no loops, so changing the constants package affects everything above it, but changing only a package body doesn't.*

## 4. Public and private elements

| Package | Public | Private |
|---|---|---|
| reg_constants_pkg | all constants | none |
| reg_util_pkg | letter_grade, round_score, student_name (2), seats_left (2), format_rwf | none |
| registrar_pkg | enroll_student (2), record_score, recalculate_gpa, print_session_summary, reset_session | can_enroll, log_action, five counters, g_start_time, g_semester |
| report_pkg | tuition_for_credits, tuition_for_student, student_transcript, course_report | none |

Reasons for these packages:
1. **can_enroll** – To check whether a student meets the requirements before enrolling in a course.
2. **log_action** – To keep a record of important actions performed in the system for auditing.
3. **Counters** – To track how many operations or events have occurred during execution.
4. **g_start_time** – To store the start time so the system can measure execution duration.
5. **g_semester** – To store the current semester so procedures and functions can use the same semester value.

## 5. README questions

**Q1 (Phase 1). Why has reg_constants_pkg no body, and what must be recompiled if the tuition rate changes next year?**
A body holds executable code. Constants are just values declared in the specification, so there is nothing to put in a body.
If the tuition rate changes, report_pkg and every other program that references the constant becomes INVALID. They get recompiled, automatically on next use or manually.

**Q2 (Phase 3). When does the initialization section run? What did you observe on a second call in the same session, and in a new session?**
It runs once per session, the first time any element of the package is used. It doesn't run again.
My test shows it: the "registrar_pkg loaded for…" line appears only the first time in a session. A new session (a new connection) runs it again, and the start time resets.

**Q3 (Phase 5). After the ROLLBACK, why did the session counters stay the same?**
ROLLBACK undoes changes to table data. The counters are package variables held in the session's memory, which the transaction doesn't control.
My output proves it. Enrolled 1 and Rejected 5 stayed after the rollback, and only reset_session zeroed them.

**Q4 (Phase 5). Why does changing a package body not force callers to be recompiled, while changing the specification can?**
Callers depend on the specification, which defines the interface they compile against. Changing only the body leaves that interface as it was, so Oracle doesn't invalidate dependents.
Changing the specification can break callers, for example by renaming a routine or changing its parameters, so dependents become INVALID and need recompiling.
## 6. Test results that differ from the handout

| Test | Handout | My result |
|---|---|---|
| P7 | both 14 | both 15 | 
| P10 | 2.80 -> 3.05 | 2.80 -> 3.50 | 
| P11 (1010) | RWF 1,500,000 | RWF 450,000 | 
| P15 | 75 enrollments | 70 before and after | 

Facts for the explanations: my dataset has 70 enrollments; student 1010's only graded course
in the test is the one enrolled in P1 (87.5); the code gives the handout's values whenever the
data is the same.

## 7. Lessons learned
-A test script should end in ROLLBACK, so it never leaves data behind, as your A4 test did.
-Splitting the module into packages made the rules easier to find, and constants in one place meant no repeated 25 or 150,000.
-Overloading lets seats_left take an ID or a code while calling the same logic once.
-Private routines hide logic. P14 proved can_enroll can't be called from outside.
-Package variables keep state per session, and a ROLLBACK doesn't touch them.

## 8. Challenges faced
- Leftover committed test data from Assignment 4 made P1 fail (student already enrolled).
- My dataset has 70 enrollments, so several expected numbers differ.
- PLS-00103 on the first compile of reg_util_pkg: only part of the script ran.
- The integration test first asked for bind-variable values, so the snapshot was moved into the PL/SQL block.
