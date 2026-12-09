-- ===========================================
-- script  : 06_integration_test
-- purpose : end-to-end test of all packages; rolls back at the end
-- author  : David Iyera
-- id      : 28055
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_message       VARCHAR2(400);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;
    v_changed       NUMBER;
    v_unchanged     NUMBER;
BEGIN
    registrar_pkg.reset_session;

    -- Step 1: test conditions
    DBMS_OUTPUT.PUT_LINE('--- Step 1: test conditions ---');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

    -- Step 2: enrollment requests (using both overloads)
    DBMS_OUTPUT.PUT_LINE('--- Step 2: enrollment requests ---');

    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('1010 / course_id 103 : ' || v_message);

    registrar_pkg.enroll_student(1001, 101, v_message);
    DBMS_OUTPUT.PUT_LINE('1001 / course_id 101 : ' || v_message);

    registrar_pkg.enroll_student(1016, 110, v_message);
    DBMS_OUTPUT.PUT_LINE('1016 / course_id 110 : ' || v_message);

    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE('1049 (suspended) / 104 : ' || v_message);

    registrar_pkg.enroll_student(1020, 115, v_message);
    DBMS_OUTPUT.PUT_LINE('1020 / course_id 115 : ' || v_message);

    registrar_pkg.enroll_student(9999, 101, v_message);
    DBMS_OUTPUT.PUT_LINE('9999 (not found) / 101 : ' || v_message);

    -- Step 3: score recording
    DBMS_OUTPUT.PUT_LINE('--- Step 3: score recording ---');

    SELECT enrollment_id INTO v_enrollment_id
      FROM enrollments WHERE student_id = 1010 AND course_id = 103;

    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('Student 1010/103: ' || v_message);

    registrar_pkg.record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('Enrollment 3: ' || v_message);

    registrar_pkg.record_score(5, 110, v_message);    -- out of range
    DBMS_OUTPUT.PUT_LINE('Enrollment 5 (score 110): ' || v_message);

    registrar_pkg.record_score(9999, 80, v_message);  -- not found
    DBMS_OUTPUT.PUT_LINE('Enrollment 9999: ' || v_message);

    -- Step 4: GPA recalculation
    DBMS_OUTPUT.PUT_LINE('--- Step 4: GPA recalculation ---');
    registrar_pkg.recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Student 1001: ' || v_old_gpa || ' -> ' || v_new_gpa);

    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Student 1010: ' || v_old_gpa || ' -> ' || v_new_gpa);

    -- Step 5: batch GPA recalculation
    DBMS_OUTPUT.PUT_LINE('--- Step 5: batch GPA ---');
    registrar_pkg.batch_recalculate_gpas(1, v_changed, v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed || '  Unchanged: ' || v_unchanged);

    -- Step 6: reports
    DBMS_OUTPUT.PUT_LINE('--- Step 6: course report ---');
    report_pkg.course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE('--- GPA summary ---');
    report_pkg.gpa_summary;

    DBMS_OUTPUT.PUT_LINE('--- Department summary ---');
    report_pkg.department_summary;

    -- Step 7: session summary
    DBMS_OUTPUT.PUT_LINE('--- Step 7: session summary ---');
    registrar_pkg.print_session_summary;

    -- Step 8: log counts
    DBMS_OUTPUT.PUT_LINE('--- Step 8: log counts ---');
    FOR r IN (SELECT action, COUNT(*) AS cnt FROM registrar_log
               GROUP BY action ORDER BY action) LOOP
        DBMS_OUTPUT.PUT_LINE(r.action || ': ' || r.cnt);
    END LOOP;

    -- Step 9: package validity
    DBMS_OUTPUT.PUT_LINE('--- Step 9: package status ---');
    FOR r IN (SELECT object_name, status FROM user_objects
               WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
                 AND object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG',
                                     'REGISTRAR_PKG','REPORT_PKG')
               ORDER BY object_name) LOOP
        DBMS_OUTPUT.PUT_LINE(r.object_name || ': ' || r.status);
    END LOOP;

    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('--- Rolled back ---');
END;
/

SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) AS log_rows_after_rollback      FROM registrar_log;
