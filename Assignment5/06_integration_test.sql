-- =====================================================================
-- Assignment 5 - Script 06 : integration test (Phase 5.1)
-- Author : Semigabo Irakoze Klevis | ID: 27974
-- Everything below runs in ONE transaction and is undone by the
-- ROLLBACK near the end. Run with F5 (Run Script).
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- highest log_id before the test, so only this run's rows are counted
VARIABLE g_log_start NUMBER
EXEC SELECT NVL(MAX(log_id), 0) INTO :g_log_start FROM registrar_log;

DECLARE
    v_msg          VARCHAR2(400);
    v_enr_id       enrollments.enrollment_id%TYPE;
    v_score_before enrollments.score%TYPE;
    v_score_after  enrollments.score%TYPE;
    v_old_gpa      NUMBER;
    v_new_gpa      NUMBER;
BEGIN
    -- counters may hold values from earlier calls in this session
    registrar_pkg.reset_session;

    -- -----------------------------------------------------------------
    -- Test conditions
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('===== Test conditions =====');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    DBMS_OUTPUT.PUT_LINE('Student 1049 suspended (' || SQL%ROWCOUNT || ' row)');
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('Course 115 max_students = 3 (' || SQL%ROWCOUNT || ' row)');

    -- -----------------------------------------------------------------
    -- P1-P6 enrollment requests (ID version and course-code version)
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== Enrollment =====');
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1  enroll_student(1010, 103)      : ' || v_msg);

    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2  enroll_student(1001, ''CS101'')  : ' || v_msg);

    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3  enroll_student(1016, ''CS501'')  : ' || v_msg);

    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4  enroll_student(1049, 104)      : ' || v_msg);

    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5  enroll_student(1020, ''ENG101'') : ' || v_msg);

    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6  enroll_student(1030, ''XX999'')  : ' || v_msg);

    -- -----------------------------------------------------------------
    -- P7 both versions of seats_left
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== Seats =====');
    DBMS_OUTPUT.PUT_LINE('P7  seats_left(103) = ' || reg_util_pkg.seats_left(103)
                         || ', seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

    -- -----------------------------------------------------------------
    -- P8-P9 scores (the P1 enrollment ID is found with SQL)
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== Scores =====');
    SELECT enrollment_id
    INTO   v_enr_id
    FROM   enrollments
    WHERE  student_id = 1010
    AND    course_id  = 103;

    registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8  record_score(' || v_enr_id || ', 87.3) : ' || v_msg);

    SELECT score INTO v_score_before FROM enrollments WHERE enrollment_id = 5;
    registrar_pkg.record_score(5, 105, v_msg);
    SELECT score INTO v_score_after  FROM enrollments WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('P9  record_score(5, 105)    : ' || v_msg
                         || ' | score before ' || NVL(TO_CHAR(v_score_before), 'NULL')
                         || ', after ' || NVL(TO_CHAR(v_score_after), 'NULL'));

    -- -----------------------------------------------------------------
    -- P10 GPA
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== GPA =====');
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10 recalculate_gpa(1010)   : ' || TO_CHAR(v_old_gpa, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    -- -----------------------------------------------------------------
    -- P11 tuition
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== Tuition =====');
    DBMS_OUTPUT.PUT_LINE('P11 tuition 1001 = '
        || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
        || ', tuition 1010 = '
        || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

    -- -----------------------------------------------------------------
    -- P12 session summary
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== P12 session summary =====');
    registrar_pkg.print_session_summary;
END;
/

-- the log rows written by this run, still inside the transaction
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
WHERE  log_id > :g_log_start
GROUP  BY action
ORDER  BY action;

-- ---------------------------------------------------------------------
-- P14 can_enroll is private: calling it from outside the package
-- fails to compile with PLS-00302. Uncomment the block once, run it,
-- take the screenshot, then comment it out again.
-- ---------------------------------------------------------------------
-- BEGIN
--     DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /

-- ---------------------------------------------------------------------
-- Undo the whole test
-- ---------------------------------------------------------------------
ROLLBACK;

-- ---------------------------------------------------------------------
-- README question 3: the summary again AFTER the ROLLBACK and BEFORE
-- reset_session. (P13 is placed after this on purpose, otherwise the
-- counters would already be 0 and the question could not be answered.)
-- ---------------------------------------------------------------------
EXEC registrar_pkg.print_session_summary

-- ---------------------------------------------------------------------
-- P13 reset_session, then the summary: all counters 0
-- ---------------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== P13 reset_session + summary =====');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- ---------------------------------------------------------------------
-- P15 proof that the data is back to its original state
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS enrollment_rows FROM enrollments;              -- 75

SELECT COUNT(*) AS test_rows_in_log
FROM   registrar_log
WHERE  log_id > :g_log_start;                                     -- 0

SELECT student_id, status       FROM students WHERE student_id = 1049;  -- Active
SELECT course_id, max_students  FROM courses  WHERE course_id  = 115;   -- 35
SELECT student_id, gpa          FROM students WHERE student_id = 1010;  -- 2.8
