# Guarding the Registrar Data - Triggers (INSY 8311, Assignment 6)

**Author:** Irakoze Nicole Promesse | **ID:** 29185
**Branch:** 29185_Irakoze_Nicole_Promesse_assignment6
**Database:** Oracle XEPDB1, user `lecturer`

> Status: Phases 0 and 1 done. Phases 2-5 will be added as the project progresses.

The Registrar Module of Assignments 4 and 5 only protects the data when people use it. This project moves
the rules into the database with triggers, so they hold even when someone changes `ENROLLMENTS` or
`STUDENTS` with plain SQL. The triggers use `reg_util_pkg` and `report_pkg` from Assignment 5 and a new package,
`trg_support_pkg`.

---

## Phase 0 - Setup and SQL Baseline

**Script:** `01_setup_and_baseline.sql`

### 0.1 The audit table

The script creates `ENROLLMENT_AUDIT` and the sequence `ENROLLMENT_AUDIT_SEQ`. Every INSERT, UPDATE and DELETE on
`ENROLLMENTS` will write one row here (rule R7, Phase 3).

| Column | Type | Note |
|---|---|---|
| `audit_id` | `NUMBER` | Primary key, filled from `ENROLLMENT_AUDIT_SEQ` |
| `enrollment_id`, `student_id`, `course_id` | `NUMBER` | Same type as in `ENROLLMENTS` |
| `action` | `CHAR(1)` | `NOT NULL`, only `'I'`, `'U'` or `'D'` (check constraint) |
| `old_status`, `new_status` | `VARCHAR2(20)` | Same type as `ENROLLMENTS.status` |
| `old_score`, `new_score` | `NUMBER(5,2)` | Same type as `ENROLLMENTS.score` |
| `old_grade`, `new_grade` | `VARCHAR2(2)` | Same type as `ENROLLMENTS.grade` |
| `changed_by` | `VARCHAR2(30)` | Default `USER` |
| `changed_at` | `TIMESTAMP` | Default `SYSTIMESTAMP` |

**Design decisions**
- The types of the copied columns are read from `USER_TAB_COLUMNS` by a small local function, so the audit
  columns always match `ENROLLMENTS` and no type is typed by hand.
- The script checks `USER_TABLES` and `USER_SEQUENCES` first and creates each object only if it is missing,
  so it can be run twice without an error.
- The audit table has no foreign keys. The audit row of a deleted enrollment (action `D`) has to stay in the
  table after the enrollment, and possibly its student or course, is gone.
- The sequence uses `NOCACHE`, so the audit numbers follow the order of the changes without gaps from the cache.

### 0.2 SQL baseline

Three plain SQL queries, run before any trigger exists. They are run again at the end of the project in
`07_trigger_management.sql`.

| Query | Rows returned | Result |
|---|---|---|
| 0.2a Grade mismatches | **13** | 13 graded enrollments store a grade that is not the one given by rule R5 |
| 0.2b Capacity check | **0** | No course has more Active enrollments than `max_students` (an empty result is a valid answer) |
| 0.2c Formatting check | **0** | Every e-mail is in lower case and every name is in proper case |

- **0.2a** calculates the correct grade with a `CASE` expression from the score and shows the enrollments where it differs from
  the stored grade. In all 13 rows the stored grade is one letter higher than the correct grade (for example score 88
  with grade A instead of B, score 78.5 with grade B instead of C). The enrollments are 2, 14, 16, 24, 31, 35, 43, 47, 53,
  62, 68, 69 and 73.
- **0.2b** uses `GROUP BY` and `HAVING` on the Active enrollments of each course.
- **0.2c** compares the e-mail with `LOWER` and the names with `INITCAP`.

Only the grades are dirty. Test G1 of the Go-Live test (`UPDATE enrollments SET score = score`) will make the score trigger recalculate every
grade, and the 0.2a query must then return 0 rows.

**Data note.** My database holds **70 enrollments, 50 students and 15 courses**. The Go-Live test table of the assignment is written for
75 enrollments, so the tests that count rows (G1, G17 and G18) will show different numbers on my database. Each difference is explained
in the Phase 5 report, and the rules themselves are tested in the same way.

---

## Phase 1 - trg_support_pkg

**Script:** `02_trg_support_pkg.sql`

`trg_support_pkg` keeps the error codes, the error messages and the maintenance-mode flag in one place. Every trigger will raise its
errors through it, so all messages have the same format and no trigger types an error number.

| Element | Public / private | Purpose |
|---|---|---|
| `c_err_invalid_student` (-20101), `c_err_student_not_active` (-20102), `c_err_course_full` (-20103), `c_err_invalid_score` (-20104), `c_err_grade_change` (-20105), `c_err_course_in_use` (-20106), `c_err_capacity_too_low` (-20107), `c_err_maintenance_mode` (-20108), `c_err_gpa_too_low` (-20109) | Public | One `PLS_INTEGER` constant per rule error |
| `raise_error(p_code, p_detail DEFAULT NULL)` | Public | Calls `RAISE_APPLICATION_ERROR` with the standard text of the code, followed by `: ` and the detail |
| `set_maintenance_mode(p_on BOOLEAN)` | Public | The only way to switch maintenance mode on or off (rule R10) |
| `is_maintenance_mode` | Public | Returns `TRUE` while the mode is on; used by the statement trigger of Phase 3 |
| `error_text(p_code)` | Private | Returns the standard text of each code |
| `v_maintenance` | Private | The flag, initialised to `FALSE` |

**Design decisions**
- `error_text` is private because only `raise_error` needs it, and the texts of all errors must stay in one place.
- The flag is a private variable of the body, so nobody can set it directly. Changing it always goes through `set_maintenance_mode`, which treats a `NULL` as `FALSE`.
- Oracle puts `ORA-20103: ` in front of the message, so `raise_error(c_err_course_full, 'CS202 has 25 of 25 seats taken')` gives
  `ORA-20103: Course is full: CS202 has 25 of 25 seats taken`.
- The package has no `COMMIT` or `ROLLBACK` and uses no table, so a trigger can call it safely.
- The flag lives in the memory of the session, like the counters of `registrar_pkg` in Assignment 5. Switching it on in one session does not affect the other sessions.

**Dependencies:** `trg_support_pkg` uses no other package. The triggers of Phases 2 and 3 use it.

**Test results**
- The specification and the body compiled with `No errors.` and both are `VALID`.
- `raise_error` was called with two codes, each in its own inner block: `c_err_course_full` gave `SQLCODE -20103 - PASS` with the message
  `ORA-20103: Course is full: CS202 has 25 of 25 seats taken`, and `c_err_invalid_score` gave `SQLCODE -20104 - PASS` with the message `ORA-20104: Invalid score`.
- The maintenance flag was `OFF` at the start, `ON` after `set_maintenance_mode(TRUE)` and `OFF` after `set_maintenance_mode(FALSE)`.
- The query that calls `reg_util_pkg.letter_grade` and `round_score` ran without an error. Its result row is wider than the screenshot, so its values are not visible
  there; both functions were tested in Assignment 5 and the triggers will use them in Phase 2.

---

## Lessons learned
- Reading the column types from the data dictionary keeps the audit table in step with the table it audits.
- Measuring the data before writing any trigger shows what the triggers have to fix: here only the grades are wrong, while the formatting and capacity are already clean.
- A package variable is the right place for a flag that only a procedure may change: because it is private, no other code can bypass `set_maintenance_mode`.
- Keeping every error text and code in one package gives all triggers the same message format, and the tests can compare `SQLCODE` with a constant instead of a number.

## Challenges faced
- The grade mismatch list is longer than one screen, so the screenshot shows its end; the 13 enrollments are listed in the text.
- The result row of the `reg_util_pkg` check in Phase 1 is very wide, so the Script Output window shows only its column headers.