-- ============================================================
-- AUCA - INSY 8311 Database Development with PL/SQL
-- Assignment 4 - Phase 4: Registration Day Integration Test
-- File: 05_registration_day_test.sql
-- Student: Mutangana Benoni | ID: 20252SEN412


SET SERVEROUTPUT ON;

-- Start this test only after saving or committing any unrelated work.
-- All changes made below are undone by the final ROLLBACK.

-- ------------------------------------------------------------
-- STEP 1: Apply temporary test conditions.
-- ------------------------------------------------------------
UPDATE students
   SET status = 'Suspended'
 WHERE student_id = 1049;

UPDATE courses
   SET max_students = 3
 WHERE course_id = 115;

-- ------------------------------------------------------------
-- STEP 2: Run the seven enrollment requests using a cursor FOR loop.
-- ------------------------------------------------------------
DECLARE
    v_message VARCHAR2(400);
BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 2 - ENROLLMENT REQUESTS');

    FOR request_rec IN (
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
            request_rec.student_id,
            request_rec.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || request_rec.student_id ||
            ' / Course ' || request_rec.course_id ||
            ': ' || v_message
        );
    END LOOP;
END;
/

-- ------------------------------------------------------------
-- STEP 3: Record the four requested scores.
-- Find the newly-created enrollment for student 1010/course 103
-- with SQL; do not hardcode its generated enrollment_id.
-- ------------------------------------------------------------
DECLARE
    v_new_enrollment_id enrollments.enrollment_id%TYPE;
    v_message VARCHAR2(400);
BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 3 - RECORD SCORES');

    SELECT MAX(enrollment_id)
      INTO v_new_enrollment_id
      FROM enrollments
     WHERE student_id = 1010
       AND course_id = 103
       AND status = 'Active';

    IF v_new_enrollment_id IS NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'Could not find the new enrollment for student 1010/course 103.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'New enrollment ID for student 1010/course 103: ' ||
            v_new_enrollment_id
        );

        pr_record_score(v_new_enrollment_id, 87.3, v_message);
        DBMS_OUTPUT.PUT_LINE('T8: ' || v_message);
    END IF;

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('T9: ' || v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('T10: ' || v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('T11: ' || v_message);
END;
/

-- ------------------------------------------------------------
-- STEP 4: Recalculate the two specified GPAs.
-- ------------------------------------------------------------
DECLARE
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 4 - GPA RECALCULATION');

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE(
        'T12 Student 1001: ' || TO_CHAR(v_old_gpa, '0.00') ||
        ' -> ' || TO_CHAR(v_new_gpa, '0.00')
    );

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE(
        'T13 Student 1010: ' || TO_CHAR(v_old_gpa, '0.00') ||
        ' -> ' || TO_CHAR(v_new_gpa, '0.00')
    );
END;
/

-- ------------------------------------------------------------
-- STEP 5: Print the Computer Science course report.
-- ------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 5 - COMPUTER SCIENCE REPORT');
    pr_course_report('Computer Science');
END;
/

-- ------------------------------------------------------------
-- STEP 6: Verification before rollback.
-- The action counts below should match the assignment's expected
-- values when the supplied starting data and all objects are correct.
-- ------------------------------------------------------------
PROMPT STEP 6 - LOG COUNTS
SELECT action, COUNT(*) AS rows_for_action
FROM registrar_log
GROUP BY action
ORDER BY action;

PROMPT STEP 6 - STORED OBJECT VALIDITY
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

-- ------------------------------------------------------------
-- STEP 7: Undo all temporary changes, then verify the original
-- enrollment count and that the test log entries are gone.
-- ------------------------------------------------------------
ROLLBACK;

PROMPT STEP 7 - POST-ROLLBACK ENROLLMENT COUNT
SELECT COUNT(*) AS enrollment_rows_after_rollback
FROM enrollments;

PROMPT STEP 7 - POST-ROLLBACK LOG ROW COUNT
SELECT COUNT(*) AS registrar_log_rows_after_rollback
FROM registrar_log;

