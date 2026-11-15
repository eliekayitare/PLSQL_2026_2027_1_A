SET SERVEROUTPUT ON
-- remember the highest log_id before the run so we only count this run's rows
COLUMN base NEW_VALUE v_base NOPRINT
SELECT NVL(MAX(log_id), 0) AS base FROM registrar_log;
 
DECLARE
    v_msg     VARCHAR2(400);
    v_enr_id  enrollments.enrollment_id%TYPE;
    v_old     students.gpa%TYPE;
    v_new     students.gpa%TYPE;
    v_tn      NUMBER := 0;
BEGIN
    -- Step 1: test conditions
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id = 115;
 
    -- Step 2: enrollment requests
    DBMS_OUTPUT.PUT_LINE('--- Step 2: enrollment requests ---');
    FOR r IN (SELECT 1010 sid, 103 cid FROM dual UNION ALL
              SELECT 1001, 101 FROM dual UNION ALL
              SELECT 1016, 110 FROM dual UNION ALL
              SELECT 1049, 104 FROM dual UNION ALL
              SELECT 1020, 115 FROM dual UNION ALL
              SELECT 9999, 101 FROM dual UNION ALL
              SELECT 1030, 999 FROM dual)
    LOOP
        v_tn := v_tn + 1;
        pr_enroll_student(r.sid, r.cid, v_msg);
        DBMS_OUTPUT.PUT_LINE('T' || v_tn || ' (' || r.sid || ' in ' || r.cid || '): ' || v_msg);
    END LOOP;
 
    -- Step 3: scores
    DBMS_OUTPUT.PUT_LINE('--- Step 3: scores ---');
    SELECT enrollment_id INTO v_enr_id
      FROM enrollments
     WHERE student_id = 1010 AND course_id = 103;
 
    pr_record_score(v_enr_id, 87.3, v_msg);  DBMS_OUTPUT.PUT_LINE('T8 : ' || v_msg);
    pr_record_score(3,        91.2, v_msg);  DBMS_OUTPUT.PUT_LINE('T9 : ' || v_msg);
    pr_record_score(5,        105,  v_msg);  DBMS_OUTPUT.PUT_LINE('T10: ' || v_msg);
    pr_record_score(9999,     80,   v_msg);  DBMS_OUTPUT.PUT_LINE('T11: ' || v_msg);
 
    -- Step 4: GPA
    DBMS_OUTPUT.PUT_LINE('--- Step 4: GPA ---');
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('T12: student 1001 GPA ' || v_old || ' -> ' || v_new);
    pr_recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('T13: student 1010 GPA ' || v_old || ' -> ' || v_new);
 
    -- Step 5: report
    DBMS_OUTPUT.PUT_LINE('--- Step 5: report ---');
    pr_course_report('Computer Science');
END;
/

-- Step 6: verification (still inside the same transaction)
SELECT action, COUNT(*) AS rows_this_run
  FROM registrar_log
 WHERE log_id > &v_base
 GROUP BY action
 ORDER BY action;
 
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;
 
 -- Step 7: clean up
ROLLBACK;
 
SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;           -- expect 75
SELECT COUNT(*) AS test_log_rows_left FROM registrar_log WHERE log_id > &v_base;  -- expect 0