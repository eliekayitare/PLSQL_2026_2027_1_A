-- ============================================================
-- AUCA - INSY 8311 Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
--
-- File   : 06_integration_test.sql
-- Phase  : 5.1 - Integration test (P1 to P15)
-- Author : Mutangana Benoni | ID: 20252SEN412
--
-- Everything below runs in ONE transaction. Nothing is committed:
-- the script ends with a ROLLBACK and then proves that the
-- database is exactly as it was. No id is typed by hand; every id
-- the test needs is found with SQL.
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 200
SET VERIFY OFF
SET FEEDBACK ON

PROMPT ============================================================
PROMPT BASELINE BEFORE THE TEST (captured for the P15 comparison)
PROMPT ============================================================

-- The two counts are captured into substitution variables, so that
-- the P15 proof at the end of this script compares against the real
-- starting values instead of the number 75 typed in by hand.
-- If a client does not support COLUMN ... NEW_VALUE, replace
-- &v_enr_before and &v_log_before at the end of the file with the
-- two numbers the query below prints.
COLUMN enr_before NEW_VALUE v_enr_before
COLUMN log_before NEW_VALUE v_log_before

SELECT (SELECT COUNT(*) FROM enrollments)    AS enr_before,
       (SELECT COUNT(*) FROM registrar_log)  AS log_before
  FROM dual;

PROMPT
PROMPT ============================================================
PROMPT TEST PREPARATION (part of the same transaction)
PROMPT ============================================================

BEGIN
    -- Student 1049 must not be Active, so that P4 can be rejected.
    UPDATE students
       SET status = 'Suspended'
     WHERE student_id = 1049;
    DBMS_OUTPUT.PUT_LINE('Student 1049 set to Suspended   (' ||
                         SQL%ROWCOUNT || ' row).');

    -- Course 115 is shrunk to three places, so that P5 can be
    -- rejected with COURSE FULL.
    UPDATE courses
       SET max_students = 3
     WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('Course 115 max_students set to 3 (' ||
                         SQL%ROWCOUNT || ' row).');

    -- Show the codes the test uses, so the output can be read
    -- without looking anything up.
    FOR r IN (SELECT course_id, course_code, max_students,
                     reg_util_pkg.seats_left(course_id) AS seats
                FROM courses
               WHERE course_id IN (103, 104, 115)
               ORDER BY course_id) LOOP
        DBMS_OUTPUT.PUT_LINE('   course ' || r.course_id || ' = ' ||
                             RPAD(r.course_code, 8) ||
                             ' capacity ' || r.max_students ||
                             ', seats left ' || NVL(TO_CHAR(r.seats), 'n/a'));
    END LOOP;
END;
/

PROMPT
PROMPT ============================================================
PROMPT TESTS P1 TO P12
PROMPT
PROMPT P13 (reset_session) is deliberately run at the very END of
PROMPT this script, after the ROLLBACK, because README question 3
PROMPT asks for a summary taken after the ROLLBACK and BEFORE
PROMPT reset_session. Running the reset here would have wiped the
PROMPT counters that question is about.
PROMPT ============================================================

DECLARE
    v_msg           VARCHAR2(400);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;
    v_seats_by_id   NUMBER;
    v_seats_by_code NUMBER;
    v_score_before  enrollments.score%TYPE;
    v_score_after   enrollments.score%TYPE;

    PROCEDURE show(p_tag IN VARCHAR2, p_text IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_tag, 6) || p_text);
    END show;
BEGIN
    ---------------------------------------------------------------
    -- P1: a valid enrollment, by course id
    ---------------------------------------------------------------
    registrar_pkg.enroll_student(1010, 103, v_msg);
    show('P1', v_msg);

    ---------------------------------------------------------------
    -- P2: already enrolled, by course code
    ---------------------------------------------------------------
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    show('P2', v_msg);

    ---------------------------------------------------------------
    -- P3: GPA too low for a 500-level course
    ---------------------------------------------------------------
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    show('P3', v_msg);

    ---------------------------------------------------------------
    -- P4: the student is not Active
    ---------------------------------------------------------------
    registrar_pkg.enroll_student(1049, 104, v_msg);
    show('P4', v_msg);

    ---------------------------------------------------------------
    -- P5: the course has no free seat
    ---------------------------------------------------------------
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    show('P5', v_msg);

    ---------------------------------------------------------------
    -- P6: the course code does not exist
    ---------------------------------------------------------------
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    show('P6', v_msg);

    ---------------------------------------------------------------
    -- P7: both versions of seats_left must agree (expected 14)
    ---------------------------------------------------------------
    v_seats_by_id   := reg_util_pkg.seats_left(103);
    v_seats_by_code := reg_util_pkg.seats_left('CS202');
    show('P7', 'seats_left(103) = ' || v_seats_by_id ||
               ' , seats_left(''CS202'') = ' || v_seats_by_code ||
               '  -> ' ||
               CASE WHEN v_seats_by_id = v_seats_by_code
                    THEN 'SAME' ELSE 'DIFFERENT' END);

    ---------------------------------------------------------------
    -- P8: a score of 87.3 on the enrollment created in P1.
    -- The id is found with SQL, never typed.
    ---------------------------------------------------------------
    -- MAX makes the query return a row even if P1 was rejected, so
    -- the test reports the problem instead of raising NO_DATA_FOUND.
    SELECT MAX(enrollment_id)
      INTO v_enrollment_id
      FROM enrollments
     WHERE student_id = 1010
       AND course_id  = 103;

    IF v_enrollment_id IS NULL THEN
        show('P8', 'SKIPPED: P1 created no enrollment to score.');
    ELSE
        show('P8', 'enrollment found by SQL: ' || v_enrollment_id);
        registrar_pkg.record_score(v_enrollment_id, 87.3, v_msg);
        show('P8', v_msg);
    END IF;

    ---------------------------------------------------------------
    -- P9: 105 is out of range, so enrollment 5 must not change
    ---------------------------------------------------------------
    SELECT MAX(score) INTO v_score_before
      FROM enrollments WHERE enrollment_id = 5;

    registrar_pkg.record_score(5, 105, v_msg);

    SELECT MAX(score) INTO v_score_after
      FROM enrollments WHERE enrollment_id = 5;

    show('P9', v_msg);
    show('P9', 'enrollment 5 score before = ' ||
               NVL(TO_CHAR(v_score_before), 'NULL') ||
               ', after = ' || NVL(TO_CHAR(v_score_after), 'NULL') ||
               '  -> ' ||
               CASE WHEN NVL(v_score_before, -1) = NVL(v_score_after, -1)
                    THEN 'UNCHANGED' ELSE 'CHANGED' END);

    ---------------------------------------------------------------
    -- P10: GPA recalculation for student 1010
    ---------------------------------------------------------------
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    show('P10', 'GPA ' || NVL(TO_CHAR(v_old_gpa, 'FM90.00'), 'NULL') ||
                ' -> ' || NVL(TO_CHAR(v_new_gpa, 'FM90.00'), 'NULL'));

    ---------------------------------------------------------------
    -- P11: tuition for two students
    ---------------------------------------------------------------
    show('P11', 'student 1001: ' ||
                reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)));
    show('P11', 'student 1010: ' ||
                reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

    ---------------------------------------------------------------
    -- P12: the session summary
    ---------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(' ');
    show('P12', 'session summary follows');
    registrar_pkg.print_session_summary;
END;
/

PROMPT
PROMPT ============================================================
PROMPT P14 - PRIVATE ROUTINES ARE NOT REACHABLE FROM OUTSIDE
PROMPT
PROMPT can_enroll and log_action are declared in the package BODY
PROMPT only, so a caller outside the package cannot see them.
PROMPT Uncomment the block below, run it once, and take the
PROMPT screenshot of
PROMPT     PLS-00302: component 'CAN_ENROLL' must be declared
PROMPT then comment it out again so that the script runs clean.
PROMPT ============================================================

-- Remove the leading "-- " from the four lines below, run the
-- script once, screenshot the PLS-00302 error, then put it back.
-- (Line comments are used here on purpose: a lone "/" inside a
--  /* ... */ block would still be read as a terminator.)
--
-- BEGIN
--     DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /

PROMPT
PROMPT --- What the data dictionary publishes for registrar_pkg:
PROMPT --- can_enroll and log_action must NOT appear here.

SELECT procedure_name AS published_routine
  FROM user_procedures
 WHERE object_name = 'REGISTRAR_PKG'
 ORDER BY procedure_name;

PROMPT
PROMPT ============================================================
PROMPT STATE INSIDE THE TRANSACTION, BEFORE THE ROLLBACK
PROMPT ============================================================

SELECT COUNT(*) AS enrollments_now FROM enrollments;

SELECT action, COUNT(*) AS rows_written
  FROM registrar_log
 GROUP BY action
 ORDER BY action;

PROMPT
PROMPT ============================================================
PROMPT ROLLBACK - the caller owns the transaction (rule R9)
PROMPT ============================================================

ROLLBACK;

PROMPT
PROMPT ============================================================
PROMPT P15 - PROOF THAT NOTHING WAS LEFT BEHIND
PROMPT ============================================================

SELECT &v_enr_before                       AS enrollments_before,
       (SELECT COUNT(*) FROM enrollments)  AS enrollments_after,
       CASE WHEN (SELECT COUNT(*) FROM enrollments) = &v_enr_before
            THEN 'RESTORED' ELSE 'NOT RESTORED' END AS enrollments_verdict,
       &v_log_before                       AS log_rows_before,
       (SELECT COUNT(*) FROM registrar_log) AS log_rows_after,
       CASE WHEN (SELECT COUNT(*) FROM registrar_log) = &v_log_before
            THEN 'NO TEST ROWS' ELSE 'TEST ROWS LEFT' END AS log_verdict
  FROM dual;

PROMPT
PROMPT --- The two rows the preparation touched are back as they were

SELECT student_id, status
  FROM students
 WHERE student_id = 1049;

SELECT course_id, course_code, max_students
  FROM courses
 WHERE course_id = 115;

PROMPT
PROMPT --- The P1 enrollment is gone, and 1010's GPA is the stored one

SELECT COUNT(*) AS p1_enrollment_rows
  FROM enrollments
 WHERE student_id = 1010
   AND course_id  = 103;

SELECT student_id, gpa
  FROM students
 WHERE student_id = 1010;

PROMPT
PROMPT ============================================================
PROMPT README QUESTION 3
PROMPT The summary below is printed AFTER the ROLLBACK and BEFORE
PROMPT reset_session. Compare it with the P12 output: the rows are
PROMPT gone from the tables, but the counters are unchanged.
PROMPT ============================================================

BEGIN
    registrar_pkg.print_session_summary;
END;
/

PROMPT
PROMPT ============================================================
PROMPT P13 - reset_session, then the summary again: all counters 0
PROMPT ============================================================

BEGIN
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

PROMPT
PROMPT ============================================================
PROMPT END OF PHASE 5.1
PROMPT ============================================================
