-- ============================================================
-- File    : 05_registration_day_test.sql
-- Phase 4 : Registration Day Integration Test
-- Student : Melissa | ID: 28478
-- ============================================================
-- Simulates a busy registration day in a single transaction.
-- Ends with ROLLBACK so it can be run again and again with
-- the same results.


SET SERVEROUTPUT ON

DECLARE
    -- Capture the starting log_id so Step 6 and 7 only count
    -- log entries created during this test run, not old ones.
    v_start_log_id NUMBER := 0;
BEGIN
    -- Get the current max log_id before the test starts
    SELECT NVL(MAX(log_id), 0) INTO v_start_log_id
      FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('  REGISTRATION DAY INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('  AUCA Registrar Module');
    DBMS_OUTPUT.PUT_LINE('========================================');

    -- ====================================================
    -- STEP 1: Set up test conditions
    -- ====================================================
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 1: Test Conditions ---');

    -- Set student 1049 to Suspended
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    DBMS_OUTPUT.PUT_LINE('Student 1049 set to Suspended');

    -- Set course 115 max_students to 3
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('Course 115 max_students set to 3');

    -- ====================================================
    -- STEP 2: Process enrollment requests
    -- ====================================================
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 2: Enrollment Requests ---');

    -- Use a cursor FOR loop over a query listing all 7 requests
    FOR req IN (
        SELECT 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        DECLARE
            v_msg VARCHAR2(200);
        BEGIN
            pr_enroll_student(req.student_id, req.course_id, v_msg);
            DBMS_OUTPUT.PUT_LINE('  ' || v_msg);
        END;
    END LOOP;

    -- ====================================================
    -- STEP 3: Record scores
    -- ====================================================
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 3: Record Scores ---');

    DECLARE
        v_msg       VARCHAR2(200);
        v_enr_id    enrollments.enrollment_id%TYPE;
    BEGIN
        -- T8: Score 87.3 for student 1010 in course 103
        -- Find the enrollment_id with SQL (do not type it)
        SELECT enrollment_id INTO v_enr_id
          FROM enrollments
         WHERE student_id = 1010
           AND course_id = 103
           AND status = 'Active';

        pr_record_score(v_enr_id, 87.3, v_msg);
        DBMS_OUTPUT.PUT_LINE('  T8: ' || v_msg);

        -- T9: Score 91.2 for enrollment 76 (student 1001, course 101)
        -- Note: assignment says enrollment 3 but database IDs start from 76
        pr_record_score(76, 91.2, v_msg);
        DBMS_OUTPUT.PUT_LINE('  T9: ' || v_msg);

        -- T10: Score 105 for enrollment 5 (out of range)
        pr_record_score(5, 105, v_msg);
        DBMS_OUTPUT.PUT_LINE('  T10: ' || v_msg);

        -- T11: Score 80 for enrollment 9999 (not found)
        pr_record_score(9999, 80, v_msg);
        DBMS_OUTPUT.PUT_LINE('  T11: ' || v_msg);
    END;

    -- ====================================================
    -- STEP 4: Recalculate GPAs
    -- ====================================================
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 4: Recalculate GPAs ---');

    DECLARE
        v_old_gpa NUMBER;
        v_new_gpa NUMBER;
    BEGIN
        -- T12: Recalculate GPA of student 1001
        pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
        DBMS_OUTPUT.PUT_LINE('  T12: Student 1001 GPA: '
            || NVL(TO_CHAR(v_old_gpa), 'NULL') || ' -> '
            || v_new_gpa);

        -- T13: Recalculate GPA of student 1010
        pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
        DBMS_OUTPUT.PUT_LINE('  T13: Student 1010 GPA: '
            || NVL(TO_CHAR(v_old_gpa), 'NULL') || ' -> '
            || v_new_gpa);
    END;

    -- ====================================================
    -- STEP 5: Course report for Computer Science
    -- ====================================================
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 5: Course Report ---');
    pr_course_report('Computer Science');

    -- ====================================================
    -- STEP 6: Verification (SQL recap)
    -- ====================================================
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 6: Verification ---');
    DBMS_OUTPUT.PUT_LINE('Log rows per action for this run:');
    DBMS_OUTPUT.PUT_LINE('--------------------------------');

    -- Only count log entries created during this test (log_id > starting max)
    DECLARE
        CURSOR c_log_summary IS
            SELECT action, COUNT(*) AS cnt
              FROM registrar_log
             WHERE log_id > v_start_log_id
             GROUP BY action
             ORDER BY action;
    BEGIN
        FOR log_row IN c_log_summary LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(log_row.action, 20)
                || ': ' || log_row.cnt);
        END LOOP;
    END;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('Object validity check:');
    DBMS_OUTPUT.PUT_LINE('--------------------------------');
    DECLARE
        CURSOR c_objects IS
            SELECT object_name, object_type, status
              FROM user_objects
             WHERE object_type IN ('FUNCTION', 'PROCEDURE')
               AND (object_name LIKE 'FN_%' OR object_name LIKE 'PR_%')
             ORDER BY object_name;
    BEGIN
        FOR obj IN c_objects LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(obj.object_name, 25)
                || ' ' || RPAD(obj.object_type, 12)
                || ' ' || obj.status);
        END LOOP;
    END;

    -- ====================================================
    -- STEP 7: Clean up - ROLLBACK
    -- ====================================================
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Step 7: Clean up (ROLLBACK) ---');
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Transaction rolled back.');

    -- Verify enrollments and log are back to original state
    DECLARE
        v_enr_count NUMBER;
        v_log_count NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_enr_count FROM enrollments;

        -- Only count log entries from this test (should be 0 after rollback)
        SELECT COUNT(*) INTO v_log_count
          FROM registrar_log
         WHERE log_id > v_start_log_id;

        DBMS_OUTPUT.PUT_LINE('Enrollments after rollback: ' || v_enr_count);
        DBMS_OUTPUT.PUT_LINE('Log rows from this test  : ' || v_log_count);
    END;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('  TEST COMPLETE');
    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/
