-- ===========================================
-- SCRIPT: 05_registration_day_test.sql
-- Purpose : Simulates a busy Registration Day
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
    v_enrollment_id NUMBER;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Step 1: Setting test conditions ---');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('--- Step 2: Enrollment Requests ---');
    FOR req IN (
        SELECT 1010 AS s_id, 103 AS c_id FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(req.s_id, req.c_id, v_message);
        DBMS_OUTPUT.PUT_LINE('Request (' || req.s_id || ', ' || req.c_id || '): ' || v_message);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- Step 3: Recording Scores ---');
    
    SELECT enrollment_id INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010 AND course_id = 103;

    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('Score 87.3 for 1010/103: ' || v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('Score 91.2 for enroll 3: ' || v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('Score 105 for enroll 5: ' || v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('Score 80 for enroll 9999: ' || v_message);

    DBMS_OUTPUT.PUT_LINE('--- Step 4: Recalculating GPAs ---');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Student 1001 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa);

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Student 1010 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa);

    DBMS_OUTPUT.PUT_LINE('--- Step 5: Course Report ---');
    pr_course_report('Computer Science');
END;
/

PROMPT --- Step 6: Verification ---
SELECT action, COUNT(*) AS total
FROM REGISTRAR_LOG
GROUP BY action
ORDER BY action;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_name;

PROMPT --- Step 7: Clean up ---
ROLLBACK;

SELECT COUNT(*) AS total_enrollments FROM enrollments;
SELECT COUNT(*) AS total_log_rows FROM REGISTRAR_LOG;