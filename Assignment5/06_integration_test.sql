SET SERVEROUTPUT ON;

-- ===========================================
-- INTEGRATION TEST (Phase 5.1)
-- Purpose : proves registrar_pkg, reg_util_pkg and report_pkg follow R1-R10 in one transaction
-- Rules   : R1-R10 (R9: this script, not the packages, decides to ROLLBACK)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- Run the whole file with F5 so everything stays in one session and one transaction.

-- State before the test
SELECT COUNT(*) AS enrollments_before FROM enrollments;
SELECT COUNT(*) AS log_rows_before    FROM registrar_log;

-- Conditions, P1 to P12. If anything fails, the handler prints the error and the
-- ROLLBACK below still undoes the work.
DECLARE
    v_msg     VARCHAR2(400);
    v_enr_id  enrollments.enrollment_id%TYPE;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    -- counters start at zero for this test
    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE('===== TEST CONDITIONS =====');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
    DBMS_OUTPUT.PUT_LINE('Student 1049 suspended; course 115 limited to 3 seats');

    DBMS_OUTPUT.PUT_LINE('===== ENROLLMENTS =====');
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1 | enroll_student(1010, 103)       -> ' || v_msg);
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2 | enroll_student(1001, ''CS101'')   -> ' || v_msg);
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3 | enroll_student(1016, ''CS501'')   -> ' || v_msg);
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4 | enroll_student(1049, 104)       -> ' || v_msg);
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5 | enroll_student(1020, ''ENG101'')  -> ' || v_msg);
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6 | enroll_student(1030, ''XX999'')   -> ' || v_msg);

    DBMS_OUTPUT.PUT_LINE('===== SEATS =====');
    DBMS_OUTPUT.PUT_LINE('P7 | seats_left(103) = ' || reg_util_pkg.seats_left(103)
                         || ' and seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

    DBMS_OUTPUT.PUT_LINE('===== SCORES =====');
    -- the enrollment created by P1 is found with SQL, not typed
    SELECT enrollment_id
    INTO   v_enr_id
    FROM   enrollments
    WHERE  student_id = 1010
    AND    course_id  = 103;

    registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8 | record_score(P1 enrollment, 87.3) -> ' || v_msg);
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9 | record_score(5, 105)               -> ' || v_msg);

    DBMS_OUTPUT.PUT_LINE('===== GPA =====');
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10 | recalculate_gpa(1010): ' || TO_CHAR(v_old_gpa, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    DBMS_OUTPUT.PUT_LINE('===== TUITION =====');
    DBMS_OUTPUT.PUT_LINE('P11 | tuition_for_student(1001) = '
                         || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
                         || ' | tuition_for_student(1010) = '
                         || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

    DBMS_OUTPUT.PUT_LINE('===== P12: SESSION SUMMARY =====');
    registrar_pkg.print_session_summary;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('TEST ABORTED: ' || SQLERRM);
END;
/

-- Evidence of what was written to the log during this run (before the rollback)
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
GROUP BY action
ORDER BY action;

-- Undo everything the test did: conditions, enrollments, scores, GPA and log rows
ROLLBACK;

-- README question 3: the summary again, after the ROLLBACK and before reset_session
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== SUMMARY AFTER ROLLBACK (before reset_session) =====');
    registrar_pkg.print_session_summary;
END;
/

-- P13: reset_session, then the summary again
BEGIN
    registrar_pkg.reset_session;
    DBMS_OUTPUT.PUT_LINE('===== P13: SUMMARY AFTER reset_session =====');
    registrar_pkg.print_session_summary;
END;
/

-- P14: can_enroll is private, so calling it from outside must fail with PLS-00302.
-- To produce the screenshot: remove the leading "-- " from the lines below, run only this
-- block, take the screenshot, then put the "-- " back so the script runs without errors.
-- DECLARE
--     v_result VARCHAR2(30);
-- BEGIN
--     v_result := registrar_pkg.can_enroll(1010, 103);
-- END;
-- /

-- P15: after the ROLLBACK
SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) AS log_rows_after_rollback    FROM registrar_log;
SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT course_id, max_students FROM courses WHERE course_id = 115;
