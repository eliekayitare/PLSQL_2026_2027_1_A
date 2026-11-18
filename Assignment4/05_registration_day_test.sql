-- ===========================================
-- PHASE 4: Registration Day Integration Test
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================
-- One anonymous block, one transaction. There is no COMMIT anywhere
-- and the block ends with ROLLBACK, so it can be run again and again
-- with the same results. Enrollments and scores go through the
-- module's own procedures; plain UPDATE statements are used only to
-- set up the test conditions in Step 1.

SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  -- The seven enrollment requests, listed by a query on dual
  CURSOR c_requests IS
    SELECT 1 AS test_no, 1010 AS student_id, 103 AS course_id,
           'Enrolled' AS expected FROM dual
    UNION ALL SELECT 2, 1001, 101, 'Rejected: ALREADY ENROLLED' FROM dual
    UNION ALL SELECT 3, 1016, 110, 'Rejected: GPA TOO LOW' FROM dual
    UNION ALL SELECT 4, 1049, 104, 'Rejected: STUDENT NOT ACTIVE' FROM dual
    UNION ALL SELECT 5, 1020, 115, 'Rejected: COURSE FULL' FROM dual
    UNION ALL SELECT 6, 9999, 101, 'Rejected: STUDENT NOT FOUND' FROM dual
    UNION ALL SELECT 7, 1030, 999, 'Rejected: COURSE NOT FOUND' FROM dual
    ORDER BY 1;

  v_start         DATE := SYSDATE;
  v_msg           VARCHAR2(200);
  v_enr_before    NUMBER;
  v_enr_after     NUMBER;
  v_status_before students.status%TYPE;
  v_status_after  students.status%TYPE;
  v_max_before    courses.max_students%TYPE;
  v_max_after     courses.max_students%TYPE;
  v_score_before  enrollments.score%TYPE;
  v_score_after   enrollments.score%TYPE;
  v_enrollment_id enrollments.enrollment_id%TYPE;
  v_old_gpa       students.gpa%TYPE;
  v_new_gpa       students.gpa%TYPE;
  v_total         NUMBER := 0;
  v_valid         NUMBER := 0;
  v_log_left      NUMBER;
BEGIN
  -- Snapshot of the data before the test
  SELECT COUNT(*) INTO v_enr_before FROM enrollments;
  SELECT status INTO v_status_before FROM students WHERE student_id = 1049;
  SELECT max_students INTO v_max_before FROM courses WHERE course_id = 115;
  SELECT score INTO v_score_before FROM enrollments WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('Enrollments before the test: ' || v_enr_before);

  -- Step 1: test conditions
  DBMS_OUTPUT.PUT_LINE('--- Step 1: test conditions ---');
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses SET max_students = 3 WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('Student 1049 is now Suspended; course 115 has 3 seats');

  -- Step 2: cursor FOR loop over the requests. The expected text is
  -- compared with the message each call returns.
  DBMS_OUTPUT.PUT_LINE('--- Step 2: enrollment requests ---');
  FOR v_req IN c_requests LOOP
    pr_enroll_student(v_req.student_id, v_req.course_id, v_msg);
    DBMS_OUTPUT.PUT_LINE('T' || v_req.test_no || ' | ' || v_msg || ' | ' ||
      CASE WHEN v_msg LIKE v_req.expected || '%' THEN 'PASS' ELSE 'FAIL' END);
  END LOOP;

  -- Step 3: scores. The new enrollment's ID is found with SQL.
  DBMS_OUTPUT.PUT_LINE('--- Step 3: scores ---');
  BEGIN
    SELECT enrollment_id INTO v_enrollment_id
    FROM   enrollments
    WHERE  student_id = 1010 AND course_id = 103;
    pr_record_score(v_enrollment_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8 | ' || v_msg);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('T8 | FAIL: the new enrollment was not found');
  END;

  pr_record_score(3, 91.2, v_msg);
  DBMS_OUTPUT.PUT_LINE('T9 | ' || v_msg);

  pr_record_score(5, 105, v_msg);
  SELECT score INTO v_score_after FROM enrollments WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('T10 | ' || v_msg || ' | score before ' ||
                       v_score_before || ', after ' || v_score_after);

  pr_record_score(9999, 80, v_msg);
  DBMS_OUTPUT.PUT_LINE('T11 | ' || v_msg);

  -- Step 4: GPA recalculation
  DBMS_OUTPUT.PUT_LINE('--- Step 4: GPA ---');
  pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('T12 | GPA of 1001: ' || TO_CHAR(v_old_gpa, 'FM0.00') ||
                       ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
  pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('T13 | GPA of 1010: ' || TO_CHAR(v_old_gpa, 'FM0.00') ||
                       ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

  -- Step 5: report
  DBMS_OUTPUT.PUT_LINE('--- Step 5: report ---');
  pr_course_report('Computer Science');

  -- Step 6: verification with SQL
  DBMS_OUTPUT.PUT_LINE('--- Step 6: log rows per action for this run ---');
  FOR v_row IN (SELECT action, COUNT(*) AS cnt
                FROM   registrar_log
                WHERE  logged_at >= v_start
                GROUP BY action
                ORDER BY action) LOOP
    DBMS_OUTPUT.PUT_LINE('T14 | ' || RPAD(v_row.action, 18) || v_row.cnt);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('--- Step 6: status of my functions and procedures ---');
  FOR v_obj IN (SELECT object_type, object_name, status
                FROM   user_objects
                WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
                AND   (object_name LIKE 'FN\_%' ESCAPE '\'
                       OR object_name LIKE 'PR\_%' ESCAPE '\')
                ORDER BY object_type, object_name) LOOP
    v_total := v_total + 1;
    IF v_obj.status = 'VALID' THEN
      v_valid := v_valid + 1;
    END IF;
    DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_obj.object_type, 11) ||
                         RPAD(v_obj.object_name, 28) || v_obj.status);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Objects: ' || v_total || ', VALID: ' || v_valid);

  -- Step 7: clean up, then prove the data is back to its original state
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('--- Step 7: after ROLLBACK ---');

  SELECT COUNT(*) INTO v_enr_after FROM enrollments;
  SELECT status INTO v_status_after FROM students WHERE student_id = 1049;
    SELECT max_students INTO v_max_after FROM courses WHERE course_id = 115;
  SELECT COUNT(*) INTO v_log_left
  FROM   registrar_log
  WHERE  logged_at >= v_start;

  DBMS_OUTPUT.PUT_LINE('T15 | Enrollments: before ' || v_enr_before ||
                       ', after ' || v_enr_after || ' | ' ||
                       CASE WHEN v_enr_after = v_enr_before
                            THEN 'PASS' ELSE 'FAIL' END);
  DBMS_OUTPUT.PUT_LINE('Student 1049 status: before ' || v_status_before ||
                       ', after ' || v_status_after);
  DBMS_OUTPUT.PUT_LINE('Course 115 max_students: before ' || v_max_before ||
                       ', after ' || v_max_after);
  DBMS_OUTPUT.PUT_LINE('Test rows left in REGISTRAR_LOG: ' || v_log_left);
END;
/

-- Step 7 (SQL proof): the tables are back to their original state
SELECT COUNT(*) AS enrollments_now FROM enrollments;
SELECT COUNT(*) AS log_rows_now    FROM registrar_log;