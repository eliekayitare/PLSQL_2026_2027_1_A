SET SERVEROUTPUT ON;

-- ===========================================
-- REGISTRATION DAY TEST (Phase 4)
-- Purpose : proves the Registrar Module applies R1-R9 in one transaction that is rolled back
-- Rules   : R1-R9 (R9: the test script, not the module, decides to ROLLBACK)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The log must be empty before the run, so the Step 6 counts show only this run.
SELECT COUNT(*) AS log_rows_before_test FROM registrar_log;

-- Steps 1 to 5 run in one block. If anything fails, the handler prints the error
-- and the ROLLBACK in Step 7 below still undoes the work.
DECLARE
    v_msg     VARCHAR2(400);
    v_enr_id  enrollments.enrollment_id%TYPE;
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== STEP 1: test conditions =====');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
    DBMS_OUTPUT.PUT_LINE('Student 1049 suspended; course 115 limited to 3 seats');

    DBMS_OUTPUT.PUT_LINE('===== STEP 2: enrollment requests =====');
    FOR req IN (SELECT 'T1' AS test_id, 1010 AS student_id, 103 AS course_id FROM dual
                UNION ALL SELECT 'T2', 1001, 101 FROM dual
                UNION ALL SELECT 'T3', 1016, 110 FROM dual
                UNION ALL SELECT 'T4', 1049, 104 FROM dual
                UNION ALL SELECT 'T5', 1020, 115 FROM dual
                UNION ALL SELECT 'T6', 9999, 101 FROM dual
                UNION ALL SELECT 'T7', 1030, 999 FROM dual) LOOP
        pr_enroll_student(req.student_id, req.course_id, v_msg);
        DBMS_OUTPUT.PUT_LINE(req.test_id || ' | Enroll ' || req.student_id || ' in ' || req.course_id
                             || ' -> ' || v_msg);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('===== STEP 3: scores =====');
    -- the enrollment created by T1 is found with SQL, not typed
    SELECT enrollment_id
    INTO   v_enr_id
    FROM   enrollments
    WHERE  student_id = 1010
    AND    course_id  = 103;

    pr_record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8  | Score 87.3 for 1010 in 103 -> ' || v_msg);
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T9  | Score 91.2 for enrollment 3 -> ' || v_msg);
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T10 | Score 105 for enrollment 5 -> ' || v_msg);
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('T11 | Score 80 for enrollment 9999 -> ' || v_msg);

    DBMS_OUTPUT.PUT_LINE('===== STEP 4: GPA recalculation =====');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12 | Student 1001: ' || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13 | Student 1010: ' || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    DBMS_OUTPUT.PUT_LINE('===== STEP 5: Computer Science report =====');
    pr_course_report('Computer Science');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('TEST ABORTED: ' || SQLERRM);
END;
/

-- STEP 6 (SQL recap): verification before the rollback.
-- T14: number of log rows per action for this run
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
GROUP BY action
ORDER BY action;

-- All functions and procedures of the module must be VALID
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND   (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'PR\_%' ESCAPE '\')
ORDER BY object_type, object_name;

-- STEP 7: clean up. ROLLBACK undoes the test conditions, enrollments, scores, GPAs and log rows.
ROLLBACK;

-- T15: proof that everything is back to normal
SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) AS log_rows_after_rollback    FROM registrar_log;
SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT course_id, max_students FROM courses WHERE course_id = 115;
