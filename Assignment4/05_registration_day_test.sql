
-- =========================================================
-- Assignment 4: AUCA Registrar Module
-- File: 05_registration_day_test.sql
-- Phase 4: Registration Day Integration Test
-- =========================================================

SET SERVEROUTPUT ON;

-- Remember the last log ID before this test.
VARIABLE v_start_log_id NUMBER;

BEGIN
    SELECT NVL(MAX(log_id), 0)
    INTO :v_start_log_id
    FROM registrar_log;
END;
/

-- =========================================================
-- REGISTRATION DAY TEST
-- All changes are rolled back at the end.
-- =========================================================

DECLARE
    v_message       VARCHAR2(400);
    v_enrollment_id enrollments.enrollment_id%TYPE;

    v_old_gpa       students.gpa%TYPE;
    v_new_gpa       students.gpa%TYPE;

BEGIN
    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('AUCA REGISTRATION DAY TEST');
    DBMS_OUTPUT.PUT_LINE('======================================');

    -- STEP 1: Prepare test conditions.
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('STEP 1: Test conditions prepared.');

    -- STEP 2: Process seven enrollment requests.
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 2: ENROLLMENT REQUESTS');

    FOR request_rec IN (
        SELECT 1010 AS student_id, 103 AS course_id FROM dual
        UNION ALL
        SELECT 1001, 101 FROM dual
        UNION ALL
        SELECT 1016, 110 FROM dual
        UNION ALL
        SELECT 1049, 104 FROM dual
        UNION ALL
        SELECT 1020, 115 FROM dual
        UNION ALL
        SELECT 9999, 101 FROM dual
        UNION ALL
        SELECT 1030, 999 FROM dual
    )
    LOOP
        pr_enroll_student(
            request_rec.student_id,
            request_rec.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(v_message);
    END LOOP;

    -- STEP 3: Record scores.
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 3: RECORD SCORES');

    -- Find the new enrollment for student 1010 in course 103.
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active'
      AND enrollment_date >= TRUNC(SYSDATE)
      AND ROWNUM = 1;

    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- STEP 4: Recalculate GPA.
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 4: GPA RECALCULATION');

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001: Old GPA = ' || v_old_gpa ||
        ', New GPA = ' || v_new_gpa
    );

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010: Old GPA = ' || v_old_gpa ||
        ', New GPA = ' || v_new_gpa
    );

    -- STEP 5: Course report.
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 5: COMPUTER SCIENCE REPORT');

    pr_course_report('Computer Science');

    -- STEP 6: Verify log counts for this test.
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 6: LOG COUNTS');

    FOR log_rec IN (
        SELECT action, COUNT(*) AS total
        FROM registrar_log
        WHERE log_id > :v_start_log_id
        GROUP BY action
        ORDER BY action
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            log_rec.action || ': ' || log_rec.total
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 6: OBJECT STATUS');

    FOR obj_rec IN (
        SELECT object_name, object_type, status
        FROM user_objects
        WHERE object_name IN (
            'FN_LETTER_GRADE',
            'FN_STUDENT_NAME',
            'FN_SEATS_LEFT',
            'FN_STUDENT_AVERAGE',
            'FN_CAN_ENROLL',
            'PR_LOG_ACTION',
            'PR_ROUND_SCORE',
            'PR_ENROLL_STUDENT',
            'PR_RECORD_SCORE',
            'PR_RECALCULATE_GPA',
            'PR_RECALCULATE_ALL_GPAs',
            'PR_COURSE_REPORT'
        )
        AND object_type IN ('FUNCTION', 'PROCEDURE')
        ORDER BY object_type, object_name
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            obj_rec.object_type || ' ' ||
            obj_rec.object_name || ': ' ||
            obj_rec.status
        );
    END LOOP;

    -- STEP 7: Roll back all test changes.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 7: ROLLBACK COMPLETED');
    DBMS_OUTPUT.PUT_LINE('======================================');

END;
/

-- =========================================================
-- FINAL VERIFICATION AFTER ROLLBACK
-- =========================================================

PROMPT
PROMPT FINAL VERIFICATION

SELECT COUNT(*) AS enrollment_count
FROM enrollments;

SELECT COUNT(*) AS test_log_rows
FROM registrar_log
WHERE log_id > :v_start_log_id;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'FN_LETTER_GRADE',
    'FN_STUDENT_NAME',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL',
    'PR_LOG_ACTION',
    'PR_ROUND_SCORE',
    'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE',
    'PR_RECALCULATE_GPA',
    'PR_RECALCULATE_ALL_GPAs',
    'PR_COURSE_REPORT'
)
AND object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;
