# Assignment 5 – Registrar Module 2.0 (Packages)

**Course:** INSY 8311 – Database Development with PL/SQL
**Student:** MUTAMU KEZA Belinda | **ID:** 28774
**Database:** Oracle XEPDB1, schema of the `lecturer` user

## How to run

Run the scripts in order with *Run Script (F5)* in SQL Developer, or with `@file` in SQL*Plus:

| # | Script | Phase |
|---|--------|-------|
| 1 | `01_setup_and_baseline.sql` | 0 – log table (only if missing) and SQL baseline |
| 2 | `02_reg_constants_pkg.sql` | 1 – constants (specification only) |
| 3 | `03_reg_util_pkg.sql` | 2 – shared functions and overloading |
| 4 | `04_registrar_pkg.sql` | 3 – enrollment, scores, GPA, session state |
| 5 | `05_report_pkg.sql` | 4 – tuition, transcript, course report |
| 6 | `06_integration_test.sql` | 5.1 – tests P1–P15 (ends with ROLLBACK) |
| 7 | `07_package_management.sql` | 5.2 – dependencies, recompile, retire old objects |

## How the four packages depend on each other

```
reg_constants_pkg   (spec only, depends on nothing)
      ▲        ▲          ▲
      │        │          │
reg_util_pkg   │          │
      ▲   ▲    │          │
      │   └─ registrar_pkg│
      │                   │
      └──────── report_pkg┘
```

- `reg_constants_pkg` is the base. Every other package reads its constants.
- `reg_util_pkg` uses `reg_constants_pkg`.
- `registrar_pkg` uses `reg_constants_pkg` and `reg_util_pkg` (`seats_left`, `student_name`, `round_score`, `letter_grade`).
- `report_pkg` uses `reg_constants_pkg` and `reg_util_pkg` (`format_rwf`, `letter_grade`, `seats_left`, `student_name`).
- `registrar_pkg` and `report_pkg` do not depend on each other. The integration test calls both of them.

`07_package_management.sql` shows this from `USER_DEPENDENCIES`.

## Public and private elements

| Package | Public | Private | Why private |
|---------|--------|---------|-------------|
| reg_constants_pkg | all constants | – | Constants are read-only, so making them public is safe. They have to be public so the other packages can use them. |
| reg_util_pkg | `letter_grade`, `round_score`, `student_name` ×2, `seats_left` ×2, `format_rwf` | – | They are all shared helpers used by other packages and in SQL. |
| registrar_pkg | `enroll_student` ×2, `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` | `can_enroll` | Without it, staff could skip the actual enrollment and bypass logging (R8) and the session counters. Only `enroll_student` should use it. |
| | | `log_action` | Nobody should be able to write fake rows to REGISTRAR_LOG. A log row is only written as a side effect of a real action. |
| | | `g_enrolled`, `g_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updates` | If they were public, any program could change the counters and the session summary would be wrong. They are changed only by the procedures, and read and reset through `print_session_summary` and `reset_session`. |
| | | `g_session_start`, `g_semester` | The initialization section sets them once. Nobody outside the package needs to change them. |
| report_pkg | `tuition_for_student`, `tuition_for_credits`, `student_transcript`, `course_report` | the cursors inside `course_report` | They are only used inside that procedure. |

## README question 1 – why does reg_constants_pkg have no body?

A package body is needed only to implement something declared in the specification, such as a procedure, a function or a cursor with a query, or to hold an initialization section. `reg_constants_pkg` declares only constants, and each constant gets its value directly in its declaration. There is no code to implement, so the specification is complete without a body.

**If the tuition rate changed next year:** I would change `c_tuition_per_credit` in the specification and recompile `reg_constants_pkg`. Because that changes a specification, Oracle marks every object that depends on it as INVALID: `reg_util_pkg`, `registrar_pkg`, `report_pkg` and any other program that references the package. Each one recompiles automatically the next time it is called, or I can run `ALTER PACKAGE ... COMPILE` for each. No other code changes are needed, because 150,000 is written in only one place.

## README question 2 – when does the initialization section run?

The initialization section runs **once per session**, the first time any element of `registrar_pkg` is referenced in that session. That happens when the package is loaded into the session's memory.

*What I observed:*
- In `06_integration_test.sql` the first reference to the package was `EXEC registrar_pkg.reset_session`. The message `registrar_pkg loaded for Fall 2024` was printed at that point, before the tests started.
- After that, I called the package many more times in the same session (P1–P13). The message was **not** printed again, and every `print_session_summary` showed the same start time (`2026-12-02 17:14:36`). The counters kept their values from one call to the next, which is why P12 could show 1 / 5 / 1 / 1 / 1.
- In a new session (after disconnecting and reconnecting), the package is loaded again. The message is printed again with a new start time, and all the counters start at 0, because every session has its own private copy of the package variables.

Recompiling a package (for example with `ALTER PACKAGE ... COMPILE BODY`) also throws away the existing state. A session that was using the old version gets `ORA-04068: existing state of packages has been discarded` once, and then the package loads again.

## README question 3 – summary after ROLLBACK

After the `ROLLBACK` I ran `print_session_summary` before calling `reset_session`. The counters **did not** go back to their earlier values. They still showed Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1.

The reason is that package variables live in the session's memory (the UGA/PGA), not in database tables. ROLLBACK undoes only changes to data recorded in the transaction: the INSERT into ENROLLMENTS, the UPDATEs and the REGISTRAR_LOG rows. Assigning a value to a PL/SQL variable is not a database change, so it is not part of the transaction. That is why P15 shows 75 enrollments and no log rows from the test, while the counters still describe the work done in the session. To set them back to zero, `reset_session` has to be called explicitly (P13).

## README question 4 – body change vs specification change

Other programs compile only against the **specification** of a package: the names, parameters and types of its public elements. They never reference the body directly. In `USER_DEPENDENCIES`, the callers point to the `PACKAGE`, not to the `PACKAGE BODY`.

- If I change and recompile **only the body**, the specification stays the same, so the interface the callers were compiled against is still valid. Callers stay VALID and do not need recompiling. `07_package_management.sql` shows this: after `ALTER PACKAGE registrar_pkg COMPILE BODY`, everything is still VALID.
- If I change the **specification**, for example by adding a parameter or changing a constant, the interface the callers relied on may now be different. Oracle marks all dependent objects INVALID and recompiles them on their next use. If the change broke them, for example because a removed procedure is still called, they fail to compile.

This is why the specification should be designed carefully and kept stable, while the body can be fixed or improved freely.

## Overloading (Phase 2 comment, summary)

Oracle chooses the version from the number of arguments and their data type family. `student_name(1001)` matches the NUMBER version, and `student_name('ana','uwase')` matches the two-VARCHAR2 version. `seats_left(103)` matches the NUMBER version, and `seats_left('CS202')` matches the VARCHAR2 version. Two versions that each take a single NUMBER would have the same signature, so every call would fail with PLS-00307 (too many declarations match this call).

## Lessons learned

- **One place for every fixed value.** In Assignment 4, numbers like 25, 90 and 150,000 were repeated in several functions. With `reg_constants_pkg`, each one is written only once, so if the tuition rate changes next year I edit one line and recompile. I also learned that a package containing only constants does not need a body at all.
- **Public vs private is a design decision, not just syntax.** Putting `can_enroll` and `log_action` only in the body means nobody can skip the official `enroll_student` procedure or write fake rows to the log. Test P14 proved it: calling `registrar_pkg.can_enroll` from outside failed with `PLS-00302`.
- **Overloading keeps the interface simple.** Staff can enroll a student with the course ID or the course code (`'CS202'`), but the enrollment logic exists only once, because the code version just finds the ID and calls the ID version. The same idea applies to `seats_left`. Test P7 returned 14 for both versions.
- **Package state belongs to the session, not to the transaction.** This surprised me the most. After the ROLLBACK, the data went back to 75 enrollments with no log rows, but `print_session_summary` still showed 1 / 5 / 1 / 1 / 1. Only `reset_session` set the counters back to 0.
- **The initialization section runs once per session.** The message `registrar_pkg loaded for Fall 2024` appeared only on the first call, not on the later ones.
- **Checking against a plain SQL baseline is a good way to test.** I compared `report_pkg.tuition_for_student` with the Phase 0 tuition query and got MATCH for all ten students. The Computer Science course report showed the same grade distribution as the Phase 0 query.
- **Dependencies decide what is safe to drop.** Before dropping the old functions and procedures, I used `USER_DEPENDENCIES` to show that no package used them. They only depended on each other, for example `PR_ENROLL_STUDENT` used `FN_CAN_ENROLL`, so I dropped the procedures first and then the functions.

## Challenges

- **Getting the exact column names before writing the code.** One wrong column name would stop a package from compiling and give 0 for it. So before writing anything, I queried `USER_TAB_COLUMNS`, `USER_OBJECTS` and the COURSES table. This showed that the department is stored as text in `COURSES.department`, that every course is in `Fall 2024`, and that I already had an `ENROLLMENT_SEQ` from earlier assignments. I used that sequence instead of creating a new one.
- **Making the setup script work in both cases.** `REGISTRAR_LOG` already existed in my database, but the script also has to work on a fresh database. A normal `SELECT` from a table that does not exist yet would not even compile, so I checked `USER_TABLES` / `USER_SEQUENCES` first and used `EXECUTE IMMEDIATE` for anything that touches the log table.
- **Keeping the integration test from changing my data.** All the tests run in one transaction that ends with ROLLBACK. To prove that nothing from the test stayed in REGISTRAR_LOG, I saved the highest `log_id` in a bind variable before the test and counted the rows above it afterwards. The test wrote rows 81–89, and after the ROLLBACK there were 0. The enrollment for P8 is found with SQL (it turned out to be enrollment 121) instead of typing the ID.
- **Test P14 is supposed to fail.** A call to a private routine does not compile, so it cannot stay active in the test script, or the whole script would stop. I ran it in a separate worksheet to take the `PLS-00302` screenshot and kept it commented out in `06_integration_test.sql`.
- **Reading the output in SQL Developer.** Some query results (especially the `reg_util_pkg` proof query) were wrapped over many lines in the Script Output window because the columns are wide, so I needed several screenshots to show all the rows.

## Test results (Phase 5)

| Test | Expected | Actual |
|------|----------|--------|
| P1 | Enrolled | Enrolled: Jack Anderson in CS202 (Fall 2024) |
| P2 | Rejected: ALREADY ENROLLED | Rejected: ALREADY ENROLLED |
| P3 | Rejected: GPA TOO LOW | Rejected: GPA TOO LOW |
| P4 | Rejected: STUDENT NOT ACTIVE | Rejected: STUDENT NOT ACTIVE |
| P5 | Rejected: COURSE FULL | Rejected: COURSE FULL |
| P6 | Rejected: COURSE NOT FOUND | Rejected: COURSE NOT FOUND |
| P7 | 14 and 14 | 14 / 14 |
| P8 | Score saved: 87.5 (B) | Score saved: 87.5 (B) (enrollment 121) |
| P9 | Rejected, score unchanged | Rejected: score 105 is outside 0-100 (score stayed 80) |
| P10 | 2.80 -> 3.05 | 2.80 -> 3.05 |
| P11 | RWF 2,100,000 and RWF 1,500,000 | RWF 2,100,000 and RWF 1,500,000 |
| P12 | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 |
| P13 | All counters 0 | All counters 0 |
| P14 | PLS-00302 | PLS-00302: component 'CAN_ENROLL' must be declared |
| P15 | 75 enrollments, no test rows in log | 75 enrollments, 0 test rows in log |
