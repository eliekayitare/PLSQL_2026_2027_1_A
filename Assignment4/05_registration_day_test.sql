DECLARE
    v_message VARCHAR2(400);

BEGIN
    -- STEP 1: Prepare test conditions

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('TEST CONDITIONS UPDATED');
    DBMS_OUTPUT.PUT_LINE('------------------------------');

    -- STEP 2: Process seven enrollment requests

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

END;
/
DECLARE
    v_new_enrollment_id enrollments.enrollment_id%TYPE;

    v_message VARCHAR2(400);

    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;

BEGIN
    -- STEP 3: Find the new enrollment ID for student 1010
    SELECT MAX(enrollment_id)
    INTO v_new_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE('------------------------------');
    DBMS_OUTPUT.PUT_LINE('STEP 3: RECORD SCORES');

    -- Score 87.3 for student 1010 in course 103
    pr_record_score(v_new_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- Score 91.2 for enrollment 3
    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- Invalid score 105 for enrollment 5
    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- Non-existing enrollment 9999
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);


    -- STEP 4: Recalculate GPA

    DBMS_OUTPUT.PUT_LINE('------------------------------');
    DBMS_OUTPUT.PUT_LINE('STEP 4: RECALCULATE GPA');

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001: ' || v_old_gpa || ' -> ' || v_new_gpa
    );

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010: ' || v_old_gpa || ' -> ' || v_new_gpa
    );


    -- STEP 5: Generate Computer Science report

    DBMS_OUTPUT.PUT_LINE('------------------------------');
    DBMS_OUTPUT.PUT_LINE('STEP 5: COURSE REPORT');

    pr_course_report('Computer Science');

END;
/
SELECT action, COUNT(*) AS total
FROM registrar_log
GROUP BY action
ORDER BY action;

ROLLBACK;

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT COUNT(*) AS total_log_records
FROM registrar_log;