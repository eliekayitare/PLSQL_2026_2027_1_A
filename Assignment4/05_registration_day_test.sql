SET SERVEROUTPUT ON ;

SELECT COUNT(*) AS enrollments_before FROM enrollments;
SELECT COUNT(*) AS log_rows_before    FROM registrar_log;

DECLARE
  v_msg   VARCHAR2(400);
  v_enr   enrollments.enrollment_id%TYPE;
  v_old   students.gpa%TYPE;
  v_new   students.gpa%TYPE;
BEGIN
  -- STEP 1: test conditions
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

  -- STEP 2: seven enrollment requests via a cursor FOR loop
  DBMS_OUTPUT.PUT_LINE('--- Step 2: enrollment requests ---');
  FOR r IN (SELECT 1010 AS sid, 103 AS cid FROM dual UNION ALL
            SELECT 1001, 101 FROM dual UNION ALL
            SELECT 1016, 110 FROM dual UNION ALL
            SELECT 1049, 104 FROM dual UNION ALL
            SELECT 1020, 115 FROM dual UNION ALL
            SELECT 9999, 101 FROM dual UNION ALL
            SELECT 1030, 999 FROM dual)
  LOOP
    pr_enroll_student(r.sid, r.cid, v_msg);
    DBMS_OUTPUT.PUT_LINE('Student ' || r.sid || ' in ' || r.cid || ' -> ' || v_msg);
  END LOOP;

  -- STEP 3: scores
  DBMS_OUTPUT.PUT_LINE('--- Step 3: scores ---');
  SELECT enrollment_id INTO v_enr
  FROM   enrollments
  WHERE  student_id = 1010 AND course_id = 103 AND status = 'Active';

  pr_record_score(v_enr, 87.3, v_msg); DBMS_OUTPUT.PUT_LINE('1010 in 103  : ' || v_msg);
  pr_record_score(3,     91.2, v_msg); DBMS_OUTPUT.PUT_LINE('Enrollment 3 : ' || v_msg);
  pr_record_score(5,    105,   v_msg); DBMS_OUTPUT.PUT_LINE('Enrollment 5 : ' || v_msg);
  pr_record_score(9999,  80,   v_msg); DBMS_OUTPUT.PUT_LINE('Enrollment 9999: ' || v_msg);

  -- STEP 4: GPA
  DBMS_OUTPUT.PUT_LINE('--- Step 4: GPA ---');
  pr_recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('Student 1001: ' || v_old || ' -> ' || v_new);
  pr_recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('Student 1010: ' || v_old || ' -> ' || v_new);

  -- STEP 5: report
  DBMS_OUTPUT.PUT_LINE('--- Step 5: report ---');
  pr_course_report('Computer Science');
END;
/

-- STEP 6: verification (same transaction, no COMMIT)
SELECT action, COUNT(*) AS rows_this_run
FROM   registrar_log
GROUP  BY action
ORDER  BY action;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION','PROCEDURE')
ORDER  BY object_type, object_name;

-- STEP 7: clean up
ROLLBACK;

SELECT COUNT(*) AS enrollments_after FROM enrollments;
SELECT COUNT(*) AS log_rows_after    FROM registrar_log;