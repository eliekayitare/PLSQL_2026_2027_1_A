-- =====================================================================
-- FILE   : 06_integration_test.sql   (Phase 5)
-- Project: INSY 8311 - Assignment 5 - Registrar Module 2.0
-- Author : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- One transaction: snapshot -> prepare -> P1..P12 -> ROLLBACK -> proof -> P13
-- Everything runs in ONE block, so no variables are needed outside it.
-- Run the whole file with F5.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

DECLARE
  v_msg        VARCHAR2(400);
  v_old        NUMBER;
  v_new        NUMBER;
  v_p1_enr     enrollments.enrollment_id%TYPE;
  v_score_pre  enrollments.score%TYPE;
  v_score_post enrollments.score%TYPE;
  v_seats_id   NUMBER;
  v_seats_code NUMBER;
  v_enr_before NUMBER;
  v_log_before NUMBER;
  v_enr_after  NUMBER;
  v_log_after  NUMBER;
  v_status     students.status%TYPE;
  v_max        courses.max_students%TYPE;
  v_count      NUMBER;

  PROCEDURE show_test (p_id IN VARCHAR2, p_actual IN VARCHAR2, p_expected IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 4) || '| actual: ' || p_actual ||
                         '  | expected: ' || p_expected || '  | ' ||
                         CASE WHEN SUBSTR(p_actual, 1, LENGTH(p_expected)) = p_expected
                              THEN 'PASS' ELSE 'DIFFERENT - explain in report' END);
  END show_test;

BEGIN
  -- ---- snapshot of the starting state ----
  SELECT COUNT(*) INTO v_enr_before FROM enrollments;
  SELECT COUNT(*) INTO v_log_before FROM registrar_log;
  DBMS_OUTPUT.PUT_LINE('BEFORE: enrollments = ' || v_enr_before ||
                       ', registrar_log rows = ' || v_log_before);

  -- the counters belong to the session: start from zero for this test
  registrar_pkg.reset_session;

  -- ---- test conditions ----
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
  DBMS_OUTPUT.PUT_LINE('Test conditions prepared (not committed).');

  -- ---- P1 .. P6 : enrollments ----
  registrar_pkg.enroll_student(1010, 103, v_msg);
  show_test('P1', v_msg, 'Enrolled');

  registrar_pkg.enroll_student(1001, 'CS101', v_msg);
  show_test('P2', v_msg, 'Rejected: ALREADY ENROLLED');

  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  show_test('P3', v_msg, 'Rejected: GPA TOO LOW');

  registrar_pkg.enroll_student(1049, 104, v_msg);
  show_test('P4', v_msg, 'Rejected: STUDENT NOT ACTIVE');

  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
  show_test('P5', v_msg, 'Rejected: COURSE FULL');

  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  show_test('P6', v_msg, 'Rejected: COURSE NOT FOUND');

  -- ---- P7 : both seats_left versions agree ----
  v_seats_id   := reg_util_pkg.seats_left(103);
  v_seats_code := reg_util_pkg.seats_left('CS202');
  DBMS_OUTPUT.PUT_LINE('P7 | seats_left(103) = ' || v_seats_id ||
                       ', seats_left(''CS202'') = ' || v_seats_code || '  | expected: both 14 | ' ||
                       CASE WHEN v_seats_id = v_seats_code THEN 'versions agree' ELSE 'VERSIONS DIFFER' END);

  -- ---- P8 : score for the enrollment created in P1 (found with SQL) ----
  SELECT enrollment_id INTO v_p1_enr
  FROM   enrollments
  WHERE  student_id = 1010 AND course_id = 103;

  registrar_pkg.record_score(v_p1_enr, 87.3, v_msg);
  show_test('P8', v_msg, 'Score saved: 87.5 (B)');

  -- ---- P9 : invalid score, stored score must not change ----
  SELECT score INTO v_score_pre FROM enrollments WHERE enrollment_id = 5;
  registrar_pkg.record_score(5, 105, v_msg);
  SELECT score INTO v_score_post FROM enrollments WHERE enrollment_id = 5;
  show_test('P9', v_msg, 'Rejected');
  DBMS_OUTPUT.PUT_LINE('P9 | score of enrollment 5 before = ' || NVL(TO_CHAR(v_score_pre),'NULL') ||
                       ', after = ' || NVL(TO_CHAR(v_score_post),'NULL') || ' | ' ||
                       CASE WHEN NVL(v_score_pre,-1) = NVL(v_score_post,-1)
                            THEN 'unchanged' ELSE 'CHANGED' END);

  -- ---- P10 : GPA recalculation ----
  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  show_test('P10', TO_CHAR(v_old,'FM0.00') || ' -> ' || TO_CHAR(v_new,'FM0.00'), '2.80 -> 3.05');

  -- ---- P11 : tuition ----
  show_test('P11a', reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)), 'RWF 2,100,000');
  show_test('P11b', reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)), 'RWF 1,500,000');

  -- ---- P12 : session summary (expected: 1 / 5 / 1 / 1 / 1) ----
  DBMS_OUTPUT.PUT_LINE('P12 | expected: Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1');
  registrar_pkg.print_session_summary;

  -- ---- ROLLBACK and proof (P15) ----
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('--- ROLLBACK done ---');

  SELECT COUNT(*) INTO v_enr_after FROM enrollments;
  SELECT COUNT(*) INTO v_log_after FROM registrar_log;
  SELECT status INTO v_status FROM students WHERE student_id = 1049;
  SELECT max_students INTO v_max FROM courses WHERE course_id = 115;
  SELECT COUNT(*) INTO v_count FROM enrollments WHERE student_id = 1010 AND course_id = 103;

  DBMS_OUTPUT.PUT_LINE('P15 | enrollments before = ' || v_enr_before || ', after = ' || v_enr_after ||
                       ' | ' || CASE WHEN v_enr_before = v_enr_after THEN 'RESTORED' ELSE 'NOT RESTORED' END);
  DBMS_OUTPUT.PUT_LINE('P15 | log rows before = ' || v_log_before || ', after = ' || v_log_after ||
                       ' | ' || CASE WHEN v_log_before = v_log_after THEN 'NO TEST ROWS' ELSE 'TEST ROWS REMAIN' END);
  DBMS_OUTPUT.PUT_LINE('P15 | status of 1049 = ' || v_status || ', max_students of 115 = ' || v_max ||
                       ', enrollments of 1010 in 103 = ' || v_count);

  -- ---- README question 3: summary AFTER the rollback, before reset_session ----
  DBMS_OUTPUT.PUT_LINE('--- summary after ROLLBACK (before reset_session) ---');
  registrar_pkg.print_session_summary;

  -- ---- P13 : reset_session, then the summary shows all zeros ----
  registrar_pkg.reset_session;
  DBMS_OUTPUT.PUT_LINE('--- summary after reset_session ---');
  registrar_pkg.print_session_summary;
END;
/

-- ---------------------------------------------------------------------
-- Plain SQL proof after the ROLLBACK (screenshot these)
-- ---------------------------------------------------------------------
SELECT (SELECT COUNT(*) FROM enrollments)  AS enrollments_now,
       (SELECT COUNT(*) FROM registrar_log) AS log_rows_now,
       (SELECT status FROM students WHERE student_id = 1049)        AS status_1049,
       (SELECT max_students FROM courses WHERE course_id = 115)      AS max_students_115,
       (SELECT COUNT(*) FROM enrollments
        WHERE student_id = 1010 AND course_id = 103)                 AS enrollment_1010_103
FROM   dual;

-- ---------------------------------------------------------------------
-- P14 : a private routine cannot be called from outside the package.
-- Uncomment the block, run it ONCE for the screenshot (expect PLS-00302),
-- then comment it out again so the script runs without errors.
-- ---------------------------------------------------------------------
 DECLARE
   v_result VARCHAR2(50);
 BEGIN
   v_result := registrar_pkg.can_enroll(1010, 103);
 END;
 /