-- ===========================================
-- SCRIPT  : 06_integration_test.sql (Phase 5.1)
-- Purpose : integration test P1-P15 of the four packages in ONE transaction,
--           ended by ROLLBACK (R9: the packages never commit)
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET VERIFY OFF
SET FEEDBACK ON

COLUMN enrollments_before NEW_VALUE v_enr_before
COLUMN last_log_id        NEW_VALUE v_last_log
COLUMN details            FORMAT A60

PROMPT === 5.1a State before the test ===
SELECT COUNT(*) AS enrollments_before FROM enrollments;
SELECT NVL(MAX(log_id), 0) AS last_log_id, COUNT(*) AS log_rows_before FROM registrar_log;

PROMPT === 5.1b Test conditions (rolled back at the end) ===
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3      WHERE course_id  = 115;

SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT course_id, course_code, max_students,
       reg_util_pkg.seats_left(course_id) AS seats_left
FROM   courses
WHERE  course_id = 115;

PROMPT === 5.1c Tests P1-P12 ===
DECLARE
  v_msg    VARCHAR2(400);
  v_enr_id NUMBER;
  v_old    NUMBER;
  v_new    NUMBER;
  v_before VARCHAR2(20);
  v_after  VARCHAR2(20);

  PROCEDURE show (p_test IN VARCHAR2, p_text IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 5) || p_text);
  END show;
BEGIN
  registrar_pkg.enroll_student(1010, 103, v_msg);      show('P1', v_msg);
  registrar_pkg.enroll_student(1001, 'CS101', v_msg);  show('P2', v_msg);
  registrar_pkg.enroll_student(1016, 'CS501', v_msg);  show('P3', v_msg);
  registrar_pkg.enroll_student(1049, 104, v_msg);      show('P4', v_msg);
  registrar_pkg.enroll_student(1020, 'ENG101', v_msg); show('P5', v_msg);
  registrar_pkg.enroll_student(1030, 'XX999', v_msg);  show('P6', v_msg);

  show('P7', 'seats_left(103) = ' || reg_util_pkg.seats_left(103)
             || ' and seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

  SELECT enrollment_id INTO v_enr_id
  FROM   enrollments
  WHERE  student_id = 1010 AND course_id = 103;
  registrar_pkg.record_score(v_enr_id, 87.3, v_msg);   show('P8', v_msg);

  SELECT NVL(TO_CHAR(MAX(score)), 'NULL') INTO v_before
  FROM   enrollments WHERE enrollment_id = 5;
  registrar_pkg.record_score(5, 105, v_msg);           show('P9', v_msg);
  SELECT NVL(TO_CHAR(MAX(score)), 'NULL') INTO v_after
  FROM   enrollments WHERE enrollment_id = 5;
  show('P9', 'score of enrollment 5: before ' || v_before || ', after ' || v_after
             || CASE WHEN v_before = v_after THEN ' (unchanged)' ELSE ' (CHANGED)' END);

  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  show('P10', TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  show('P11', 'tuition_for_student(1001) = '
              || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
              || ' and (1010) = '
              || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

  show('P12', 'print_session_summary:');
  registrar_pkg.print_session_summary;
END;
/

PROMPT === P14 private routine called from outside (screenshot taken, then commented out) ===
-- BEGIN
--   DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /

PROMPT === 5.1d Log rows written by the test (before ROLLBACK) ===
SELECT log_id, action, student_id, course_id, details
FROM   registrar_log
WHERE  log_id > &v_last_log
ORDER BY log_id;

ROLLBACK;

PROMPT === 5.1e P15 After ROLLBACK ===
SELECT &v_enr_before AS enrollments_before, COUNT(*) AS enrollments_after
FROM   enrollments;

SELECT COUNT(*) AS test_rows_in_log
FROM   registrar_log
WHERE  log_id > &v_last_log;

SELECT s.status AS student_1049_status, c.max_students AS course_115_max_students
FROM   students s, courses c
WHERE  s.student_id = 1049 AND c.course_id = 115;

PROMPT === README question 3: summary after ROLLBACK, before reset_session ===
BEGIN
  registrar_pkg.print_session_summary;
END;
/

PROMPT === P13 reset_session, then summary (all counters 0) ===
BEGIN
  registrar_pkg.reset_session;
  registrar_pkg.print_session_summary;
END;
/