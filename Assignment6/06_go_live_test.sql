-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 6 (Project): Guarding the Registrar Data - Triggers
-- Phase 5 : Go-Live test (10 pts)
-- Script  : 06_go_live_test.sql
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- The tests use plain SQL (INSERT, UPDATE, DELETE), NOT the
-- registrar_pkg procedures: the point is to prove that the rules
-- hold even when someone bypasses the module.
-- All the tests run in ONE transaction, in one outer block. Each test
-- is an inner block. report_pkg.audit_report is called before the end,
-- then ROLLBACK, and the last test (G18) proves the data is back.
-- The outer block is the calling program, so the ROLLBACK is allowed
-- here (no trigger and no procedure called by a trigger has one).
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

DECLARE
 -- values saved at the start, to prove the rollback in G18
 v_start TIMESTAMP := SYSTIMESTAMP;
 v_enroll_start NUMBER;
 v_student_start NUMBER;
 v_seats_start courses.max_students%TYPE;

 -- ids found with SQL
 v_new_student students.student_id%TYPE;
 v_g5_id enrollments.enrollment_id%TYPE;

 -- work variables
 v_rows           NUMBER;
 v_expected NUMBER;
 v_mismatch NUMBER;
 v_count NUMBER;
 v_code NUMBER;
 v_msg VARCHAR2(400);

 v_first_name students.first_name%TYPE;
 v_last_name students.last_name%TYPE;
 v_email students.email%TYPE;
 v_status students.status%TYPE;
 v_date DATE;
 v_enr_status enrollments.status%TYPE;
 v_score enrollments.score%TYPE;
 v_grade enrollments.grade%TYPE;

 v_pass NUMBER := 0;
v_fail NUMBER := 0;

 -- first line of an error message (SQLERRM has the whole stack)
 FUNCTION first_line (p_text IN VARCHAR2) RETURN VARCHAR2 IS
 BEGIN
 RETURN SUBSTR(p_text, 1, INSTR(p_text || CHR(10), CHR(10)) - 1);
 END first_line;

 -- prints PASS or FAIL for one test
 PROCEDURE report_test (p_test IN VARCHAR2, p_ok IN BOOLEAN, p_msg IN VARCHAR2) IS
 BEGIN
 IF p_ok THEN
 v_pass := v_pass + 1;
 DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 4) || '| PASS | ' || p_msg);
 ELSE
 v_fail := v_fail + 1;
 DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 4) || '| FAIL | ' || p_msg);
 END IF;
 END report_test;
BEGIN
 SELECT COUNT(*) INTO v_enroll_start  FROM enrollments;
 SELECT COUNT(*) INTO v_student_start FROM students;
 SELECT max_students INTO v_seats_start FROM courses WHERE course_id = 115;

 DBMS_OUTPUT.PUT_LINE('=========== GO-LIVE TEST ===========');

 -- --------------------------------------------------------
 -- G1 (R5): UPDATE enrollments SET score = score  -> all the grades
 -- are corrected, the grade-mismatch query gives 0 rows
 -- --------------------------------------------------------
 BEGIN
 SELECT COUNT(*) INTO v_expected FROM enrollments WHERE score IS NOT NULL;

 UPDATE enrollments SET score = score WHERE score IS NOT NULL;
 v_rows := SQL%ROWCOUNT;

 SELECT COUNT(*)
 INTO v_mismatch
 FROM enrollments e
 WHERE e.score IS NOT NULL
 AND (e.grade IS NULL
 OR e.grade <> CASE
 WHEN e.score >= 90 THEN 'A'
 WHEN e.score >= 80 THEN 'B'
 WHEN e.score >= 70 THEN 'C'
 WHEN e.score >= 60 THEN 'D'
 ELSE 'F'
 END);

 report_test('G1', v_rows = v_expected AND v_mismatch = 0,
 v_rows || ' rows updated; grade mismatches now ' || v_mismatch);
 EXCEPTION
 WHEN OTHERS THEN
 report_test('G1', FALSE, first_line(SQLERRM));
 END;

 -- --------------------------------------------------------
 -- G2 (R1): messy student -> clean student, status Active
 -- --------------------------------------------------------
 BEGIN
 SELECT MAX(student_id) + 1 INTO v_new_student FROM students;

 INSERT INTO students (student_id, first_name, last_name, email)
 VALUES (v_new_student, ' jane ', ' DOE', 'Jane.Doe@Email.com');

 SELECT first_name, last_name, email, status
 INTO v_first_name, v_last_name, v_email, v_status
 FROM students
 WHERE student_id = v_new_student;

 report_test('G2', v_first_name = 'Jane' AND v_last_name = 'Doe'
 AND v_email = 'jane.doe@email.com' AND v_status = 'Active',
 'stored as ' || v_first_name || ' / ' || v_last_name || ' / '
 || v_email || ' / ' || v_status);
 EXCEPTION
 WHEN OTHERS THEN
 report_test('G2', FALSE, first_line(SQLERRM));
 END;

 -- --------------------------------------------------------
 -- G3 (R1): e-mail without '@' -> -20101
 -- --------------------------------------------------------
 BEGIN
 SELECT MAX(student_id) + 1 INTO v_new_student FROM students;

 INSERT INTO students (student_id, first_name, last_name, email)
 VALUES (v_new_student, 'Jane', 'Doe', 'jane.doe-at-email');

 report_test('G3', FALSE, 'the insert was accepted');
 EXCEPTION
 WHEN OTHERS THEN
 IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
 report_test('G3', TRUE, first_line(SQLERRM));
 ELSE
 report_test('G3', FALSE, first_line(SQLERRM));
 END IF;
 END;

 -- --------------------------------------------------------
 -- G4 (R1): status 'Expelled' -> -20101
 -- --------------------------------------------------------
 BEGIN
 UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
 report_test('G4', FALSE, 'the update was accepted');
 EXCEPTION
 WHEN OTHERS THEN
 IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
 report_test('G4', TRUE, first_line(SQLERRM));
 ELSE
 report_test('G4', FALSE, first_line(SQLERRM));
 END IF;
 END;

 -- --------------------------------------------------------
 -- G5 (R2): enrollment without date and status -> today / Active.
 -- The id of the new enrollment is kept for G12.
 -- --------------------------------------------------------
 BEGIN
 INSERT INTO enrollments (enrollment_id, student_id, course_id)
 VALUES (enrollment_seq.NEXTVAL, 1010, 103)
 RETURNING enrollment_id INTO v_g5_id;

 SELECT enrollment_date, status
 INTO v_date, v_enr_status
 FROM enrollments
 WHERE enrollment_id = v_g5_id;

 report_test('G5', TRUNC(v_date) = TRUNC(SYSDATE) AND v_enr_status = 'Active',
 'enrollment ' || v_g5_id || ' inserted, date '
 || TO_CHAR(v_date, 'YYYY-MM-DD') || ', status ' || v_enr_status);
 EXCEPTION
 WHEN OTHERS THEN
 report_test('G5', FALSE, first_line(SQLERRM));
 END;

 -- --------------------------------------------------------
 -- G6 (R11): student 1016 (GPA 2.7) in 500-level course 110 -> -20109
 -- --------------------------------------------------------
 BEGIN
 INSERT INTO enrollments (enrollment_id, student_id, course_id)
 VALUES (enrollment_seq.NEXTVAL, 1016, 110);
 report_test('G6', FALSE, 'the insert was accepted');
 EXCEPTION
 WHEN OTHERS THEN
 IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
 report_test('G6', TRUE, first_line(SQLERRM));
 ELSE
 report_test('G6', FALSE, first_line(SQLERRM));
 END IF;
 END;

 -- --------------------------------------------------------
 -- G7 (R8): student 1049 becomes Suspended -> his Active enrollment
 -- is set to Dropped by the cascade trigger
 -- --------------------------------------------------------
 BEGIN
 SELECT COUNT(*) INTO v_expected
 FROM enrollments
 WHERE student_id = 1049 AND status = 'Active';

 UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

 SELECT COUNT(*) INTO v_count
 FROM enrollments
 WHERE student_id = 1049 AND status = 'Active';

 report_test('G7', v_expected = 1 AND v_count = 0,
 v_expected - v_count || ' enrollment(s) set to Dropped');
 EXCEPTION
 WHEN OTHERS THEN
 report_test('G7', FALSE, first_line(SQLERRM));
 END;

 -- --------------------------------------------------------
 -- G8 (R3): the same student, now Suspended, cannot enroll -> -20102
 -- --------------------------------------------------------
 BEGIN
 INSERT INTO enrollments (enrollment_id, student_id, course_id)
 VALUES (enrollment_seq.NEXTVAL, 1049, 105);
 report_test('G8', FALSE, 'the insert was accepted');
 EXCEPTION
 WHEN OTHERS THEN
 IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
 report_test('G8', TRUE, first_line(SQLERRM));
 ELSE
 report_test('G8', FALSE, first_line(SQLERRM));
 END IF;
 END;

 -- --------------------------------------------------------
 -- G9 (R9): course 115 limited to 3 seats = its 3 Active enrollments
 -- -> allowed
 -- --------------------------------------------------------
 BEGIN
UPDATE courses SET max_students = 3 WHERE course_id = 115;

 SELECT COUNT(*) INTO v_count
 FROM enrollments
WHERE course_id = 115 AND status = 'Active';

 report_test('G9', SQL%ROWCOUNT = 1 OR v_count = 3,
 'allowed (' || v_count || ' Active enrollments, max_students = 3)');
 EXCEPTION
 WHEN OTHERS THEN
 report_test('G9', FALSE, first_line(SQLERRM));
 END;

 -- --------------------------------------------------------
 -- G10 (R4): a 4th student in course 115 -> -20103, insert undone
 -- --------------------------------------------------------
 BEGIN
 INSERT INTO enrollments (enrollment_id, student_id, course_id)
 VALUES (enrollment_seq.NEXTVAL, 1020, 115);
 report_test('G10', FALSE, 'the insert was accepted');
 EXCEPTION
 WHEN OTHERS THEN
 v_code := SQLCODE;
 v_msg  := first_line(SQLERRM);
 SELECT COUNT(*) INTO v_count
 FROM enrollments
 WHERE student_id = 1020 AND course_id = 115;

 IF v_code = trg_support_pkg.c_err_course_full AND v_count = 0 THEN
 report_test('G10', TRUE, v_msg || ' (insert undone: ' || v_count || ' row)');
 ELSE
 report_test('G10', FALSE, v_msg || ' (rows left: ' || v_count || ')');
 END IF;
 END;

 -- --------------------------------------------------------
 -- G11 (R9): max_students 2 < 3 Active enrollments -> -20107
 -- --------------------------------------------------------
 BEGIN
 UPDATE courses SET max_students = 2 WHERE course_id = 115;
 report_test('G11', FALSE, 'the update was accepted');
 EXCEPTION
WHEN OTHERS THEN
 IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
 report_test('G11', TRUE, first_line(SQLERRM));
 ELSE
 report_test('G11', FALSE, first_line(SQLERRM));
 END IF;
 END;

 -- --------------------------------------------------------
 -- G12 (R5): the enrollment of G5 gets score 87.3 -> 87.5 / B
 -- --------------------------------------------------------
 BEGIN
 UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_id;

 SELECT score, grade INTO v_score, v_grade
 FROM enrollments
 WHERE enrollment_id = v_g5_id;

 report_test('G12', v_score = 87.5 AND v_grade = 'B',
 'stored as ' || TO_CHAR(v_score, 'FM990.0', 'NLS_NUMERIC_CHARACTERS=''.,''')
 || ', grade ' || v_grade);
 EXCEPTION
 WHEN OTHERS THEN
 report_test('G12', FALSE, first_line(SQLERRM));
 END;

 -- --------------------------------------------------------
 -- G13 (R5): score 105 -> -20104
 -- --------------------------------------------------------
 BEGIN
 UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
 report_test('G13', FALSE, 'the update was accepted');
 EXCEPTION
 WHEN OTHERS THEN
 IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
 report_test('G13', TRUE, first_line(SQLERRM));
 ELSE
 report_test('G13', FALSE, first_line(SQLERRM));
 END IF;
 END;

 -- --------------------------------------------------------
 -- G14 (R6): grade changed alone -> -20105
 -- --------------------------------------------------------
 BEGIN
 UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
 report_test('G14', FALSE, 'the update was accepted');
 EXCEPTION
 WHEN OTHERS THEN
 IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
 report_test('G14', TRUE, first_line(SQLERRM));
 ELSE
 report_test('G14', FALSE, first_line(SQLERRM));
 END IF;
 END;

 -- --------------------------------------------------------
 -- G15 (R9): delete course 101, which has enrollments -> -20106
 -- --------------------------------------------------------
 BEGIN
 DELETE FROM courses WHERE course_id = 101;
 report_test('G15', FALSE, 'the delete was accepted');
 EXCEPTION
 WHEN OTHERS THEN
 IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
 report_test('G15', TRUE, first_line(SQLERRM));
 ELSE
 report_test('G15', FALSE, first_line(SQLERRM));
 END IF;
 END;

 -- --------------------------------------------------------
 -- G16 (R10): maintenance mode on, DELETE enrollment 75 -> -20108,
 -- maintenance mode off again (in both cases)
 -- --------------------------------------------------------
 BEGIN
 trg_support_pkg.set_maintenance_mode(TRUE);
 DELETE FROM enrollments WHERE enrollment_id = 75;
 trg_support_pkg.set_maintenance_mode(FALSE);
 report_test('G16', FALSE, 'the delete was accepted');
 EXCEPTION
 WHEN OTHERS THEN
 v_code := SQLCODE;
 v_msg  := first_line(SQLERRM);
 trg_support_pkg.set_maintenance_mode(FALSE);
 IF v_code = trg_support_pkg.c_err_maintenance_mode THEN
 report_test('G16', TRUE, v_msg);
 ELSE
 report_test('G16', FALSE, v_msg);
 END IF;
 END;

 -- --------------------------------------------------------
 -- G17 (R7): audit rows of this run, by action
 -- Expected: I = 1 (G5), U = 73 (G1 71 + G7 cascade 1 + G12 1), D = 0
 -- --------------------------------------------------------
 DECLARE
 v_i NUMBER;
 v_u NUMBER;
 v_d NUMBER;
 BEGIN
 SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
 COUNT(CASE WHEN action = 'U' THEN 1 END),
 COUNT(CASE WHEN action = 'D' THEN 1 END)
 INTO   v_i, v_u, v_d
 FROM   enrollment_audit
 WHERE  changed_at >= v_start;

 report_test('G17', v_i = 1 AND v_u = 73 AND v_d = 0,
 'I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d);
 EXCEPTION
 WHEN OTHERS THEN
 report_test('G17', FALSE, first_line(SQLERRM));
 END;

 -- --------------------------------------------------------
 -- The audit report of this run (before the ROLLBACK)
 -- --------------------------------------------------------
 DBMS_OUTPUT.PUT_LINE('');
 report_pkg.audit_report(p_since => v_start);
 DBMS_OUTPUT.PUT_LINE('');

 -- --------------------------------------------------------
 -- Undo everything of this run
 -- --------------------------------------------------------
 ROLLBACK;

 -- --------------------------------------------------------
 -- G18: after the ROLLBACK the data is as at the start
 -- --------------------------------------------------------
 DECLARE
 v_enroll_now  NUMBER;
 v_student_now NUMBER;
 v_seats_now   courses.max_students%TYPE;
 v_audit_now   NUMBER;
 BEGIN
 SELECT COUNT(*) INTO v_enroll_now  FROM enrollments;
 SELECT COUNT(*) INTO v_student_now FROM students;
 SELECT max_students INTO v_seats_now FROM courses WHERE course_id = 115;
 SELECT COUNT(*) INTO v_audit_now FROM enrollment_audit;

 report_test('G18', v_enroll_now = v_enroll_start
 AND v_student_now = v_student_start
 AND v_seats_now = v_seats_start
 AND v_audit_now = 0,
 v_enroll_now || ' enrollments, ' || v_student_now || ' students, course 115 has '
 || v_seats_now || ' seats, ' || v_audit_now || ' audit rows');
 EXCEPTION
 WHEN OTHERS THEN
 report_test('G18', FALSE, first_line(SQLERRM));
 END;

 DBMS_OUTPUT.PUT_LINE('====================================');
 DBMS_OUTPUT.PUT_LINE('Tests passed: ' || v_pass || ' | failed: ' || v_fail);
END;
/

-- ============================================================
-- Proof with SQL that the data is back to its original state
-- (the grade-mismatch count is back to the 13 rows of Phase 0)
-- ============================================================
SELECT (SELECT COUNT(*) FROM enrollments)      AS enrollments,
 (SELECT COUNT(*) FROM students)         AS students,
 (SELECT max_students FROM courses WHERE course_id = 115) AS course_115_seats,
 (SELECT COUNT(*) FROM enrollment_audit) AS audit_rows,
 (SELECT COUNT(*)
 FROM enrollments e
 WHERE e.score IS NOT NULL
 AND (e.grade IS NULL
 OR e.grade <> CASE
 WHEN e.score >= 90 THEN 'A'
 WHEN e.score >= 80 THEN 'B'
 WHEN e.score >= 70 THEN 'C'
 WHEN e.score >= 60 THEN 'D'
 ELSE 'F'
 END)) AS grade_mismatches
FROM dual;
