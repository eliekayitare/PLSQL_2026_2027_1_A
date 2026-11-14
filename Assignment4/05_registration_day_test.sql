-- INSY 8311 - Assignment 4: Registration Day integration test
-- Run after scripts 01 through 04 in the same SQL Developer session.
-- The final ROLLBACK restores table changes; Oracle sequence values still advance.
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT === Pre-test seed data checks ===
SELECT COUNT(*) AS enrollment_rows_before FROM enrollments;
SELECT enrollment_id, student_id, course_id, score
FROM enrollments WHERE enrollment_id IN (3, 5, 9999) ORDER BY enrollment_id;

PROMPT === Registration Day transaction ===
DECLARE
    v_message VARCHAR2(400);
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_test_log_start NUMBER;
BEGIN
    -- Remember the current log sequence boundary so the report counts this run only.
    SELECT NVL(MAX(log_id), 0)
    INTO v_test_log_start
    FROM registrar_log;

    -- Arrange the suspended-student and full-course test conditions.
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    -- Step 2: try the seven requests in the order given in the assignment.
    DBMS_OUTPUT.PUT_LINE('--- Enrollment requests ---');
    FOR r IN (
        SELECT 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(r.student_id, r.course_id, v_message);
        DBMS_OUTPUT.PUT_LINE('Enroll ' || r.student_id || ' in ' || r.course_id || ': ' || v_message);
    END LOOP;

    -- Step 3: find the new enrollment ID from its student/course pair.
    DBMS_OUTPUT.PUT_LINE('--- Score requests ---');
    SELECT enrollment_id INTO v_enrollment_id
    FROM enrollments WHERE student_id = 1010 AND course_id = 103
      AND status = 'Active'
    ORDER BY enrollment_id DESC FETCH FIRST 1 ROW ONLY;
    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('Score 87.3 for 1010 in 103: ' || v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('Score 91.2 for enrollment 3: ' || v_message);
    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('Score 105 for enrollment 5: ' || v_message);
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('Score 80 for enrollment 9999: ' || v_message);

    -- Step 4: print the stored and recalculated GPAs.
    DBMS_OUTPUT.PUT_LINE('--- GPA requests ---');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Student 1001 GPA: ' || TO_CHAR(v_old_gpa, 'FM990.00')
        || ' -> ' || TO_CHAR(v_new_gpa, 'FM990.00'));
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Student 1010 GPA: ' || TO_CHAR(v_old_gpa, 'FM990.00')
        || ' -> ' || TO_CHAR(v_new_gpa, 'FM990.00'));

    -- Step 5: use the positional department argument.
    DBMS_OUTPUT.PUT_LINE('--- Computer Science report ---');
    pr_course_report('Computer Science');

    -- Step 6: summarize only log IDs added after the test began.
    DBMS_OUTPUT.PUT_LINE('--- Audit totals for this run ---');
    FOR a IN (
        SELECT action, COUNT(*) AS action_count
        FROM registrar_log
        WHERE log_id > v_test_log_start
        GROUP BY action ORDER BY action
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(a.action || ': ' || a.action_count);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- Object validity ---');
    FOR o IN (
        SELECT object_name, object_type, status
        FROM user_objects
        WHERE object_name IN (
            'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
            'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
            'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
            'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT'
        ) AND object_type IN ('FUNCTION', 'PROCEDURE')
        ORDER BY object_type, object_name
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(o.object_type || ' ' || o.object_name || ': ' || o.status);
    END LOOP;

    -- Step 7: leave the lab data as it was before the test.
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('--- After ROLLBACK ---');
    DECLARE v_count NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_count FROM enrollments;
        DBMS_OUTPUT.PUT_LINE('Enrollment rows after rollback: ' || v_count);
        SELECT COUNT(*) INTO v_count FROM registrar_log WHERE log_id > v_test_log_start;
        DBMS_OUTPUT.PUT_LINE('Test log rows after rollback: ' || v_count);
    END;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('Test failed and was rolled back: ' || SQLERRM);
        RAISE;
END;
/
