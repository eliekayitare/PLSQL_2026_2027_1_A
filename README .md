# Assignment 5: Registrar Module 2.0 (Packages)

**Course:** INSY 8311 | **Author:** Umubyeyi Alida | **ID:** 26459
**Database:** Oracle XEPDB1, user `lecturer`

The standalone functions and procedures of Assignment 4 are rebuilt as four packages. Fixed values live in one place, internal routines are hidden, students can be enrolled by course ID or by course code, and a session summary shows what happened during a working session without writing anything extra to the database.

## Files

| Script | Phase | Content |
| --- | --- | --- |
| `01_setup_and_baseline.sql` | 0 | REGISTRAR_LOG / sequence (created only if missing), three baseline SQL queries |
| `02_reg_constants_pkg.sql` | 1 | `reg_constants_pkg` (specification only) |
| `03_reg_util_pkg.sql` | 2 | `reg_util_pkg` (shared functions, overloading) |
| `04_registrar_pkg.sql` | 3 | `registrar_pkg` (enrollment, scores, GPA, session state) |
| `05_report_pkg.sql` | 4 | `report_pkg` (tuition, transcript, course report) |
| `06_integration_test.sql` | 5.1 | P1-P15 in one transaction, ends with ROLLBACK |
| `07_package_management.sql` | 5.2 | inspect, recompile, retire the Assignment 4 objects |

Run the scripts in the order of their numbers (F5 / Run Script) with autocommit off.

## How the four packages depend on each other

```
reg_constants_pkg            (specification only, depends on nothing)
   |
   +-- reg_util_pkg          (uses constants)
   |      |
   |      +-- registrar_pkg  (uses constants + reg_util_pkg, writes REGISTRAR_LOG)
   |      +-- report_pkg     (uses constants + reg_util_pkg)
```

- `reg_constants_pkg` is the bottom layer. Every other package reads it; it reads nothing.
- `reg_util_pkg` holds read-only helpers (`letter_grade`, `round_score`, `student_name`, `seats_left`, `format_rwf`). It uses only the constants, so it can be called from SQL.
- `registrar_pkg` is the only package that changes data (ENROLLMENTS, STUDENTS.gpa, REGISTRAR_LOG).
- `report_pkg` only reads data. It does not call `registrar_pkg`.

The dependencies can be listed with `07_package_management.sql` (query 2, from `USER_DEPENDENCIES`).

## Public and private elements

| Package | Public (specification) | Private (body only) and why |
| --- | --- | --- |
| `reg_constants_pkg` | all `c_` constants (grade boundaries, pass mark, score range and step, GPA divisor/max/decimals, 500-level digit and minimum GPA, tuition rate, currency, status values, five log actions) | none; a constants package has nothing to hide |
| `reg_util_pkg` | `letter_grade`, `round_score`, `student_name` (2 versions), `seats_left` (2 versions), `format_rwf` | none; every function is a helper other packages and SQL statements need |
| `registrar_pkg` | `enroll_student` (2 versions), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` | `can_enroll`: the eligibility rules must only run inside `enroll_student`, so no caller can skip the logging and the counters. `log_action`: one place writes REGISTRAR_LOG, callers cannot write fake log rows. `student_average`: an internal step of the GPA formula, not useful alone. Counters `g_enrolled`, `g_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updates`: can only change through the public procedures, so the summary cannot be falsified. `g_session_start`, `g_semester`: set once by the initialization section. |
| `report_pkg` | `tuition_for_student`, `tuition_for_credits`, `student_transcript`, `course_report` | `active_credits`: shared by `tuition_for_student` and `student_transcript`; it is an implementation detail |

## Design decisions

- **One place for every fixed value.** No grade boundary, GPA divisor or tuition rate is typed inside `reg_util_pkg`, `registrar_pkg` or `report_pkg`; they use `reg_constants_pkg`. The one exception is the proof query in `03_reg_util_pkg.sql`: plain SQL cannot read a package constant (ORA-06553 / PLS-221), so `150000` appears there once, with a comment.
- **Logic written once.** `enroll_student` by code only finds the course ID and then calls the ID version. `seats_left` by code calls the ID version. `tuition_for_student` calls `tuition_for_credits`.
- **`MAX()` instead of exceptions** where "no row" is a normal case (`record_score` reads old values with `MAX`, the initialization section reads the semester with `MAX`), so a missing row never raises NO_DATA_FOUND.
- **R9:** no COMMIT or ROLLBACK anywhere in the packages; the integration test decides with its own ROLLBACK.
- **Public functions do not change data**, so they can be used inside SELECT statements (proved in `03_reg_util_pkg.sql` and `05_report_pkg.sql`).

## README questions

### Question 1 (Phase 1): why has `reg_constants_pkg` no body, and what must be recompiled if the tuition rate changes?

A package body only contains the code of procedures and functions, and the cursors and variables that need initialization logic. This package declares only constants. A constant is fully defined in the specification (name, type and value), so there is nothing left to implement and Oracle does not need a body.

If the tuition rate changes next year, the value `150000` is edited in one place: the specification of `reg_constants_pkg`, which is then recompiled. Oracle marks every object that references the package as INVALID. In this project that is the bodies of `reg_util_pkg`, `registrar_pkg` and `report_pkg`; only `report_pkg` actually uses the tuition constant, but the others reference the same package. The invalid objects are recompiled automatically the next time they are called, or by hand with `ALTER PACKAGE ... COMPILE BODY`. No other source code has to be edited.

### Question 2 (Phase 3): when does the initialization section run?

The initialization section (the `BEGIN ... END registrar_pkg;` at the end of the body) runs **once per database session**, the first time anything in the package is referenced. It records the start time, reads the current semester and prints `registrar_pkg loaded for [semester]`.

What the script `04_registrar_pkg.sql` demonstrates: the first call in a session prints the `loaded for` line; the second call in the same session does not print it again, because the package is already loaded in that session and the state (counters, start time) is kept. In a new connection or worksheet the line appears again, with a new start time and counters at zero, because every session has its own copy of the package state. *(Check this against your own screenshots of the two sessions.)*

### Question 3 (Phase 5): what happens to the counters after ROLLBACK?

They do **not** go back. After the ROLLBACK, `print_session_summary` still shows the same values as before it (Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1). ROLLBACK undoes changes to table data. The counters are package variables in the memory of the session; they are not part of the transaction. Only `reset_session` (or a new session) sets them back to zero. This is why the summary describes what the session *did*, not what is stored in the database.

### Question 4 (Phase 5): why does changing a body not force the callers to be recompiled, while changing a specification can?

Other objects are compiled against the **specification**, the public interface: names, parameters and types. A body can be rewritten in any way as long as it keeps that contract, so the callers stay VALID and need no recompilation. If the specification changes (a parameter, a function, a constant), the contract the callers were compiled against has changed, so Oracle marks them INVALID and they must be recompiled. A practical side effect: recompiling a body discards the package state of sessions that were using it, and those sessions may get ORA-04068 once.

## Test results

The test table P1-P15 with the actual results is in the PDF report. `06_integration_test.sql` runs P1-P13 and P15 in one transaction and then rolls back; P14 (calling the private `can_enroll`) is run once on its own to capture the PLS-00302 screenshot and is then commented out again.

## Lessons learned

- A package specification is a contract. Putting only what other programs need into it makes the module easier to change later, because everything private can be rewritten freely.
- Package variables live as long as the session, not the transaction. This is useful (session summary) and dangerous (state survives a ROLLBACK).
- Overloading is decided by the number and the data-type family of the parameters. Two versions that take a single NUMBER cannot be told apart, which is why the course-code versions take a VARCHAR2.
- A plain SQL statement can call a packaged function but cannot read a packaged constant.
- Keeping logic in one place (the ID version of `enroll_student`, `seats_left`, `tuition_for_credits`) removes repeated code and repeated bugs.

## Challenges

- Handling "row not found" without exceptions where it is a normal case (`MAX()` pattern, `SQL%ROWCOUNT` after an UPDATE).
- Keeping the counters correct on every path of `enroll_student`, including the rejection from the course-code version and the duplicate-key handler.
- Making the integration test repeatable: one transaction, IDs found with SQL, ROLLBACK at the end, and a check that the data is back to its original state.
- Dropping the Assignment 4 objects safely: first checking in `USER_DEPENDENCIES` that no package uses them, then dropping only what exists.
