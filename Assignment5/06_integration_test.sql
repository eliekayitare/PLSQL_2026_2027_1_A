-- ===========================================================
-- FILE   : 06_integration_test.sql
-- PHASE  : 5
-- AUTHOR : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 200

DECLARE
    v_msg     VARCHAR2(400);
    v_old     NUMBER;
    v_new     NUMBER;
    v_enr_id  enrollments.enrollment_id%TYPE;
    v_count   NUMBER;
BEGIN
    
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('=== Preparing Test Conditions ===');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3         WHERE course_id  = 115;

    DBMS_OUTPUT.PUT_LINE('=== Running Tests ===');
    
    -- P1
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_msg);
    
    -- P2
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_msg);
    
    -- P3
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_msg);
    
    -- P4
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_msg);
    
    -- P5
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_msg);
    
    -- P6
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_msg);
    
    -- P7
    DBMS_OUTPUT.PUT_LINE('P7: seats_left(103)=' || reg_util_pkg.seats_left(103) || 
                         ', seats_left(''CS202'')=' || reg_util_pkg.seats_left('CS202'));
    
    -- P8
    SELECT enrollment_id INTO v_enr_id FROM enrollments 
    WHERE student_id = 1010 AND course_id = 103;
    registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8: ' || v_msg);
    
    -- P9
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9: ' || v_msg);
    
    -- P10
    registrar_pkg.recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('P10: ' || v_old || ' -> ' || v_new);
    
    -- P11
    DBMS_OUTPUT.PUT_LINE('P11: Tuition 1001=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) ||
                         ', Tuition 1010=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));
    
    -- P12
    DBMS_OUTPUT.PUT_LINE('=== P12: Session Summary ===');
    registrar_pkg.print_session_summary;
    
    -- P15 
    DBMS_OUTPUT.PUT_LINE('=== P15: Rollback and Verify ===');
    ROLLBACK;
    
    SELECT COUNT(*) INTO v_count FROM enrollments;
    DBMS_OUTPUT.PUT_LINE('Enrollments after rollback: ' || v_count);
    
    SELECT COUNT(*) INTO v_count FROM registrar_log;
    DBMS_OUTPUT.PUT_LINE('Log rows after rollback: ' || v_count);

    -- README Question 3
    DBMS_OUTPUT.PUT_LINE('=== Post-Rollback Summary (Counters DO NOT reset) ===');
    registrar_pkg.print_session_summary;
    
    -- P13 
    DBMS_OUTPUT.PUT_LINE('=== P13: Reset and Summary ===');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/