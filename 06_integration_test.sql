-- =====================================================================
-- INSY 8311 - Assignment 5 : Registrar Module 2.0 (Packages)
-- Script  : 06_integration_test.sql   (Phase 5.1)
-- Author  : Umubyeyi Alida | ID: 26459
-- Note    : one transaction, ends with ROLLBACK -> same result every run.
--           Run as a script (F5); autocommit must be OFF.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

VARIABLE g_start_log NUMBER

DECLARE
   v_msg      VARCHAR2(400);
   v_enr_id   enrollments.enrollment_id%TYPE;
   v_old_gpa  NUMBER;
   v_new_gpa  NUMBER;

   PROCEDURE show (p_test IN VARCHAR2, p_call IN VARCHAR2, p_result IN VARCHAR2) IS
   BEGIN
      DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 5) || RPAD(p_call, 46) || p_result);
   END show;
BEGIN
   SELECT NVL(MAX(log_id), 0) INTO :g_start_log FROM registrar_log;

   -- start from clean counters, in case the package was already used
   -- earlier in this session
   registrar_pkg.reset_session;

   -- test conditions
   UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
   UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
   DBMS_OUTPUT.PUT_LINE('Conditions: 1049 Suspended, course 115 max_students = 3');
   DBMS_OUTPUT.PUT_LINE(RPAD('=', 90, '='));

   registrar_pkg.enroll_student(1010, 103, v_msg);
   show('P1', 'enroll_student(1010, 103)', v_msg);

   registrar_pkg.enroll_student(1001, 'CS101', v_msg);
   show('P2', 'enroll_student(1001, ''CS101'')', v_msg);

   registrar_pkg.enroll_student(1016, 'CS501', v_msg);
   show('P3', 'enroll_student(1016, ''CS501'')', v_msg);

   registrar_pkg.enroll_student(1049, 104, v_msg);
   show('P4', 'enroll_student(1049, 104)', v_msg);

   registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
   show('P5', 'enroll_student(1020, ''ENG101'')', v_msg);

   registrar_pkg.enroll_student(1030, 'XX999', v_msg);
   show('P6', 'enroll_student(1030, ''XX999'')', v_msg);

   show('P7', 'seats_left(103) / seats_left(''CS202'')',
        reg_util_pkg.seats_left(103) || ' / ' || reg_util_pkg.seats_left('CS202'));

   -- the enrollment created in P1, found with SQL
   SELECT enrollment_id INTO v_enr_id
   FROM   enrollments
   WHERE  student_id = 1010 AND course_id = 103;

   registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
   show('P8', 'record_score(' || v_enr_id || ', 87.3)', v_msg);

   registrar_pkg.record_score(5, 105, v_msg);
   show('P9', 'record_score(5, 105)', v_msg);

   registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
   show('P10', 'recalculate_gpa(1010)',
        TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

   show('P11', 'tuition_for_student(1001) / (1010)',
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) || ' / '
        || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

   DBMS_OUTPUT.PUT_LINE(RPAD('=', 90, '='));
   DBMS_OUTPUT.PUT_LINE('P12  print_session_summary:');
   registrar_pkg.print_session_summary;
END;
/

-- Log rows written by this run (still inside the transaction)
SELECT action, COUNT(*) AS row_count
FROM   registrar_log
WHERE  log_id > :g_start_log
GROUP  BY action
ORDER  BY action;

-- P14: calling a PRIVATE routine from outside the package.
-- Run this block once on its own, take the screenshot of
-- PLS-00302: component 'CAN_ENROLL' must be declared,
-- then keep it commented out so the script runs without errors.
-- BEGIN
--    DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /

ROLLBACK;

-- README question 3: summary AFTER the ROLLBACK, before reset_session
BEGIN
   DBMS_OUTPUT.PUT_LINE('After ROLLBACK, before reset_session:');
   registrar_pkg.print_session_summary;
END;
/

-- P13: reset_session, then print_session_summary
BEGIN
   registrar_pkg.reset_session;
   DBMS_OUTPUT.PUT_LINE('P13  after reset_session:');
   registrar_pkg.print_session_summary;
END;
/

-- P15: data back to its original state
SELECT (SELECT COUNT(*) FROM enrollments)                               AS enrollments_rows,
       (SELECT COUNT(*) FROM registrar_log WHERE log_id > :g_start_log) AS test_log_rows,
       (SELECT status FROM students WHERE student_id = 1049)            AS status_1049,
       (SELECT max_students FROM courses WHERE course_id = 115)         AS max_115,
       (SELECT gpa FROM students WHERE student_id = 1010)               AS gpa_1010
FROM   dual;
