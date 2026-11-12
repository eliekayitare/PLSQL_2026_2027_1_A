-- Name: NZIZA Ian | ID: 29188

SET SERVEROUTPUT ON

DECLARE
    v_message  VARCHAR2(400);
    v_enroll   enrollments.enrollment_id%TYPE;
    v_old_gpa  students.gpa%TYPE;
    v_new_gpa  students.gpa%TYPE;
    v_count    NUMBER;
BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    FOR r IN (SELECT 'T1' AS test_id, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
              SELECT 'T2', 1001, 101 FROM dual UNION ALL
              SELECT 'T3', 1016, 110 FROM dual UNION ALL
              SELECT 'T4', 1049, 104 FROM dual UNION ALL
              SELECT 'T5', 1020, 115 FROM dual UNION ALL
              SELECT 'T6', 9999, 101 FROM dual UNION ALL
              SELECT 'T7', 1030, 999 FROM dual)
    LOOP
        pr_enroll_student(r.student_id, r.course_id, v_message);
        DBMS_OUTPUT.PUT_LINE(r.test_id || ': ' || v_message);
    END LOOP;

    SELECT enrollment_id
    INTO v_enroll
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    pr_record_score(v_enroll, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('T8: ' || v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('T9: ' || v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('T10: ' || v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('T11: ' || v_message);

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12: ' || v_old_gpa || ' -> ' || v_new_gpa);

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13: ' || v_old_gpa || ' -> ' || v_new_gpa);

    pr_course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE('T14: log rows for this run');
    FOR r IN (SELECT action, COUNT(*) AS total
              FROM registrar_log
              GROUP BY action
              ORDER BY action)
    LOOP
        DBMS_OUTPUT.PUT_LINE(r.action || ' ' || r.total);
    END LOOP;

    FOR r IN (SELECT object_name, object_type, status
              FROM user_objects
              WHERE object_type IN ('FUNCTION', 'PROCEDURE')
              ORDER BY object_type, object_name)
    LOOP
        DBMS_OUTPUT.PUT_LINE(r.object_type || ' ' || r.object_name || ' ' || r.status);
    END LOOP;

    ROLLBACK;

    SELECT COUNT(*) INTO v_count FROM enrollments;
    DBMS_OUTPUT.PUT_LINE('T15: ' || v_count || ' enrollments');

    SELECT COUNT(*) INTO v_count FROM registrar_log;
    DBMS_OUTPUT.PUT_LINE('T15: ' || v_count || ' rows in the log');
END;
/
