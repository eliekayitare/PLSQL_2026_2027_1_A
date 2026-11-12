/* ============================================================================
   ASSIGNMENT 5 - REGISTRAR MODULE 2.0 (PACKAGES)
   Script  : 06_integration_test.sql   (Phase 5.1 - integration test)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   How it works:
     The test block, the verification SQL and the ROLLBACK run in ONE
     transaction (no DDL, no COMMIT anywhere - R9). Run with F5 in SQL
     Developer or @ in SQL*Plus, autocommit OFF (the default).
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

-- Highest log_id before the test, to identify the rows of this run.
VARIABLE v_start_log_id NUMBER

DECLARE
  v_msg            VARCHAR2(400);
  v_old            NUMBER;
  v_new            NUMBER;
  v_enrollment_id  enrollments.enrollment_id%TYPE;
BEGIN
  -- Start from clean counters, in case the package was already used in
  -- this session (for example by script 04).
  registrar_pkg.reset_session;

  SELECT NVL(MAX(log_id), 0) INTO :v_start_log_id FROM registrar_log;

  -- ---------------------------------------------------------------- setup
  DBMS_OUTPUT.PUT_LINE('=== Test conditions ===');
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  DBMS_OUTPUT.PUT_LINE('Student 1049 -> Suspended (' || SQL%ROWCOUNT || ' row)');
  UPDATE courses SET max_students = 3 WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('Course 115 max_students -> 3 (' || SQL%ROWCOUNT || ' row)');

  -- ------------------------------------------------------- enrollments
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== Enrollments ===');
  registrar_pkg.enroll_student(1010, 103, v_msg);
  DBMS_OUTPUT.PUT_LINE('P1  enroll_student(1010, 103)      -> ' || v_msg);
  registrar_pkg.enroll_student(1001, 'CS101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P2  enroll_student(1001, ''CS101'')  -> ' || v_msg);
  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  DBMS_OUTPUT.PUT_LINE('P3  enroll_student(1016, ''CS501'')  -> ' || v_msg);
  registrar_pkg.enroll_student(1049, 104, v_msg);
  DBMS_OUTPUT.PUT_LINE('P4  enroll_student(1049, 104)      -> ' || v_msg);
  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P5  enroll_student(1020, ''ENG101'') -> ' || v_msg);
  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  DBMS_OUTPUT.PUT_LINE('P6  enroll_student(1030, ''XX999'')  -> ' || v_msg);

  -- ------------------------------------------------------- overloading
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== Overloaded seats_left ===');
  DBMS_OUTPUT.PUT_LINE('P7  seats_left(103) = ' || reg_util_pkg.seats_left(103)
                       || ', seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

  -- ------------------------------------------------------------ scores
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== Scores ===');
  SELECT enrollment_id INTO v_enrollment_id      -- the P1 enrollment, found by SQL
    FROM enrollments
   WHERE student_id = 1010
     AND course_id  = 103;
  registrar_pkg.record_score(v_enrollment_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('P8  record_score(' || v_enrollment_id || ', 87.3) -> ' || v_msg);
  registrar_pkg.record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('P9  record_score(5, 105)    -> ' || v_msg);

  -- --------------------------------------------------------------- GPA
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== GPA ===');
  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('P10 recalculate_gpa(1010)   -> ' || TO_CHAR(v_old, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  -- ----------------------------------------------------------- tuition
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== Tuition ===');
  DBMS_OUTPUT.PUT_LINE('P11 tuition_for_student(1001) = '
                       || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
                       || ', (1010) = '
                       || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

  -- ----------------------------------------------------------- summary
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== P12 Session summary ===');
  registrar_pkg.print_session_summary;

  -- ---------------------------------------------- private routine access
  -- P14: can_enroll is private, so a direct call does not compile:
  --
  --   v_msg := registrar_pkg.can_enroll(1010, 103);
  --   -> PLS-00302: component 'CAN_ENROLL' must be declared
  --
  -- The call above is commented out so the script runs without error.
  -- The same call is compiled here through dynamic SQL, so the compiler
  -- error is shown in the output without stopping the script:
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== P14 Calling a private routine ===');
  BEGIN
    EXECUTE IMMEDIATE
      'DECLARE v VARCHAR2(30); BEGIN v := registrar_pkg.can_enroll(1010, 103); END;';
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE(SQLERRM);
  END;
END;
/

PROMPT === Log rows of this run (before ROLLBACK) ===
SELECT action, COUNT(*) AS row_count
  FROM registrar_log
 WHERE log_id > :v_start_log_id
 GROUP BY action
 ORDER BY action;

-- --------------------------------------------------------------------
-- P15: undo everything and prove it
-- --------------------------------------------------------------------
PROMPT === P15 ROLLBACK and verification ===
ROLLBACK;

-- expect 75
SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;

-- expect 0
SELECT COUNT(*) AS test_log_rows_after_rollback
  FROM registrar_log
 WHERE log_id > :v_start_log_id;

-- test conditions are undone too
SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT course_id, max_students FROM courses WHERE course_id = 115;

-- --------------------------------------------------------------------
-- README question 3: session summary AFTER the ROLLBACK, before reset
-- --------------------------------------------------------------------
PROMPT === Session summary after ROLLBACK (README question 3) ===
BEGIN
  registrar_pkg.print_session_summary;
END;
/

-- --------------------------------------------------------------------
-- P13: reset_session, then print_session_summary -> all counters 0
-- --------------------------------------------------------------------
PROMPT === P13 reset_session, then print_session_summary ===
BEGIN
  registrar_pkg.reset_session;
  registrar_pkg.print_session_summary;
END;
/
