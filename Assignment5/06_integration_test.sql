-- INSY 8311 | Assignment 5 Phase 5. Run after scripts 01-05 in SQL Developer.
-- Test DML, logs and package state are rolled back; sequence values are not.
SET SERVEROUTPUT ON SIZE UNLIMITED
PROMPT === Assignment 5 integration test ===
DECLARE
    v_message VARCHAR2(400);
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_score_before enrollments.score%TYPE;
    v_score_after enrollments.score%TYPE;
    v_log_boundary NUMBER;
BEGIN
    SELECT NVL(MAX(log_id), 0) INTO v_log_boundary FROM registrar_log;
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('P1');
    registrar_pkg.enroll_student(1010, 103, v_message); DBMS_OUTPUT.PUT_LINE(v_message);
    SELECT enrollment_id INTO v_enrollment_id FROM enrollments
      WHERE student_id = 1010 AND course_id = 103 AND status = 'Active'
      ORDER BY enrollment_id DESC FETCH FIRST 1 ROW ONLY;

    DBMS_OUTPUT.PUT_LINE('P2');
    registrar_pkg.enroll_student(1001, 'CS101', v_message); DBMS_OUTPUT.PUT_LINE(v_message);
    DBMS_OUTPUT.PUT_LINE('P3');
    registrar_pkg.enroll_student(1016, 'CS501', v_message); DBMS_OUTPUT.PUT_LINE(v_message);
    DBMS_OUTPUT.PUT_LINE('P4');
    registrar_pkg.enroll_student(1049, 104, v_message); DBMS_OUTPUT.PUT_LINE(v_message);
    DBMS_OUTPUT.PUT_LINE('P5');
    registrar_pkg.enroll_student(1020, 'ENG101', v_message); DBMS_OUTPUT.PUT_LINE(v_message);
    DBMS_OUTPUT.PUT_LINE('P6');
    registrar_pkg.enroll_student(1030, 'XX999', v_message); DBMS_OUTPUT.PUT_LINE(v_message);

    DBMS_OUTPUT.PUT_LINE('P7 seats_left(103)=' || reg_util_pkg.seats_left(103)
        || '; seats_left(CS202)=' || reg_util_pkg.seats_left('CS202'));
    DBMS_OUTPUT.PUT_LINE('P8');
    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message); DBMS_OUTPUT.PUT_LINE(v_message);
    DBMS_OUTPUT.PUT_LINE('P9');
    SELECT score INTO v_score_before FROM enrollments WHERE enrollment_id = 5;
    registrar_pkg.record_score(5, 105, v_message);
    SELECT score INTO v_score_after FROM enrollments WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE(v_message || '; score before=' || NVL(TO_CHAR(v_score_before), 'NULL')
        || ', after=' || NVL(TO_CHAR(v_score_after), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('P10');
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('GPA ' || NVL(TO_CHAR(v_old_gpa, 'FM990.00'), 'NULL')
        || ' -> ' || NVL(TO_CHAR(v_new_gpa, 'FM990.00'), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('P11');
    DBMS_OUTPUT.PUT_LINE('1001: ' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
        || '; 1010: ' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));
    DBMS_OUTPUT.PUT_LINE('P12'); registrar_pkg.print_session_summary;

    -- P14 is intentionally attempted separately, then commented out:
    -- EXEC registrar_pkg.can_enroll(1010, 103);
    -- Expected SQL Developer error: PLS-00302 (CAN_ENROLL is private).

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('P15 after rollback');
    DECLARE v_count PLS_INTEGER;
    BEGIN
        SELECT COUNT(*) INTO v_count FROM enrollments;
        DBMS_OUTPUT.PUT_LINE('Enrollment rows: ' || v_count || ' (expected 75)');
        SELECT COUNT(*) INTO v_count FROM registrar_log WHERE log_id > v_log_boundary;
        DBMS_OUTPUT.PUT_LINE('Test log rows: ' || v_count || ' (expected 0)');
    END;
    DBMS_OUTPUT.PUT_LINE('Post-rollback package state before reset_session:');
    registrar_pkg.print_session_summary;
    DBMS_OUTPUT.PUT_LINE('P13 reset_session, then summary');
    registrar_pkg.reset_session; registrar_pkg.print_session_summary;
EXCEPTION WHEN OTHERS THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Test stopped and rolled back: ' || SQLERRM);
    RAISE;
END;
/

-- README Q3: ROLLBACK restores table data but does not restore PL/SQL package
-- variables. The post-rollback, pre-reset summary keeps the test counters; P13
-- then resets them explicitly.
