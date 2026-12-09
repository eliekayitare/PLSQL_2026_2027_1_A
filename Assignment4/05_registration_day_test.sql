-- ===========================================
-- script  : 05_registration_day_test
-- purpose : simulate a registration day and verify every business rule
--
-- what is tested:
--   1. enrollment of a valid student/course pair
--   2. duplicate enrollment prevention
--   3. inactive/suspended student rejection
--   4. course capacity enforcement
--   5. 500-level gpa requirement
--   6. non-existent student and course rejection
--   7. score validation and rounding
--   8. letter grade derivation
--   9. gpa recalculation
--  10. registrar_log entries
--  11. object validity
--
-- transaction: all changes are rolled back at the end so the original
--              data is preserved.
--
-- author  : David Iyera
-- id      : 28055
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_message       VARCHAR2(400);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;
BEGIN
    -- Step 1: prepare controlled test conditions
    DBMS_OUTPUT.PUT_LINE('--- Step 1: test conditions ---');

    -- Suspend student 1049 to test the active-student rule
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

    -- Cap course 115 at 3 seats to test capacity rejection
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    -- Step 2: process seven enrollment requests covering valid and rejected cases
    DBMS_OUTPUT.PUT_LINE('--- Step 2: enrollment requests ---');

    FOR r IN (
        SELECT 1010 AS student_id, 103 AS course_id FROM dual   -- should enroll
        UNION ALL SELECT 1001, 101 FROM dual                    -- already enrolled (expect rejection)
        UNION ALL SELECT 1016, 110 FROM dual                    -- should enroll
        UNION ALL SELECT 1049, 104 FROM dual                    -- suspended student
        UNION ALL SELECT 1020, 115 FROM dual                    -- course near capacity
        UNION ALL SELECT 9999, 101 FROM dual                    -- non-existent student
        UNION ALL SELECT 1030, 999 FROM dual                    -- non-existent course
    ) LOOP
        pr_enroll_student(r.student_id, r.course_id, v_message);
        DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id ||
                             ', Course ' || r.course_id || ': ' || v_message);
    END LOOP;

    -- Step 3: test score recording (valid, out of range, missing enrollment)
    DBMS_OUTPUT.PUT_LINE('--- Step 3: score recording ---');

    -- Retrieve the fresh enrollment_id rather than hardcoding it
    SELECT enrollment_id
      INTO v_enrollment_id
      FROM enrollments
     WHERE student_id = 1010 AND course_id = 103;

    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('Student 1010 / Course 103: ' || v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('Enrollment 3: ' || v_message);

    pr_record_score(5, 105, v_message);       -- score > 100 → rejected
    DBMS_OUTPUT.PUT_LINE('Enrollment 5 (score 105): ' || v_message);

    pr_record_score(9999, 80, v_message);     -- enrollment not found
    DBMS_OUTPUT.PUT_LINE('Enrollment 9999: ' || v_message);

    -- Step 4: GPA recalculation for two students
    DBMS_OUTPUT.PUT_LINE('--- Step 4: GPA recalculation ---');

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Student 1001 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa);

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Student 1010 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa);

    -- Step 5: course report
    DBMS_OUTPUT.PUT_LINE('--- Step 5: Computer Science report ---');
    pr_course_report('Computer Science');

    -- Step 6: verify log entries and object validity
    DBMS_OUTPUT.PUT_LINE('--- Step 6: log entry counts ---');
    FOR r IN (
        SELECT action, COUNT(*) AS cnt
          FROM registrar_log
         GROUP BY action
         ORDER BY action
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(r.action || ': ' || r.cnt);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- Object validity ---');
    FOR r IN (
        SELECT object_name, object_type, status
          FROM user_objects
         WHERE object_type IN ('FUNCTION', 'PROCEDURE')
           AND object_name IN (
               'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
               'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
               'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
               'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS',
               'PR_COURSE_REPORT'
           )
         ORDER BY object_type, object_name
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(r.object_type || ' ' || r.object_name || ': ' || r.status);
    END LOOP;

    -- Step 7: roll back all test data to leave the database unchanged
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('--- Step 7: transaction rolled back ---');
END;
/

-- Confirm rollback: counts should match the pre-test state
SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) AS log_rows_after_rollback      FROM registrar_log;
