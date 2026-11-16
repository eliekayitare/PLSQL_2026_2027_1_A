-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculates GPAs for Active students
-- Params  : p_min_graded IN NUMBER DEFAULT 1
--           p_changed OUT NUMBER
--           p_unchanged OUT NUMBER
-- Rules   : R7, R8
-- Author  : Gisele Dushimimana | ID: 26710
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    v_message       VARCHAR2(400);
    v_enrollment_id NUMBER;
    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;
    v_start_log_id  NUMBER;
BEGIN
    -- Remember the last existing log ID so we can count only this test's logs.
    SELECT NVL(MAX(log_id), 0)
    INTO v_start_log_id
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE('===== REGISTRATION DAY TEST =====');

    -- STEP 1: Prepare the test conditions.
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Step 1: Test conditions prepared.');

    -- STEP 2: Test the seven enrollment requests.
    FOR r IN (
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
            r.student_id,
            r.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || r.student_id ||
            ', Course ' || r.course_id ||
            ': ' || v_message
        );
    END LOOP;

    -- STEP 3: Test score recording.
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active';

    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('Score test 1: ' || v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('Score test 2: ' || v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('Score test 3: ' || v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('Score test 4: ' || v_message);

    -- STEP 4: Recalculate GPA for students 1001 and 1010.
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

    -- STEP 5: Generate the Computer Science course report.
    DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT =====');
    pr_course_report('Computer Science');

    -- STEP 6: Count logs created during this test.
    DBMS_OUTPUT.PUT_LINE('===== LOG COUNTS FOR THIS TEST =====');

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

    -- Check that all functions and procedures are valid.
    DBMS_OUTPUT.PUT_LINE('===== OBJECT COMPILATION STATUS =====');

    FOR r IN (
        SELECT object_name, object_type, status
        FROM user_objects
        WHERE object_type IN ('FUNCTION', 'PROCEDURE')
        ORDER BY object_type, object_name
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            r.object_type || ' - ' ||
            r.object_name || ' - ' ||
            r.status
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('===== TEST COMPLETED =====');

END;
/


SET SERVEROUTPUT ON;

DECLARE
    v_message       VARCHAR2(400);
    v_enrollment_id NUMBER;
    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;
    v_start_log_id  NUMBER;
BEGIN
    -- Remember the last existing log ID so we can count only this test's logs.
    SELECT NVL(MAX(log_id), 0)
    INTO v_start_log_id
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE('===== REGISTRATION DAY TEST =====');

    -- STEP 1: Prepare the test conditions.
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Step 1: Test conditions prepared.');

    -- STEP 2: Test the seven enrollment requests.
    FOR r IN (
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
            r.student_id,
            r.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || r.student_id ||
            ', Course ' || r.course_id ||
            ': ' || v_message
        );
    END LOOP;

    -- STEP 3: Test score recording.
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active';

    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('Score test 1: ' || v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('Score test 2: ' || v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('Score test 3: ' || v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('Score test 4: ' || v_message);

    -- STEP 4: Recalculate GPA for students 1001 and 1010.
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

    -- STEP 5: Generate the Computer Science course report.
    DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT =====');
    pr_course_report('Computer Science');

    -- STEP 6: Count logs created during this test.
    DBMS_OUTPUT.PUT_LINE('===== LOG COUNTS FOR THIS TEST =====');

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

    -- Check that all functions and procedures are valid.
    DBMS_OUTPUT.PUT_LINE('===== OBJECT COMPILATION STATUS =====');

    FOR r IN (
        SELECT object_name, object_type, status
        FROM user_objects
        WHERE object_type IN ('FUNCTION', 'PROCEDURE')
        ORDER BY object_type, object_name
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            r.object_type || ' - ' ||
            r.object_name || ' - ' ||
            r.status
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('===== TEST COMPLETED =====');

END;
/

