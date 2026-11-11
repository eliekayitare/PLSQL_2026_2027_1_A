-- =========================================================
-- INSY 8311 - ASSIGNMENT 4
-- THE AUCA REGISTRAR MODULE
-- FILE: 05_registration_day_test.sql
-- Author: Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

SET SERVEROUTPUT ON;

-- =========================================================
-- PHASE 4: REGISTRATION DAY INTEGRATION TEST
-- Purpose: Test enrollment, scores, GPA, reports and logging.
-- Rules: R1, R2, R3, R4, R5, R6, R7, R8, R9.
-- =========================================================

DECLARE
    v_message       VARCHAR2(400);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_old_gpa       students.gpa%TYPE;
    v_new_gpa       students.gpa%TYPE;
    v_start_log_id  registrar_log.log_id%TYPE;
BEGIN
    -- Record the last existing log ID before testing.
    SELECT NVL(MAX(log_id), 0)
    INTO v_start_log_id
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('AUCA REGISTRATION DAY INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('==========================================');

    -- STEP 1: Prepare temporary test conditions.
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    -- STEP 2: Process seven enrollment requests.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'SECTION 1: ENROLLMENT TESTS');

    FOR r IN (
        SELECT 1010 AS student_id, 103 AS course_id FROM dual
        UNION ALL SELECT 1001, 101 FROM dual
        UNION ALL SELECT 1016, 110 FROM dual
        UNION ALL SELECT 1049, 104 FROM dual
        UNION ALL SELECT 1020, 115 FROM dual
        UNION ALL SELECT 9999, 101 FROM dual
        UNION ALL SELECT 1030, 999 FROM dual
    )
    LOOP
        pr_enroll_student(
            p_student_id => r.student_id,
            p_course_id  => r.course_id,
            p_message    => v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || r.student_id ||
            ', Course ' || r.course_id ||
            ': ' || v_message
        );
    END LOOP;

    -- STEP 3: Record four score requests.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'SECTION 2: SCORE TESTS');

    -- Find the new enrollment ID; do not hardcode it.
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active';

    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('New enrollment score: ' || v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('Enrollment 3 score: ' || v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('Enrollment 5 score: ' || v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('Enrollment 9999 score: ' || v_message);

    -- STEP 4: Recalculate the GPA of students 1001 and 1010.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'SECTION 3: GPA TESTS');

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001 GPA: ' || v_old_gpa ||
        ' -> ' || v_new_gpa
    );

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010 GPA: ' || v_old_gpa ||
        ' -> ' || v_new_gpa
    );

    -- STEP 5: Generate the Computer Science report.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'SECTION 4: COURSE REPORT');

    pr_course_report('Computer Science');

    -- STEP 6: Show log counts generated during this test.
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'SECTION 5: REGISTRAR LOG SUMMARY');

    FOR r IN (
        SELECT action, COUNT(*) AS total
        FROM registrar_log
        WHERE log_id > v_start_log_id
        GROUP BY action
        ORDER BY action
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(r.action || ': ' || r.total);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('INTEGRATION TEST COMPLETED');
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- =========================================================
-- STEP 7: ROLLBACK THE TEST TRANSACTION
-- All temporary test changes must be reversed.
-- =========================================================

ROLLBACK;

-- =========================================================
-- VERIFY DATABASE RESTORATION
-- =========================================================

SELECT COUNT(*) AS ENROLLMENTS_AFTER_ROLLBACK
FROM enrollments;

SELECT COUNT(*) AS LOG_ROWS_AFTER_ROLLBACK
FROM registrar_log;

SELECT student_id, gpa, status
FROM students
WHERE student_id IN (1001, 1010, 1049)
ORDER BY student_id;

SELECT course_id, max_students
FROM courses
WHERE course_id = 115;

-- =========================================================
-- VERIFY ALL FUNCTIONS AND PROCEDURES
-- =========================================================

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
  AND object_name IN (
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
      'PR_RECALCULATE_ALL_GPAS',
      'PR_COURSE_REPORT'
  )
ORDER BY object_type, object_name;

-- =========================================================
-- END OF FILE 05_REGISTRATION_DAY_TEST.SQL
-- =========================================================