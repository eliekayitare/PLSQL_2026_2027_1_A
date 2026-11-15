SET SERVEROUTPUT ON;

DECLARE
    v_msg VARCHAR2(400);
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
    v_enrollment_id NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- STEP 1: DONE ---');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('--- STEP 2: ENROLLMENT REQUESTS ---');
    FOR r_req IN (
        SELECT 1010 AS s_id, 103 AS c_id FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(r_req.s_id, r_req.c_id, v_msg);
        DBMS_OUTPUT.PUT_LINE('Test ' || r_req.s_id || ' in ' || r_req.c_id || ': ' || v_msg);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- STEP 3: SCORES ---');
    SELECT enrollment_id INTO v_enrollment_id 
    FROM enrollments WHERE student_id = 1010 AND course_id = 103;
    pr_record_score(v_enrollment_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('Score for 1010 in 103: ' || v_msg);

    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('Score for enrollment 3: ' || v_msg);

    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('Score for enrollment 5: ' || v_msg);

    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('Score for enrollment 9999: ' || v_msg);

    DBMS_OUTPUT.PUT_LINE('--- STEP 4: GPA RECALCULATIONS ---');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('GPA for 1001: ' || v_old_gpa || ' -> ' || v_new_gpa);
    
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('GPA for 1010: ' || v_old_gpa || ' -> ' || v_new_gpa);

    DBMS_OUTPUT.PUT_LINE('--- STEP 5: COURSE REPORT ---');
    pr_course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE('--- STEP 7: CLEANUP ---');
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Transaction rolled back.');

END;
/

-- Step 6 Verification queries:
SELECT action, COUNT(*) as count FROM registrar_log GROUP BY action;
SELECT object_name, status FROM user_objects WHERE object_type IN ('FUNCTION', 'PROCEDURE');

-- Step 7 Verification queries:
SELECT COUNT(*) AS total_enrollments FROM enrollments;
SELECT COUNT(*) AS test_logs FROM registrar_log;