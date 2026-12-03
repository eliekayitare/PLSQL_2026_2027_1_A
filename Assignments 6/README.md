PL/SQL ASSIGNMENT 6: GUARDING THE REGISTRAR DATA – TRIGGERS
**Student Name:** Murisa Francine

This project adds database triggers and a support package so that validation, auditing, cascades, capacity limits, and maintenance mode are enforced automatically on every INSERT, UPDATE, and DELETE.

## 2. Project Organization

The project is organized inside the Assignment6 folder with the following files:

* `01_setup_and_baseline.sql`
* `02_trg_support_pkg.sql`
* `03_validation_triggers.sql`
* `04_audit_cascade_triggers.sql`
* `05_report_pkg_audit.sql`
* `06_go_live_test.sql`
* `07_trigger_management.sql`

## 3. Business Rules (R1–R11)

1. **R1 (-20100):** Student names are trimmed and formatted with INITCAP, emails are stored in lowercase with proper formatting, and status must be Active, Inactive, Suspended, or Graduated (defaulting to Active).
2. **R2:** New enrollments default to today's date and Active status when not provided.
3. **R3 (-20102):** Only students with Active status may be enrolled.
4. **R4 (-20103):** Active enrollments in a course may never exceed max_students.
5. **R5 (-20104):** Scores must be between 0 and 100, rounded to the nearest 0.5, with the letter grade derived automatically (NULL when score is NULL).
6. **R6 (-20105):** A letter grade cannot be updated directly without changing the score.
7. **R7:** Every INSERT, UPDATE, and DELETE on ENROLLMENTS is logged in ENROLLMENT_AUDIT.
8. **R8:** When a student changes from Active to another status, their Active enrollments automatically become Dropped.
9. **R9 (-20106 / -20107):** Courses with enrollments cannot be deleted, and `max_students` cannot be reduced below current Active enrollments.
10. **R10 (-20108):** No INSERT, UPDATE, or DELETE on ENROLLMENTS is permitted while maintenance mode is enabled.
11. **R11 (-20109):** Enrolling in a 500-level course requires a GPA of at least 3.0.

## 4. Testing

The triggers were tested with plain SQL statements in `06_go_live_test.sql` (G1–G18) and `07_trigger_management.sql`:

* Cleaning existing score/grade mismatches and student name/email formatting.
* Rejecting invalid emails, invalid statuses, inactive students, low GPAs on 500-level courses, over-capacity inserts, invalid scores, direct grade edits, deleting courses in use, lowering capacity below active count, and edits during maintenance mode.
* Verifying status cascade from `STUDENTS` to `ENROLLMENTS` and verifying `ENROLLMENT_AUDIT` counts and `report_pkg.audit_report` output.
* Confirming `ROLLBACK` restores `ENROLLMENTS`, `STUDENTS`, `COURSES`, and `ENROLLMENT_AUDIT` to their original state, and testing DISABLE / ENABLE in `07_trigger_management.sql`.

## 5. Lessons Learned & Challenges Faced

During this project, I learned how BEFORE and AFTER triggers work at both the row and statement levels, how `:NEW` and `:OLD` values behave across `INSERT`, `UPDATE`, and `DELETE`, and how to avoid the `ORA-04091` mutating-table error. The project successfully demonstrates how database triggers and a support package close the gap left by application-level procedures alone, ensuring automated enforcement of formatting, grade accuracy, capacity limits, cascading status updates, maintenance locks, and full audit logging.

## 6. Conclusion

Adding database triggers supported by `trg_support_pkg` closes the gap left by application-level procedures alone. Whether changes come through `registrar_pkg` or direct SQL statements, the database now enforces formatting, grade accuracy, capacity limits, cascading status updates, maintenance locks, and full audit logging automatically.
