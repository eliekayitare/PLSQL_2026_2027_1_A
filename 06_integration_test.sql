-- ===========================================
-- PHASE 5.1: Registrar Module 2.0 integration test
-- One transaction, ending with ROLLBACK. Never COMMIT here.
-- Run with "Run Script (F5)" in ONE session.
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- Start from clean counters, so the summary only shows this test.
BEGIN
  registrar_pkg.reset_session;
END;
/

DECLARE
  v_msg  VARCHAR2(200);
  v_eid  enrollments.enrollment_id%TYPE;
  v_old  NUMBER;
  v_new  NUMBER;
BEGIN
  -- Test conditions
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id = 115;

  DBMS_OUTPUT.PUT_LINE('--- enrollments ---');
  registrar_pkg.enroll_student(1010, 103, v_msg);
  DBMS_OUTPUT.PUT_LINE('P1 : ' || v_msg);
  registrar_pkg.enroll_student(1001, 'CS101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P2 : ' || v_msg);
  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  DBMS_OUTPUT.PUT_LINE('P3 : ' || v_msg);
  registrar_pkg.enroll_student(1049, 104, v_msg);
  DBMS_OUTPUT.PUT_LINE('P4 : ' || v_msg);
  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P5 : ' || v_msg);
  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  DBMS_OUTPUT.PUT_LINE('P6 : ' || v_msg);

  DBMS_OUTPUT.PUT_LINE('--- overloaded seats_left ---');
  DBMS_OUTPUT.PUT_LINE('P7 : seats_left(103) = ' || reg_util_pkg.seats_left(103) ||
                       ' | seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

  DBMS_OUTPUT.PUT_LINE('--- scores ---');
  -- the enrollment created in P1 is found with SQL, not typed
  SELECT enrollment_id INTO v_eid
  FROM   enrollments
  WHERE  student_id = 1010 AND course_id = 103;

  registrar_pkg.record_score(v_eid, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('P8 : ' || v_msg);
  registrar_pkg.record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('P9 : ' || v_msg);

  DBMS_OUTPUT.PUT_LINE('--- GPA ---');
  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('P10: ' || TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  DBMS_OUTPUT.PUT_LINE('--- tuition ---');
  DBMS_OUTPUT.PUT_LINE('P11: 1001 = ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) ||
        ' | 1010 = ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

  DBMS_OUTPUT.PUT_LINE('--- session summary ---');
  DBMS_OUTPUT.PUT_LINE('P12:');
  registrar_pkg.print_session_summary;
END;
/

-- P14: can_enroll is private. A direct call from outside must not compile.
-- A normal anonymous block with this call fails to compile with PLS-00302
-- ("component 'CAN_ENROLL' must be declared"). Here the block is compiled
-- dynamically, so the error is captured and the script can still go on:
--     BEGIN DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103)); END;
BEGIN
  EXECUTE IMMEDIATE
    'BEGIN DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103)); END;';
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('P14: ' || SQLERRM);
END;
/

-- Verification while the test data is still uncommitted
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
GROUP BY action
ORDER BY action;

-- Clean up
ROLLBACK;

-- P15: the database is back to its original state
SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;     -- expect 75
SELECT COUNT(*) AS log_rows_after_rollback    FROM registrar_log;   -- expect 0

-- README question 3: the session counters after the ROLLBACK, before reset_session
BEGIN
  DBMS_OUTPUT.PUT_LINE('After ROLLBACK, before reset_session:');
  registrar_pkg.print_session_summary;
END;
/

-- P13: reset_session, then print_session_summary (all counters 0)
BEGIN
  registrar_pkg.reset_session;
  DBMS_OUTPUT.PUT_LINE('P13: after reset_session');
  registrar_pkg.print_session_summary;
END;
/
