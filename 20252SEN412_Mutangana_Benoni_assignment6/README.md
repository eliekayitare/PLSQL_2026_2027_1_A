# Assignment 6 — Guarding the Registrar Data

Run scripts 01–07 in order with F5 in SQL Developer as LECTURER on XEPDB1. Use a fresh lab schema with Assignment 5 packages, including REG_CONSTANTS_PKG, and enrollment_seq installed. Do not run setup twice. Check SHOW ERRORS and USER_OBJECTS after compilation. The supplied installation guide confirms all omitted student columns are nullable or defaulted. The guide contains 50 students, 15 courses, 75 enrollments, 71 graded enrollments and 13 initial grade mismatches (calculated from the supplied seed SQL, not observed in Oracle). Expected baseline capacity and formatting counts are zero. Use service name XEPDB1, not SID XE.

## Design
Maintenance fires before the statement, then the two independent BEFORE INSERT row triggers validate/default and derive grade (their relative order is unspecified), then AFTER ROW audit, then AFTER STATEMENT capacity. A rejected statement rolls back its audit rows too. Student suspension cascades to enrollments. Maintenance is session-local, as required by the private package variable. The specified capacity trigger is not a complete concurrent capacity-control solution and does not cover course_id-only updates; production would need additional locking and validation.

## README questions
1. Querying ENROLLMENTS from its own row trigger during INSERT SELECT causes ORA-04091 because the table is mutating. An AFTER STATEMENT trigger sees the completed statement. To demonstrate on a disposable lab schema, temporarily add a SELECT COUNT(*) FROM enrollments into a local variable inside trg_enrollments_before_insert, run a multirow INSERT SELECT with valid fixture rows, capture the error, roll back and restore script 03. Do not leave the experimental trigger installed.
2. ALTER TRIGGER is DDL and implicitly commits pending work before execution and after successful execution. Keep it outside the rollback-based Go-Live test.
3. Active student, capacity and senior GPA checks in registrar_pkg.can_enroll are now also enforced by triggers. Keep them for friendly early rejection and logging; triggers remain the final protection. Keep existence and duplicate checks as well.

## Evidence to collect
Record the three baseline row counts, package tests, compilation statuses, mutating-table experiment, G1–G18 actual results, audit report and management output. Capture genuine screenshots and explain discrepancies. G1 repairs grades only within the test transaction; rollback restores the original baseline. Student and course fixtures are looked up by email and course code; the two explicitly specified existing enrollment IDs are retained. The new enrollment ID is looked up by SQL. Sequence increments are not rolled back. No Oracle execution has been performed here.
