-- ===========================================
-- STEP 1: Test conditions
-- ===========================================
BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
    DBMS_OUTPUT.PUT_LINE('STEP 1: student 1049 suspended, course 115 capacity set to 3');
END;
/

-- ===========================================
-- STEP 2: Seven enrollment requests (T1-T7)
-- ===========================================
DECLARE
    v_msg VARCHAR2(200);
BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 2: enrollment requests');
    FOR r IN (SELECT 'T1' AS test_id, 1010 AS student_id, 103 AS course_id FROM dual
              UNION ALL SELECT 'T2', 1001, 101 FROM dual
              UNION ALL SELECT 'T3', 1016, 110 FROM dual
              UNION ALL SELECT 'T4', 1049, 104 FROM dual
              UNION ALL SELECT 'T5', 1020, 115 FROM dual
              UNION ALL SELECT 'T6', 9999, 101 FROM dual
              UNION ALL SELECT 'T7', 1030, 999 FROM dual)
    LOOP
        pr_enroll_student(r.student_id, r.course_id, v_msg);
        DBMS_OUTPUT.PUT_LINE(r.test_id || ': ' || v_msg);
    END LOOP;
END;
/

-- ===========================================
-- STEP 3: Scores (T8-T11)
-- ===========================================
DECLARE
    v_msg    VARCHAR2(200);
    v_enr_id enrollments.enrollment_id%TYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 3: scores');

    -- find the new enrollment of 1010 in 103 with SQL (not typed)
    SELECT enrollment_id INTO v_enr_id
    FROM   enrollments
    WHERE  student_id = 1010 AND course_id = 103;

    pr_record_score(v_enr_id, 87.3, v_msg);  DBMS_OUTPUT.PUT_LINE('T8:  ' || v_msg);
    pr_record_score(3,        91.2, v_msg);  DBMS_OUTPUT.PUT_LINE('T9:  ' || v_msg);
    pr_record_score(5,        105,  v_msg);  DBMS_OUTPUT.PUT_LINE('T10: ' || v_msg);
    pr_record_score(9999,     80,   v_msg);  DBMS_OUTPUT.PUT_LINE('T11: ' || v_msg);
END;
/


-- ===========================================
-- STEP 4: GPA recalculation (T12-T13)
-- ===========================================
DECLARE
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 4: GPA');
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('T12: student 1001  ' || v_old || ' -> ' || v_new);
    pr_recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('T13: student 1010  ' || v_old || ' -> ' || v_new);
END;
/

-- ===========================================
-- STEP 5: Report
-- ===========================================
BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 5: report');
    pr_course_report('Computer Science');
END;
/


-- ===========================================
-- STEP 6: Verification (SQL)
-- ===========================================
-- T14: log rows per action for this run
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
WHERE  log_id > :v_base
GROUP BY action
ORDER BY action;

-- all functions and procedures must be VALID
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND   (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'PR\_%' ESCAPE '\')
ORDER BY object_type, object_name;


-- ===========================================
-- STEP 7: Clean up (T15)
-- ===========================================
ROLLBACK;

SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;      -- expect 75
SELECT COUNT(*) AS test_log_rows_after_rollback
FROM   registrar_log WHERE log_id > :v_base;  