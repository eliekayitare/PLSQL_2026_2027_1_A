-- =====================================================================
-- Assignment 5 - Script 06: Integration Test (Phase 5.1)
-- Author : Shumbusho Benjamin B | ID: 28841
-- Executes within a single transaction and rolls back changes at the end.
-- Run as a script (F5) in SQL Developer or SQL*Plus.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- Record starting max log_id so we only inspect rows added during this run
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
    -- Zero out session counters before starting test cases
    registrar_pkg.reset_session;

    -- -----------------------------------------------------------------
    -- Temporary setup for specific test scenarios
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('===== Test conditions =====');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    DBMS_OUTPUT.PUT_LINE('Student 1049 suspended (' || SQL%ROWCOUNT || ' row)');
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('Course 115 max_students = 3 (' || SQL%ROWCOUNT || ' row)');

    -- -----------------------------------------------------------------
    -- P1-P6: Enrollment scenarios (both course_id and course_code overloads)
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
    -- P7: Check open seats using both seats_left overloads
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== Seats =====');
    DBMS_OUTPUT.PUT_LINE('P7  seats_left(103) = ' || reg_util_pkg.seats_left(103)
                         || ', seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

    -- -----------------------------------------------------------------
    -- P8-P9: Valid score entry and out-of-range score rejection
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
    -- P10: Recalculate GPA after recording a new score
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== GPA =====');
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10 recalculate_gpa(1010)   : ' || TO_CHAR(v_old_gpa, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    -- -----------------------------------------------------------------
    -- P11: Check formatted tuition output
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== Tuition =====');
    DBMS_OUTPUT.PUT_LINE('P11 tuition 1001 = '
        || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
        || ', tuition 1010 = '
        || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

    -- -----------------------------------------------------------------
    -- P12: View session counters before rolling back
    -- -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== P12 session summary =====');
    registrar_pkg.print_session_summary;
END;
/

-- Review log rows created during this test run
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
WHERE  log_id > :g_log_start
GROUP  BY action
ORDER  BY action;

-- ---------------------------------------------------------------------
-- P14: Verify encapsulation (can_enroll is private to the package body).
-- Uncomment temporarily to trigger PLS-00302, then comment back out.
-- ---------------------------------------------------------------------
-- BEGIN
--     DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /

-- ---------------------------------------------------------------------
-- Roll back all test DML changes
-- ---------------------------------------------------------------------
ROLLBACK;

-- ---------------------------------------------------------------------
-- Inspect session counters AFTER ROLLBACK and BEFORE reset_session
-- (Package state stays in memory across transaction rollbacks)
-- ---------------------------------------------------------------------
EXEC registrar_pkg.print_session_summary

-- ---------------------------------------------------------------------
-- P13: Reset counters and verify they return to zero
-- ---------------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== P13 reset_session + summary =====');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- ---------------------------------------------------------------------
-- P15: Verify tables match their state prior to the test run
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS enrollment_rows FROM enrollments;              -- 75

SELECT COUNT(*) AS test_rows_in_log
FROM   registrar_log
WHERE  log_id > :g_log_start;                                     -- 0

SELECT student_id, status       FROM students WHERE student_id = 1049;  -- Active
SELECT course_id, max_students  FROM courses  WHERE course_id  = 115;   -- 35
SELECT student_id, gpa          FROM students WHERE student_id = 1010;  -- 2.8
