-- Name: NZIZA Ian | ID: 29188

SET SERVEROUTPUT ON

DECLARE
    v_message       VARCHAR2(400);
    v_enroll        enrollments.enrollment_id%TYPE;
    v_old_gpa       students.gpa%TYPE;
    v_new_gpa       students.gpa%TYPE;
    v_before_enroll NUMBER;
    v_before_log    NUMBER;
    v_count         NUMBER;
    v_status        students.status%TYPE;
    v_max           courses.max_students%TYPE;
BEGIN
    SELECT COUNT(*) INTO v_before_enroll FROM enrollments;
    SELECT COUNT(*) INTO v_before_log FROM registrar_log;
    DBMS_OUTPUT.PUT_LINE('Before the test: ' || v_before_enroll || ' enrollments, ' || v_before_log || ' log rows');

    registrar_pkg.reset_session;

    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);

    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);

    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);

    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);

    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);

    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);

    DBMS_OUTPUT.PUT_LINE('P7: seats_left(103) = ' || reg_util_pkg.seats_left(103)
                         || ' and seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

    SELECT enrollment_id
    INTO v_enroll
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    registrar_pkg.record_score(v_enroll, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('P8: ' || v_message);

    registrar_pkg.record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('P9: ' || v_message);

    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10: ' || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    DBMS_OUTPUT.PUT_LINE('P11: ' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
                         || ' and ' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

    DBMS_OUTPUT.PUT_LINE('P12:');
    registrar_pkg.print_session_summary;

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('After ROLLBACK, before reset_session:');
    registrar_pkg.print_session_summary;

    registrar_pkg.reset_session;
    DBMS_OUTPUT.PUT_LINE('P13:');
    registrar_pkg.print_session_summary;

    SELECT COUNT(*) INTO v_count FROM enrollments;
    DBMS_OUTPUT.PUT_LINE('P15: ' || v_count || ' enrollments (before the test: ' || v_before_enroll || ')');

    SELECT COUNT(*) INTO v_count FROM registrar_log;
    DBMS_OUTPUT.PUT_LINE('P15: ' || v_count || ' log rows (before the test: ' || v_before_log || ')');

    SELECT status INTO v_status FROM students WHERE student_id = 1049;
    SELECT max_students INTO v_max FROM courses WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('P15: student 1049 status = ' || v_status || ', course 115 max_students = ' || v_max);
END;
/

SELECT COUNT(*) AS enrollments_after_rollback
FROM enrollments;

SELECT COUNT(*) AS log_rows_after_rollback
FROM registrar_log;

-- P14: remove the two dashes in front of each line, run this block once,
-- take the screenshot of the PLS-00302 error, then comment the lines out again.
-- BEGIN
--     DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /
