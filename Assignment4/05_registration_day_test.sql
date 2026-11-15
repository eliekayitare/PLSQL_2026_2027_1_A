-- ===========================================
-- PHASE 4: Registration Day integration test
-- Everything runs in one transaction and ends with ROLLBACK,
-- so the script can be run again and again with the same results.
-- Run with "Run Script (F5)" in ONE session. Never COMMIT here.
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  v_msg VARCHAR2(200);
  v_eid enrollments.enrollment_id%TYPE;
  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
BEGIN
  -- Step 1: test conditions
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id = 115;

  -- Step 2: the seven enrollment requests (cursor FOR loop over a query that lists them)
  FOR r IN (SELECT 'T1' t, 1010 sid, 103 cid FROM dual UNION ALL
            SELECT 'T2', 1001, 101 FROM dual UNION ALL
            SELECT 'T3', 1016, 110 FROM dual UNION ALL
            SELECT 'T4', 1049, 104 FROM dual UNION ALL
            SELECT 'T5', 1020, 115 FROM dual UNION ALL
            SELECT 'T6', 9999, 101 FROM dual UNION ALL
            SELECT 'T7', 1030, 999 FROM dual)
  LOOP
    pr_enroll_student(r.sid, r.cid, v_msg);
    DBMS_OUTPUT.PUT_LINE(r.t || ': ' || v_msg);
  END LOOP;

  -- Step 3: scores (the new enrollment_id is found with SQL, not typed)
  SELECT enrollment_id INTO v_eid
  FROM   enrollments
  WHERE  student_id = 1010 AND course_id = 103;

  pr_record_score(v_eid, 87.3, v_msg); DBMS_OUTPUT.PUT_LINE('T8 : ' || v_msg);
  pr_record_score(3,     91.2, v_msg); DBMS_OUTPUT.PUT_LINE('T9 : ' || v_msg);
  pr_record_score(5,     105,  v_msg); DBMS_OUTPUT.PUT_LINE('T10: ' || v_msg);
  pr_record_score(9999,  80,   v_msg); DBMS_OUTPUT.PUT_LINE('T11: ' || v_msg);

  -- Step 4: GPA
  pr_recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T12: GPA 1001: ' || v_old || ' -> ' || v_new);
  pr_recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T13: GPA 1010: ' || v_old || ' -> ' || v_new);

  -- Step 5: report
  pr_course_report('Computer Science');
END;
/

-- Step 6: verification (same session and transaction, so uncommitted rows are visible)
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
GROUP BY action
ORDER BY action;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

-- Step 7: clean up
ROLLBACK;

SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;    -- expect 75
SELECT COUNT(*) AS log_rows_after_rollback    FROM registrar_log;  -- expect 0
