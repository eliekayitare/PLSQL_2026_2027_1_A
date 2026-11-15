-- =====================================================================
-- Phase 4: Registration Day Integration Test
-- Project : AUCA Registrar Module (Assignment 4)
-- Author  : Desiree Monconjay Jacobs | ID: 25902
-- Run order: after 04_batch_and_reports.sql
-- Note    : everything runs in one transaction and ends with ROLLBACK,
--           so the script can be run again and again with the same results
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 50

-- Bind variable: remembers the last log_id before the test so the
-- final check can be derived instead of hardcoded.
VARIABLE g_start_log_id NUMBER

DECLARE
    v_message VARCHAR2(200);

    v_new_enrollment_id enrollments.enrollment_id%TYPE;
    v_old_score         enrollments.score%TYPE;
    v_score_after       enrollments.score%TYPE;

    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;

    v_valid_objects   NUMBER;
    v_invalid_objects NUMBER;

BEGIN

    -- STEP 1: PREPARE TEST CONDITIONS
    DBMS_OUTPUT.PUT_LINE('===== STEP 1: TEST CONDITIONS =====');

    SELECT NVL(MAX(log_id), 0)
    INTO :g_start_log_id
    FROM registrar_log;

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Student 1049 suspended.');
    DBMS_OUTPUT.PUT_LINE('Course 115 capacity set to 3.');


    -- STEP 2: TEST SEVEN ENROLLMENT REQUESTS
    DBMS_OUTPUT.PUT_LINE('===== STEP 2: ENROLLMENT REQUESTS =====');

    FOR request_rec IN (
        SELECT 1 AS request_no, 1010 AS student_id, 103 AS course_id FROM dual
        UNION ALL
        SELECT 2, 1001, 101 FROM dual
        UNION ALL
        SELECT 3, 1016, 110 FROM dual
        UNION ALL
        SELECT 4, 1049, 104 FROM dual
        UNION ALL
        SELECT 5, 1020, 115 FROM dual
        UNION ALL
        SELECT 6, 9999, 101 FROM dual
        UNION ALL
        SELECT 7, 1030, 999 FROM dual
    )
    LOOP

        pr_enroll_student(
            request_rec.student_id,
            request_rec.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'T' || request_rec.request_no || ': ' || v_message
        );

    END LOOP;


    -- STEP 3: RECORD FOUR SCORES
    DBMS_OUTPUT.PUT_LINE('===== STEP 3: RECORD SCORES =====');

    -- Find the new enrollment ID for student 1010 in course 103.
    SELECT MAX(enrollment_id)
    INTO v_new_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
    AND course_id = 103
    AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'New enrollment ID: ' || v_new_enrollment_id
    );

    -- T8: Score 87.3 for the new enrollment.
    pr_record_score(
        v_new_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('T8: ' || v_message);

    -- T9: Score 91.2 for enrollment 3.
    pr_record_score(3, 91.2, v_message);

    DBMS_OUTPUT.PUT_LINE('T9: ' || v_message);

    -- T10: Reject score 105 for enrollment 5.
    SELECT score
    INTO v_old_score
    FROM enrollments
    WHERE enrollment_id = 5;

    pr_record_score(5, 105, v_message);

    SELECT score
    INTO v_score_after
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('T10: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(
        'Enrollment 5 score before: ' ||
        NVL(TO_CHAR(v_old_score), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Enrollment 5 score after: ' ||
        NVL(TO_CHAR(v_score_after), 'NULL')
    );

    -- T11: Try to record a score for missing enrollment 9999.
    pr_record_score(9999, 80, v_message);

    DBMS_OUTPUT.PUT_LINE('T11: ' || v_message);


    -- STEP 4: RECALCULATE TWO STUDENT GPAs
    DBMS_OUTPUT.PUT_LINE('===== STEP 4: GPA RECALCULATION =====');

    -- T12: Student 1001.
    pr_recalculate_gpa(
        1001,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'T12: Student 1001 GPA: ' ||
        TO_CHAR(v_old_gpa, 'FM0.00') ||
        ' -> ' ||
        TO_CHAR(v_new_gpa, 'FM0.00')
    );

    -- T13: Student 1010.
    pr_recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'T13: Student 1010 GPA: ' ||
        TO_CHAR(v_old_gpa, 'FM0.00') ||
        ' -> ' ||
        TO_CHAR(v_new_gpa, 'FM0.00')
    );


    -- STEP 5: COMPUTER SCIENCE COURSE REPORT
    DBMS_OUTPUT.PUT_LINE('===== STEP 5: COURSE REPORT =====');

    pr_course_report('Computer Science');


    -- STEP 6: VERIFY LOGS AND OBJECT STATUS
    DBMS_OUTPUT.PUT_LINE('===== STEP 6: LOG VERIFICATION (T14) =====');

    FOR log_rec IN (
        SELECT action, COUNT(*) AS total
        FROM registrar_log
        WHERE log_id > :g_start_log_id
        GROUP BY action
        ORDER BY action
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            log_rec.action || ': ' || log_rec.total
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----- Status of the module objects -----');

    FOR obj_rec IN (
        SELECT object_name, object_type, status
        FROM user_objects
        WHERE object_type IN ('FUNCTION', 'PROCEDURE')
        AND object_name IN (
            'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
            'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
            'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
            'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
            'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT'
        )
        ORDER BY object_type, object_name
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            RPAD(obj_rec.object_type, 10) ||
            RPAD(obj_rec.object_name, 28) ||
            obj_rec.status
        );
    END LOOP;

    SELECT COUNT(*)
    INTO v_valid_objects
    FROM user_objects
    WHERE object_type IN ('FUNCTION', 'PROCEDURE')
    AND status = 'VALID';

    SELECT COUNT(*)
    INTO v_invalid_objects
    FROM user_objects
    WHERE object_type IN ('FUNCTION', 'PROCEDURE')
    AND status = 'INVALID';

    DBMS_OUTPUT.PUT_LINE(
        'Valid functions/procedures: ' || v_valid_objects
    );

    DBMS_OUTPUT.PUT_LINE(
        'Invalid functions/procedures: ' || v_invalid_objects
    );


    -- STEP 7: ROLLBACK ALL TEST CHANGES
    DBMS_OUTPUT.PUT_LINE('===== STEP 7: CLEAN UP =====');

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('All test changes rolled back.');

EXCEPTION
    WHEN OTHERS THEN
        -- If anything fails midway, undo the partial test changes.
        DBMS_OUTPUT.PUT_LINE('TEST ABORTED: ' || SQLERRM);
        ROLLBACK;
END;
/

-- =====================================================================
-- FINAL VERIFICATION AFTER ROLLBACK (T15)
-- =====================================================================

-- Check that the enrollment count is back to 75.
SELECT COUNT(*) AS total_enrollments
FROM enrollments;

-- Check that no test log rows remain.
SELECT COUNT(*) AS test_log_rows
FROM registrar_log
WHERE log_id > :g_start_log_id;

-- Check that student 1049 is back to its original status.
SELECT student_id, status
FROM students
WHERE student_id = 1049;

-- Check that the capacity of course 115 is restored.
SELECT course_id, max_students
FROM courses
WHERE course_id = 115;