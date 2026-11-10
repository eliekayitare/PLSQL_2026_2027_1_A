
---==phase4--===
--author ==Gashemeza James | 20252SEN062
---==Registration_day_test===
SET SERVEROUTPUT ON SIZE UNLIMITED
SET AUTOCOMMIT OFF
declare
 v_start_log NUMBER;

BEGIN
    SELECT NVL(MAX(log_id), 0)
    INTO v_start_log
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE('REGISTRATION DAY START');
END;
/

SELECT COUNT(*) AS enrollments_before
FROM enrollments;


--====== STEP 1:=======

BEGIN
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('STEP 1: Test conditions updated.');
END;
/


--====== STEP 2:-=====

DECLARE
    v_message VARCHAR2(200);
BEGIN
    FOR req IN (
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
            req.student_id,
            req.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || req.student_id ||
            ' in course ' || req.course_id ||
            ': ' || v_message
        );
    END LOOP;
END;
/


-- STEP 3====

DECLARE
    v_message VARCHAR2(200);
    v_enrollment_id NUMBER;
    v_before NUMBER;
    v_after NUMBER;
BEGIN
    --student id 1010 and course 103
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('T8: ' || v_message);

    -- Score 91.2 for enrollment 3
    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('T9: ' || v_message);

    -- Score 105 =====
    SELECT score
    INTO v_before
    FROM enrollments
    WHERE enrollment_id = 5;

    pr_record_score(5, 105, v_message);

    SELECT score
    INTO v_after
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('T10: ' || v_message);
    DBMS_OUTPUT.PUT_LINE('Score before: ' || NVL(TO_CHAR(v_before), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Score after: ' || NVL(TO_CHAR(v_after), 'NULL'));

    --== Score 80 , 9999====
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('T11: ' || v_message);
END;
/


--====== STEP 4======

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'T12: Student 1001 GPA: ' ||
        v_old_gpa || ' -> ' || v_new_gpa
    );

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'T13: Student 1010 GPA: ' ||
        v_old_gpa || ' -> ' || v_new_gpa
    );
END;
/


-- =====STEP 5-======

BEGIN
    pr_course_report('Computer Science');
END;
/


-- ========STEP 6-========

SELECT action, COUNT(*) AS total
FROM registrar_log
WHERE log_id > :v_start_log
GROUP BY action
ORDER BY action;


SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
AND (object_name LIKE 'FN\_%' ESCAPE '\'
     OR object_name LIKE 'PR\_%' ESCAPE '\')
ORDER BY object_type, object_name;


-- ====STEP 7=====rollbackk====

ROLLBACK;


-- ===checking--====

SELECT COUNT(*) AS enrollments_after_rollback
FROM enrollments;

SELECT COUNT(*) AS test_logs_remaining
FROM registrar_log
WHERE log_id > :v_start_log;

SELECT student_id, status
FROM students
WHERE student_id = 1049;

SELECT course_id, max_students
FROM courses
WHERE course_id = 115;
