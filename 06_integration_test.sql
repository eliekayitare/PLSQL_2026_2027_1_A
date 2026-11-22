-- ===========================================
-- SCRIPT  : 06_integration_test
-- Purpose : Phase 5.1 - full integration test
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
SET SERVEROUTPUT ON;

PROMPT ===== Prepare test conditions =====
UPDATE students SET status='Suspended' WHERE student_id=1049;
UPDATE courses  SET max_students=3       WHERE course_id=115;

DECLARE
  v_msg VARCHAR2(200);
  v_old NUMBER;
  v_new NUMBER;
  v_eid NUMBER;
  v_seats1 NUMBER;
  v_seats2 NUMBER;
  v_tui1 NUMBER;
  v_tui2 NUMBER;
  v_old_score NUMBER;
BEGIN

  registrar_pkg.enroll_student(1010, 103, v_msg);
  DBMS_OUTPUT.PUT_LINE('P1: ' || v_msg);

  registrar_pkg.enroll_student(1001, 'CS101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P2: ' || v_msg);

  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  DBMS_OUTPUT.PUT_LINE('P3: ' || v_msg);

  registrar_pkg.enroll_student(1049, 104, v_msg);
  DBMS_OUTPUT.PUT_LINE('P4: ' || v_msg);

  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P5: ' || v_msg);

  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  DBMS_OUTPUT.PUT_LINE('P6: ' || v_msg);

  v_seats1 := reg_util_pkg.seats_left(103);
  v_seats2 := reg_util_pkg.seats_left('CS202');
  DBMS_OUTPUT.PUT_LINE('P7: seats_left(103)=' || v_seats1 ||
                       ', seats_left(''CS202'')=' || v_seats2);

  SELECT MAX(enrollment_id) INTO v_eid FROM enrollments
   WHERE student_id = 1010 AND course_id = 103;
  registrar_pkg.record_score(v_eid, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('P8: ' || v_msg);

  BEGIN
    SELECT score INTO v_old_score FROM enrollments WHERE enrollment_id = 5;
  EXCEPTION WHEN OTHERS THEN v_old_score := NULL;
  END;
  registrar_pkg.record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('P9: ' || v_msg || ' (old score=' || NVL(TO_CHAR(v_old_score),'NULL') || ')');

  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('P10: ' || NVL(TO_CHAR(v_old),'?') || ' -> ' || NVL(TO_CHAR(v_new),'?'));

  v_tui1 := report_pkg.tuition_for_student(1001);
  v_tui2 := report_pkg.tuition_for_student(1010);
  DBMS_OUTPUT.PUT_LINE('P11: tuition(1001)=' || reg_util_pkg.format_rwf(v_tui1) ||
                       '  tuition(1010)=' || reg_util_pkg.format_rwf(v_tui2));

  DBMS_OUTPUT.PUT_LINE('P12:');
  registrar_pkg.print_session_summary;

  registrar_pkg.reset_session;
  DBMS_OUTPUT.PUT_LINE('P13: after reset');
  registrar_pkg.print_session_summary;

  -- P14: uncomment the next line to prove PLS-00302
  -- DBMS_OUTPUT.PUT_LINE('can_enroll=' || registrar_pkg.can_enroll(1010, 103));

END;
/

ROLLBACK;

PROMPT ===== P15: after rollback =====
SELECT COUNT(*) AS enrollments_count FROM enrollments;

SELECT COUNT(*) AS test_log_rows FROM registrar_log
 WHERE logged_at >= SYSDATE - (1/24/60);

DECLARE
BEGIN
  DBMS_OUTPUT.PUT_LINE('Post-rollback session summary:');
  registrar_pkg.print_session_summary;
END;
/