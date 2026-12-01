# Assignment 5: Registrar Module 2.0

**Student:** Kelly Tuyisenge  
**Student ID:** 28417  
**Course:** INSY 8311 — Database Development with PL/SQL  
**Institution:** Adventist University of Central Africa (AUCA)  
**Git branch:** `28417_kelly_tuyisenge_assignment5`

## Overview

For this assignment, I reorganized the separate functions and procedures from Assignment 4 into four PL/SQL packages. Each package has a clear purpose, and code that should only be used internally is kept private.

The packages also keep counters for the current database session. I completed the work in the `XEPDB1` database while connected as the `lecturer` user, using the same tables as Assignment 4.

## SQL files

Run the files below in numerical order.

| File | Purpose |
| --- | --- |
| `01_setup_baseline.sql` | Checks that `registrar_log` and `registrar_log_seq` exist. They already existed, so I kept them. It also records the baseline tuition and grade queries. |
| `02_reg_constants_pkg.sql` | Defines constants, custom exceptions, and `PRAGMA EXCEPTION_INIT`. This file contains the package specification only. |
| `03_reg_util_pkg.sql` | Provides read-only functions for eligibility, available seats, letter grades, GPA, and lookups. |
| `04_registrar_pkg.sql` | Handles enrollment, course drops, scores, GPA updates, graduation, and session counters. |
| `05_report_pkg.sql` | Creates tuition totals, student transcripts, and course reports. |
| `06_integration_test.sql` | Runs tests P1 through P15 and finishes with a `ROLLBACK`. |
| `07_package_management.sql` | Checks dependencies, recompiles a package body, and removes the old Assignment 4 routines. |

## Package structure

### `reg_constants_pkg`

This package contains the public constants and exceptions, including:

- Tuition rate
- Credit limits
- Course-level limits
- `c_level_500_min`
- Custom exceptions

It has only a specification because it does not need a package body.

### `reg_util_pkg`

The public functions are:

- `is_student_eligible`
- `has_seats_available`
- `get_letter_grade`
- `calculate_gpa`
- Overloaded lookup functions

A few helper functions are private. The package only reads data; it does not update or insert records.

### `registrar_pkg`

The public procedures and functions are:

- `enroll_student`
- `drop_course`
- `record_score`
- `recalculate_gpa`
- `graduate_student`
- `print_session_summary`
- `reset_session`

The private members include:

- `can_enroll`
- `log_action`
- Session counters such as `g_enroll_count`, `g_reject_count`, `g_score_count`, `g_score_reject_count`, and `g_gpa_updates`

Keeping `can_enroll` and `log_action` private prevents code outside the package from bypassing enrollment checks or creating its own log entries.

### `report_pkg`

The public functions are:

- `tuition_for_student`
- `student_transcript`
- `course_report`

It also has private helper functions. This package reads data only.

## How the packages depend on one another

- `reg_constants_pkg` does not depend on another package.
- `reg_util_pkg` uses `reg_constants_pkg`.
- `registrar_pkg` uses `reg_constants_pkg` and `reg_util_pkg`.
- `report_pkg` uses `reg_constants_pkg` and `reg_util_pkg`.

This creates a simple structure: packages below provide basic constants and helpers, while packages above perform transactions or generate reports.

## Public and private parts

The package specification shows what external code is allowed to call. Items that appear in the specification are public. Items that appear only in the package body are private.

For example, `can_enroll` is private to `registrar_pkg`. Only `enroll_student` uses it. If someone tries to call it directly, Oracle returns `PLS-00302` because it is not a known public package member.

The session counters are also private. External code cannot change them directly. It can view or clear them only through `print_session_summary` and `reset_session`.

## Results that differed from the brief

Most tests matched the expected brief. P7, P10, P11, and P15 differed because the data in my database was not exactly the same.

- **P7:** The result was 15 seats for both overloads, while the brief expected 14. Course 103 had 15 empty seats in my database.
- **P10:** Student 1010's GPA increased from 2.80 to 3.50, while the brief expected 3.05. Student 1010 currently has only one enrollment in the data used for the test.
- **P11:** At RWF 150,000 per credit, student 1001 paid RWF 2,100,000 for 14 credits. Student 1010 paid RWF 450,000 for 3 credits. The brief listed only RWF 1,500,000 for student 1010, but that does not match the 3-credit value in my data.
- **P15:** After the final `ROLLBACK`, the database still had 70 enrollments and 0 log rows. Student 1049 was Active again, and course 115 returned to `max_students = 35`.

The 70 enrollments in my database are important here. The brief referred to 75, but the test used the actual records in my database.

## Problems and lessons

### Missing graduate-course constant

While reviewing the code for graduate courses, I noticed that `c_level_500_min` was missing from `reg_constants_pkg`. I added it to the specification and recompiled the package.

This showed me that changing a package specification can affect every package that depends on it. I therefore checked the dependency status and compiled invalid objects again.

### Recompiling only the body

I ran:

```sql
ALTER PACKAGE registrar_pkg COMPILE BODY;
```

Afterward, `report_pkg` remained `VALID`. This is possible because other packages depend on the `registrar_pkg` specification, not on the implementation in its body. Recompiling the body is therefore safer when only the package logic changes.

### `ROLLBACK` and package variables

A `ROLLBACK` restores table changes, but it does not reset PL/SQL package variables.

In P15, the tables returned to their original state after the rollback: 70 enrollments remained, no test records remained in `registrar_log`, and student and course records were restored. However, the session counters were not reset.

Only `reset_session` cleared those counters in P13. They would also disappear when the database session ended.

## Frequently asked questions

### Why use four packages instead of one large package?

Each package has a separate responsibility:

- Constants change rarely.
- Utility functions are shared by transactions and reports.
- Registrar procedures update data and need careful validation.
- Reports read data and may change more often.

Putting all of this into one package would create more dependencies. A small change to a report could require recompiling the entire package.

### Why is `can_enroll` only in the package body?

It is an internal enrollment-checking helper. If another program could call it directly, it might perform a check and then take some other action without the normal enrollment process.

Keeping it private ensures that callers must use `enroll_student`, where the check and enrollment logic are controlled together.

### What happens to package variables after a rollback?

Nothing happens to them during a rollback. `ROLLBACK` affects database table changes, not variables stored in a package session.

The package counters remained in memory even though P15 rolled back all test table changes. They stayed until `reset_session` was called or the session ended.

### What happens when a package is recompiled?

If only the package body is recompiled, dependent objects usually remain valid because they depend on the package specification.

If the package specification is changed or recompiled, packages and objects that use it may become invalid. They must then be recompiled before they can be used normally.
