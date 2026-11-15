# Assignment 4: The AUCA Registrar Module

**Course:** INSY 8311 – Database Development with PL/SQL
**Student:** Uwingeli Romeo
**Student ID:** 28418
**Database:** Oracle
**Schema:** project

## 1. Overview

An Oracle PL/SQL registrar module built on the existing `students`, `courses` and `enrollments` tables. It validates enrollments, records and grades exam scores, recalculates GPAs, produces course reports and logs important actions in a `registrar_log` table.

## 2. Files

| File | Description |
|---|---|
| `setup_and_baseline.sql` | Creates `registrar_log` and `registrar_log_seq`; runs three baseline queries (course capacity, GPA mismatch, ungraded enrollments) |
| `functions.sql` | Five functions: `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll` |
| `procedures.sql` | Five procedures: `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa` |
| `batch_and_reports.sql` | Two procedures: `pr_recalculate_all_gpas` (batch) and `pr_course_report` (report) |
| `registration_day_test.sql` | Integration test T1–T11, ending with a rollback |
| `28418_uwingeli_romeo_assignment4.pdf` | Report with test evidence |

## 3. Requirements

- Oracle Database and Oracle SQL Developer
- The provided `students`, `courses` and `enrollments` tables and the `enrollment_seq` sequence
- Privileges to create tables, sequences, functions and procedures

## 4. How to run

Connect to the `project` schema and run the scripts in this order with **F5 (Run Script)**:

1. `setup_and_baseline.sql` (run once; it creates the log table and sequence, so it fails if they already exist)
2. `functions.sql`
3. `procedures.sql`
4. `batch_and_reports.sql`
5. `registration_day_test.sql`

## 5. Business rules implemented

**Enrollment (`fn_can_enroll`, `pr_enroll_student`).** Checks are applied in this order, and the first failure is returned: student exists, student is Active, course exists, not already enrolled in the course (any status), seats available, and GPA of at least 3.0 for 500-level courses. Every attempt is logged as `ENROLL` or `ENROLL_REJECTED`.

**Scores (`pr_record_score`, `pr_round_score`).** A score must be between 0 and 100. Valid scores are rounded to the nearest 0.5 and converted to a letter grade (A ≥ 90, B ≥ 80, C ≥ 70, D ≥ 60, otherwise F). Results are logged as `SCORE` or `SCORE_REJECTED`.

**GPA (`pr_recalculate_gpa`).** GPA = average graded score / 25, rounded to 2 decimals and capped at 4.00. The student record is updated and a `GPA_UPDATE` entry is logged only when the value changes.

**Batch (`pr_recalculate_all_gpas`).** Uses a cursor loop over students with at least `p_min_graded` graded enrollments (default 1), calls `pr_recalculate_gpa` for each, and returns how many GPAs changed and how many did not.

**Course report (`pr_course_report`).** Uses nested cursors. For each course (optionally filtered by department) it prints the course code and name, department, active enrollments out of capacity, the number of graded records and a count per grade (including ungraded). It ends with the total number of courses and graded records.

## 6. Testing

`registration_day_test.sql` runs eleven scenarios:

| Test | Scenario |
|---|---|
| T1 | Successful enrollment |
| T2 | Duplicate enrollment |
| T3 | GPA too low for a 500-level course |
| T4 | Inactive student |
| T5 | Course full |
| T6 | Student not found |
| T7 | Course not found |
| T8–T9 | Valid scores |
| T10 | Score above 100 |
| T11 | Enrollment not found |

It then recalculates a GPA, prints the new log counts by action and rolls back all changes. The enrollment and log counts before and after the rollback are shown in the report.

T3 and T5 select their test data from the database at run time, so each prints a "skipped" message if the current data has no suitable case.

## 7. Transaction management

The procedures contain no `COMMIT` or `ROLLBACK`; the calling script controls the transaction.

## 8. Known limitations

- The duplicate-enrollment check counts any existing enrollment, including dropped ones.
- The baseline setup script is not re-runnable without dropping `registrar_log` and `registrar_log_seq` first.