--Phase 4: Registration Day Integration Test

--================================================
--SCRIPT   : 05_registration_day_test.sql
--Purpose  : Registration Day integration test
--Params   : None
--Rules    : R1 to R9
--Author   : Eric Kayihura  ID: 29719
--================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_msg      VARCHAR2(200);
    v_eid      enrollments.enrollment_id%TYPE;
    v_old_gpa  students.gpa%TYPE;
    v_new_gpa  students.gpa%TYPE;
BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    FOR req IN (
        SELECT 1010 AS sid, 103 AS cid FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(req.sid, req.cid, v_msg);
        DBMS_OUTPUT.PUT_LINE(v_msg);
    END LOOP;

    SELECT enrollment_id INTO v_eid 
    FROM enrollments 
    WHERE student_id = 1010 AND course_id = 103;
    
    pr_record_score(v_eid, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE(TO_CHAR(v_old_gpa, '0.00') || ' -> ' || TO_CHAR(v_new_gpa, '0.00'));

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE(TO_CHAR(v_old_gpa, '0.00') || ' -> ' || TO_CHAR(v_new_gpa, '0.00'));

    pr_course_report('Computer Science');
END;
/

SELECT action, COUNT(*) AS row_count 
FROM registrar_log 
GROUP BY action 
ORDER BY action;

SELECT object_name, object_type, status 
FROM user_objects 
WHERE object_type IN ('FUNCTION', 'PROCEDURE') 
ORDER BY object_type, object_name;

ROLLBACK;

SELECT COUNT(*) AS enrollment_count FROM enrollments;
SELECT COUNT(*) AS log_count FROM registrar_log;