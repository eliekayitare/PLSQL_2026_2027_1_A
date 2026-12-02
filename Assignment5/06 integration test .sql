-- ============================================================
-- Phase 5.1 : Integration test (one transaction, ends in ROLLBACK)
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- Test conditions (plain SQL, part of the same transaction)
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

DECLARE
  v_msg   VARCHAR2(400);
  v_p1    enrollments.enrollment_id%TYPE;
  v_old   NUMBER;
  v_new   NUMBER;
  v_s1    NUMBER;
  v_s2    NUMBER;
  v_t1    NUMBER;
  v_t2    NUMBER;
  v_before enrollments.score%TYPE;
  v_after  enrollments.score%TYPE;

  PROCEDURE show(p_test VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 4) || CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END
                         || ' - ' || p_detail);
  END show;
BEGIN
  registrar_pkg.reset_session;

  -- P1
  registrar_pkg.enroll_student(1010, 103, v_msg);
  show('P1', v_msg LIKE 'Enrolled%', v_msg);
  SELECT enrollment_id INTO v_p1 FROM enrollments
  WHERE  student_id = 1010 AND course_id = 103;

  -- P2
  registrar_pkg.enroll_student(1001, 'CS101', v_msg);
  show('P2', v_msg = 'Rejected: ALREADY ENROLLED', v_msg);

  -- P3
  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  show('P3', v_msg = 'Rejected: GPA TOO LOW', v_msg);

  -- P4
  registrar_pkg.enroll_student(1049, 104, v_msg);
  show('P4', v_msg = 'Rejected: STUDENT NOT ACTIVE', v_msg);

  -- P5
  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
  show('P5', v_msg = 'Rejected: COURSE FULL', v_msg);

  -- P6
  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  show('P6', v_msg = 'Rejected: COURSE NOT FOUND', v_msg);

  -- P7
  v_s1 := reg_util_pkg.seats_left(103);
  v_s2 := reg_util_pkg.seats_left('CS202');
  show('P7', v_s1 = 14 AND v_s2 = 14, 'by id ' || v_s1 || ', by code ' || v_s2);

  -- P8 (enrollment created in P1)
  registrar_pkg.record_score(v_p1, 87.3, v_msg);
  show('P8', v_msg = 'Score saved: 87.5 (B)', v_msg);

  -- P9
  SELECT score INTO v_before FROM enrollments WHERE enrollment_id = 5;
  registrar_pkg.record_score(5, 105, v_msg);
  SELECT score INTO v_after  FROM enrollments WHERE enrollment_id = 5;
  show('P9', v_msg LIKE 'Rejected%' AND NVL(v_before,-1) = NVL(v_after,-1),
       v_msg || ' (score ' || v_before || ' -> ' || v_after || ')');

  -- P10
  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  show('P10', v_old = 2.80 AND v_new = 3.05,
       TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  -- P11
  v_t1 := report_pkg.tuition_for_student(1001);
  v_t2 := report_pkg.tuition_for_student(1010);
  show('P11', v_t1 = 2100000 AND v_t2 = 1500000,
       reg_util_pkg.format_rwf(v_t1) || ' and ' || reg_util_pkg.format_rwf(v_t2));

  -- P12
  DBMS_OUTPUT.PUT_LINE('P12 expected: Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1');
  registrar_pkg.print_session_summary;

  -- P13
  registrar_pkg.reset_session;
  registrar_pkg.print_session_summary;
END;
/

-- P14: private routine from outside the package.
-- Uncomment, run, take the screenshot (expect PLS-00302), then comment it out again
-- so the script runs without errors.
-- DECLARE v VARCHAR2(30);
-- BEGIN v := registrar_pkg.can_enroll(1010, 103); END;
-- /

ROLLBACK;

-- P15: after ROLLBACK (expected 75 enrollments, 0 log rows)
SELECT (SELECT COUNT(*) FROM enrollments)     AS enrollments,
       (SELECT COUNT(*) FROM registrar_log)   AS registrar_log_rows
FROM   dual;

-- README question 3: counters after the ROLLBACK, before any reset_session
EXEC registrar_pkg.print_session_summary