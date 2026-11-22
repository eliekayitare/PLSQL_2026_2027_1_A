Assignment 5 - README
Name: Cyomoro Kenny Ruzigana Student ID: 29323 Branch: 29323_cyomoro_kenny_ruzigana_assignment5 Database: Oracle XE 21c (Docker), schema LECTURER, service XEPDB1

What this assignment covers
Registrar Module 2.0 as four packages, plus a test script and a management script:

Phase 0 — Log table guard and three SQL baseline queries (tuition, grade distribution, current objects).

Phase 1 — reg_constants_pkg: every fixed value (grade boundaries, GPA formula, tuition rate, status names, log actions) defined once, spec only.

Phase 2 — reg_util_pkg: shared functions letter_grade, round_score, student_name (×2), seats_left (×2), format_rwf.

Phase 3 — registrar_pkg: enroll_student (by ID and by code), record_score, recalculate_gpa, print_session_summary, reset_session. Private can_enroll and log_action.

Phase 4 — report_pkg: tuition_for_student, tuition_for_credits, student_transcript, course_report.

Phase 5 — 06_integration_test.sql (P1–P15 in one rolled-back transaction) and 07_package_management.sql (list, recompile, drop old standalone objects).

How to run
Run in this order on a fresh DB:

text
@01_setup_and_baseline.sql
@02_reg_constants_pkg.sql
@03_reg_util_pkg.sql
@04_registrar_pkg.sql
@05_report_pkg.sql
@06_integration_test.sql
@07_package_management.sql
How the packages depend on each other
text
reg_constants_pkg
      ▲
      │
reg_util_pkg ──► registrar_pkg
      │
      └────────► report_pkg
reg_constants_pkg is used by everyone. It has no body.

reg_util_pkg is used by registrar_pkg and report_pkg.

registrar_pkg and report_pkg do not call each other.

Public vs private
Package	Public	Private
reg_constants_pkg	all c_* constants	—
reg_util_pkg	letter_grade, round_score, student_name (×2), seats_left (×2), format_rwf	—
registrar_pkg	enroll_student (×2), record_score, recalculate_gpa, print_session_summary, reset_session	can_enroll, log_action, and the 5 counters + g_session_start + g_semester
report_pkg	tuition_for_student, tuition_for_credits, student_transcript, course_report	—
Why private:

can_enroll is only used by enroll_student. If staff could call it, they could bypass the counters and the log.

log_action is only used by the public procedures. If it were public, the log could be written without updating the counters.

The counters and session variables only make sense inside the package.

Test P14 proves can_enroll is hidden: calling it from outside gives PLS-00302.

Overloading
student_name(NUMBER) vs student_name(VARCHAR2, VARCHAR2).
seats_left(NUMBER) vs seats_left(VARCHAR2).

Oracle picks the right one by number and datatype of parameters, not by name. Two versions both taking one NUMBER would be illegal (PLS-00307) because the signatures would be the same.

How I tested my code
For each phase I ran the script in SQL Developer, read the output, and checked a few rows by hand. Below is what I did for each phase.

Phase 0
I ran 01_setup_and_baseline.sql on a fresh DB, saw REGISTRAR_LOG created. and REGISTRAR_LOG_SEQ created., then ran it again and saw already exists - kept.. I kept the three baseline outputs (tuition, grade distribution, objects) next to the screenshots.

Phase 1
I compiled 02_reg_constants_pkg.sql and then ran SELECT reg_constants_pkg.c_tuition_per_credit FROM dual; to make sure the constant is reachable from SQL. It returned 150000.

Phase 2
I ran one SELECT that calls every function on real rows (students and courses) to prove they are usable inside SQL, as the assignment requires. I also ran student_name(1010) and student_name('elie','kayitare') side by side to prove the overload picks the right version.

Phase 3
I opened a new SQL*Plus session and saw registrar_pkg loaded for <semester> — that is the initialization. I called it a second time in the same session and the message did not appear again; the counters kept their values. Then I opened a new session and the message appeared again with counters at 0.

Phase 4
I ran report_pkg.tuition_for_student for students 1001–1010 and compared with the Phase 0 tuition baseline. They matched for all ten students. I ran course_report('Computer Science') and compared with the Phase 0 grade distribution query. They matched for every CS course.

Phase 5
I ran 06_integration_test.sql. Each test P1–P13 printed its message, P14 printed PLS-00302 when I uncommented it, and P15 showed 75 enrollments and no test rows in REGISTRAR_LOG. I then ran 07_package_management.sql and saw the four packages VALID, ALTER PACKAGE registrar_pkg COMPILE BODY kept the spec VALID, and the old standalone objects were dropped one by one.

Problems I ran into and how I fixed them
Phase 0 — ORA-00955 when running the script twice.
CREATE TABLE REGISTRAR_LOG failed on the second run. I wrapped it in a SELECT COUNT(*) FROM USER_TABLES WHERE table_name = 'REGISTRAR_LOG' guard and only ran EXECUTE IMMEDIATE when it was missing. Same trick for REGISTRAR_LOG_SEQ with USER_SEQUENCES.

Phase 3 — P6 (XX999) did not increment Rejected.
The course-code overload looked up the course, got NO_DATA_FOUND, and returned without logging. But the ID overload (which logs) is never reached when the course does not exist. I added log_action and g_rejected + 1 inside the code overload's exception handler, then the P12 summary matched.

Phase 3 — g_enrolled was not resetting after ROLLBACK.
At first I expected the counters to go back to 0 after the test's ROLLBACK. They did not. I realised the counters are package variables, not rows, so ROLLBACK has no effect on them. reset_session is what sets them to 0. This is what README Question 3 is about.

Phase 3 — PLS-00302 on P14.
That one is on purpose. I uncommented registrar_pkg.can_enroll(1010, 103) in the test, ran it, captured the PLS-00302: component 'CAN_ENROLL' must be declared, then commented the line out again so the rest of the test runs. The error is the proof the routine is private.

Phase 4 — hardcoded 150000 inside report_pkg.
I had typed the tuition rate directly in tuition_for_credits on the first draft. The assignment says no rule value may appear outside reg_constants_pkg. I replaced it with reg_constants_pkg.c_tuition_per_credit and then grepped all four package bodies for 150000, 3.0, 25, 90, 80, 70, 60, 0.5, and 'Active'. Nothing was left outside reg_constants_pkg.

R9 — no COMMIT/ROLLBACK in any package.
I grepped all four package bodies for COMMIT and ROLLBACK. The only transaction boundary is in 06_integration_test.sql, as the assignment requires.

What I learned
Package variables belong to the session. ROLLBACK clears the database but not the counters, so the summary has to be reset with a procedure, not a transaction.

Constants get inlined into the compiled code of every package that uses them. Changing one constant still forces those packages to be recompiled — but not the ones that do not use it.

Overloading is decided by parameter datatypes and count, not by parameter names. Two single-NUMBER versions of the same name are illegal.

Keeping can_enroll and log_action private is a real safety feature: it stops staff from bypassing the counters or the log.

ROLLBACK is not "reset the module". The database and the module are two different things and both have to be reset separately.
