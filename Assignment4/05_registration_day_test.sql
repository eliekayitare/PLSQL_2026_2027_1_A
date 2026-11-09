-- =====================================================================
-- Assignment 4
-- Script 05 
-- Semigabo Irakoze Klevis | ID: 27974
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

VARIABLE g_log_start NUMBER
EXEC SELECT NVL(MAX(log_id), 0) INTO :g_log_start FROM registrar_log;

DECLARE
    v_msg       VARCHAR2(200);
    v_enr_id    enrollments.enrollment_id%TYPE;
    v_old_gpa   students.gpa%TYPE;
    v_new_gpa   students.gpa%TYPE;
BEGIN
    -- -----------------------------------------------------------------
    -- Step 1: test conditions
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('===== STEP 1: test conditions =====');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    DBMS_OUTPUT.PUT_LINE('Student 1049 suspended (' || SQL%ROWCOUNT || ' row)');
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
    DBMS_OUTPUT.PUT_LINE('Course 115 capacity set to 3 (' || SQL%ROWCOUNT || ' row)');

    -- -----------------------------------------------------------------
    -- Step 2: the seven enrollment requests (T1-T7)
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== STEP 2: enrollment requests =====');
    FOR req IN (SELECT 'T1' AS test_no, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
                SELECT 'T2', 1001, 101 FROM dual UNION ALL
                SELECT 'T3', 1016, 110 FROM dual UNION ALL
                SELECT 'T4', 1049, 104 FROM dual UNION ALL
                SELECT 'T5', 1020, 115 FROM dual UNION ALL
                SELECT 'T6', 9999, 101 FROM dual UNION ALL
                SELECT 'T7', 1030, 999 FROM dual)
    LOOP
        pr_enroll_student(req.student_id, req.course_id, v_msg);
        DBMS_OUTPUT.PUT_LINE(req.test_no || '  ' || req.student_id || ' -> '
                             || req.course_id || ' : ' || v_msg);
    END LOOP;

    -- -----------------------------------------------------------------
    -- Step 3: scores (T8-T11)
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== STEP 3: scores =====');

    -- the new enrollment's ID comes from the table, not typed in
    SELECT enrollment_id
    INTO   v_enr_id
    FROM   enrollments
    WHERE  student_id = 1010
    AND    course_id  = 103;

    pr_record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8   enrollment ' || v_enr_id || ', 87.3 : ' || v_msg);
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T9   enrollment 3, 91.2 : ' || v_msg);
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T10  enrollment 5, 105 : ' || v_msg);
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('T11  enrollment 9999, 80 : ' || v_msg);

    -- -----------------------------------------------------------------
    -- Step 4: GPA (T12-T13)
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== STEP 4: GPA =====');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12  student 1001 : ' || TO_CHAR(v_old_gpa, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13  student 1010 : ' || TO_CHAR(v_old_gpa, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    -- -----------------------------------------------------------------
    -- Step 5: report
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== STEP 5: report =====');
    pr_course_report('Computer Science');
END;
/

-- ---------------------------------------------------------------------
-- Step 6: verification (still inside the same transaction)
-- ---------------------------------------------------------------------

-- T14: log rows written by this run, per action
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
WHERE  log_id > :g_log_start
GROUP  BY action
ORDER  BY action;

-- the full log of the run, handy for the report screenshot
SELECT log_id, action, student_id, course_id, details, logged_by,
       TO_CHAR(logged_at, 'DD-MON-YYYY HH24:MI:SS') AS logged_at
FROM   registrar_log
WHERE  log_id > :g_log_start
ORDER  BY log_id;

-- every function and procedure of the module should be VALID
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND   (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'PR\_%' ESCAPE '\')
ORDER  BY object_type, object_name;

-- ---------------------------------------------------------------------
-- Step 7: clean up (T15)
-- ---------------------------------------------------------------------
ROLLBACK;

SELECT COUNT(*) AS enrollment_rows FROM enrollments;           -- expect 75

SELECT COUNT(*) AS test_rows_left_in_log
FROM   registrar_log
WHERE  log_id > :g_log_start;                                  -- expect 0

-- and the test conditions are gone too
SELECT student_id, status FROM students WHERE student_id = 1049;   -- Active
SELECT course_id, max_students FROM courses WHERE course_id = 115; -- 35
