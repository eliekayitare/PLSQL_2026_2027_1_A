# INSY 8311 - Assignment 5: Registrar Module 2.0

**Author:** Rugema Bill Gates | ID: 28293

The Assignment 4 Registrar Module rebuilt as four packages: every fixed value is defined once,
internal routines are hidden, students can be enrolled by course ID or by course code, and a
session summary shows what happened during a working session.

## Files

| File | Phase | Contents |
|------|-------|----------|
| `01_setup_and_baseline.sql` | 0 | checks/creates `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ`, three baseline queries |
| `02_reg_constants_pkg.sql` | 1 | `reg_constants_pkg` (specification only) |
| `03_reg_util_pkg.sql` | 2 | `reg_util_pkg` and a SELECT that calls every function |
| `04_registrar_pkg.sql` | 3 | `registrar_pkg` |
| `05_report_pkg.sql` | 4 | `report_pkg` and a tuition SELECT |
| `06_integration_test.sql` | 5 | the P1 to P15 integration test |
| `07_package_management.sql` | 5 | script for the database administrator |

## How to run

1. Connect to XEPDB1 as `lecturer` on the lab database (75 enrollments, Assignment 4 objects still there).
2. In SQL Developer open **View > DBMS Output** and add your connection.
3. Run the scripts in number order, `01` to `07`, each one with **F5**.
4. `06` can be repeated, it ends with `ROLLBACK`. `07` drops the old Assignment 4 objects, so run it last.
5. For P14 in `06`, remove the comment marks around the last block, run it, take the screenshot of the
   PLS-00302 error, and put the comment marks back.

## How the four packages depend on each other

```
reg_constants_pkg      (no dependencies, only constants)
      ^        ^        ^
      |        |        |
reg_util_pkg   |        |      uses the grade limits, step, status values
      ^        |        |
      |        |        |
registrar_pkg -+        |      uses reg_util_pkg and the constants
report_pkg  ------------+      uses reg_util_pkg and the constants
```

- `reg_util_pkg` depends on `reg_constants_pkg`.
- `registrar_pkg` depends on `reg_constants_pkg` and `reg_util_pkg` (`seats_left`, `student_name`,
  `round_score`, `letter_grade`).
- `report_pkg` depends on `reg_constants_pkg` and `reg_util_pkg` (`letter_grade`, `seats_left`,
  `student_name`, `format_rwf`).
- No package depends on `registrar_pkg` or `report_pkg`, and none depends on an old standalone object.

No fixed value from the rules table is typed in `reg_util_pkg`, `registrar_pkg` or `report_pkg`.
They all read it from `reg_constants_pkg`.

## Public and private elements

**Public** (in the specifications, because other programs need them):

| Package | Public elements |
|---------|-----------------|
| `reg_constants_pkg` | all the `c_` constants (grade limits, pass mark, score range and step, GPA divisor and maximum, restricted level and minimum GPA, tuition per credit, status values, five log actions) |
| `reg_util_pkg` | `letter_grade`, `round_score`, `student_name` (2 versions), `seats_left` (2 versions), `format_rwf` |
| `registrar_pkg` | `enroll_student` (2 versions), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` |
| `report_pkg` | `tuition_for_student`, `tuition_for_credits`, `student_transcript`, `course_report` |

**Private** (only in the body of `registrar_pkg`) and why:

| Private element | Why it is private |
|-----------------|-------------------|
| `can_enroll` | it is the eligibility check used by `enroll_student` only. If it were public, a caller could skip the logging and counters, and the rule order could be relied on from outside. The test P14 shows it can not be called from outside (PLS-00302). |
| `log_action` | only the package's own procedures may write to `REGISTRAR_LOG`, so every log row comes with a real change and a correct counter (R8). A public logger would let anyone write fake rows. |
| `g_enrolled`, `g_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updates` | the session counters. If they were public variables, any program could change them directly. They are only changed by the public procedures and `reset_session`. |
| `g_start_time` | set once by the initialization section, only printed by `print_session_summary`. Nobody else needs it. |
| `g_semester` | read once from `COURSES` by the initialization section and used in the enrollment message. It is an internal detail of the message. |

## Decisions I made

- **Pass mark** is not given as a number in the brief. I set `c_pass_mark` to 60, the lower bound of the lowest passing letter (D).
- **R7** is implemented as in the rule table: average of the graded scores / 25, rounded to 2 decimals,
  never above 4.00, and recalculated only when at least one course is graded.
- **`c_restricted_level`** ('5') and **`c_min_gpa_restricted`** (3.0) hold the R4 values, so the digit 5 and the 3.0
  are not typed in `registrar_pkg`.
- The enrollment message uses the semester read in the initialization section
  (for example `Enrolled: Jack Anderson in CS202 (Fall 2024)`).
- Package routines never call `COMMIT` or `ROLLBACK` (R9). Only the test script and the administrator script do.

## README question 1: why `reg_constants_pkg` has no body, and what to recompile if the tuition rate changes

A package body is only needed when the specification declares something that has code: a function,
a procedure, or a cursor. `reg_constants_pkg` only declares constants with their values, and a constant
gets its value in the specification itself, so there is nothing to write in a body. A body would be empty.

If the tuition rate changes next year, the value of `c_tuition_per_credit` is changed in the specification and
the specification is recompiled. Everything that uses `reg_constants_pkg` becomes invalid and must be
recompiled: `reg_util_pkg`, `registrar_pkg` and `report_pkg`. Oracle does this automatically the next time they are
used, or it can be done with `ALTER PACKAGE ... COMPILE`. Only `report_pkg` really reads the tuition rate, and
since Oracle 11g it tracks dependencies per element, so it can leave the others valid, but the safe answer is
that every package that references the constants package is a candidate for recompilation. Nothing else in
the code has to be edited, because the rate is typed in only one place.

## README question 2: when the initialization section runs

The initialization section (the `begin ... end` at the end of the `registrar_pkg` body) runs once per session,
the first time that session uses anything from the package (the first call of a procedure). It records the
start time, reads the semester and prints `registrar_pkg loaded for Fall 2024`.

- **Second call in the same session:** the section does not run again. The message is not printed again, the
  start time stays the same, and the counters keep the values they already had.
- **New session:** every session has its own copy of the package state, so the section runs again, the
  message is printed again, a new start time is recorded, and all the counters start at zero.

(Check this against your own output: the `loaded` line should appear once, at P1 in `06`.)

## README question 3: print_session_summary after the ROLLBACK

The counters are private package variables. They live in the memory of the session, and a `ROLLBACK` only
undoes changes to database tables. So after the ROLLBACK the counters keep their earlier values (Enrolled 1,
Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1) even though the enrollment, the log rows and
the score changes are gone from the database. Only `reset_session`, or a new session, sets them back to zero.
This is why the summary does not write anything to the database, and also why it can show numbers that no
longer match the tables after a rollback.

## README question 4: body change versus specification change

The objects that call a package depend on its **specification**, which is the interface: the names, the
parameters and the types of what is public. The body is only the implementation behind that interface. When the
body is changed, the specification stays the same, so the callers still see the same interface and do not need
to be recompiled; only the body is recompiled (for example with `ALTER PACKAGE registrar_pkg COMPILE BODY`).
When the specification is changed (a parameter added, a constant value changed, a routine renamed), the
interface that the callers were compiled against is different, so Oracle marks the dependent objects invalid
and they have to be recompiled.

One thing to remember: recompiling a body discards the package state (the counters) of the sessions that
had it loaded. Another session that was using it gets ORA-04068 on its next call.
