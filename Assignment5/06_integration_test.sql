-- =====================================================================
-- FILE    : 06_integration_test.sql              (Phase 5.1)
-- Purpose : prove Registrar Module 2.0 still follows R1-R10.
--           Everything runs in ONE transaction that ends with ROLLBACK,
--           so the database is left exactly as it was.
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- Run as  : Run Script (F5) in SQL Developer, or @06_integration_test.sql
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- Remember the state before the test (used by P15)
VARIABLE v_max_log       NUMBER
VARIABLE v_enroll_before NUMBER

BEGIN
    SELECT NVL(MAX(log_id), 0) INTO :v_max_log       FROM registrar_log;
    SELECT COUNT(*)            INTO :v_enroll_before FROM enrollments;
    DBMS_OUTPUT.PUT_LINE('Before test: ' || :v_enroll_before
                         || ' enrollments, highest log_id = ' || :v_max_log);
END;
/

-- ---------------------------------------------------------------------
-- Test conditions (part of the same transaction)
-- ---------------------------------------------------------------------
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

-- start from clean counters so P12 shows only this test's work
EXEC registrar_pkg.reset_session

-- ---------------------------------------------------------------------
-- P1 - P12
-- ---------------------------------------------------------------------
DECLARE
    v_msg        VARCHAR2(400);
    v_enr_id     enrollments.enrollment_id%TYPE;
    v_seats_id   NUMBER;
    v_seats_code NUMBER;
    v_before     enrollments.score%TYPE;
    v_after      enrollments.score%TYPE;
    v_old_gpa    NUMBER;
    v_new_gpa    NUMBER;

    -- prints one row of the test table: expected, actual, PASS/CHECK
    PROCEDURE show(p_test     IN VARCHAR2,
                   p_expected IN VARCHAR2,
                   p_actual   IN VARCHAR2,
                   p_pass     IN BOOLEAN DEFAULT NULL) IS
        v_pass BOOLEAN;
    BEGIN
        v_pass := NVL(p_pass, INSTR(p_actual, p_expected) > 0);
        DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 4) || '| Expected: ' || p_expected);
        DBMS_OUTPUT.PUT_LINE(RPAD(' ', 4)    || '| Actual  : ' || p_actual);
        DBMS_OUTPUT.PUT_LINE(RPAD(' ', 4)    || '| Result  : '
                             || CASE WHEN v_pass THEN 'PASS' ELSE 'CHECK' END);
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));
    END show;
BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));
    DBMS_OUTPUT.PUT_LINE('REGISTRAR MODULE 2.0 - INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));

    -- P1: normal enrollment by ID
    registrar_pkg.enroll_student(1010, 103, v_msg);
    show('P1', 'Enrolled', v_msg);

    -- P2: R2 duplicate, by course code
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    show('P2', 'Rejected: ALREADY ENROLLED', v_msg);

    -- P3: R4 500-level course, GPA below 3.0
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    show('P3', 'Rejected: GPA TOO LOW', v_msg);

    -- P4: R1 suspended student
    registrar_pkg.enroll_student(1049, 104, v_msg);
    show('P4', 'Rejected: STUDENT NOT ACTIVE', v_msg);

    -- P5: R3 course full (ENG101 capacity lowered to 3)
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    show('P5', 'Rejected: COURSE FULL', v_msg);

    -- P6: unknown course code
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    show('P6', 'Rejected: COURSE NOT FOUND', v_msg);

    -- P7: both seats_left versions agree
    v_seats_id   := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');
    show('P7', '14 / 14', v_seats_id || ' / ' || v_seats_code);

    -- P8: score for the P1 enrollment (id found with SQL, not typed)
    BEGIN
        SELECT enrollment_id INTO v_enr_id
        FROM   enrollments
        WHERE  student_id = 1010
        AND    course_id  = 103;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_enr_id := NULL;
    END;
    registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
    show('P8', 'Score saved: 87.5 (B)',
         v_msg || '   [enrollment_id ' || v_enr_id || ']');

    -- P9: invalid score, stored score must not change
    SELECT score INTO v_before FROM enrollments WHERE enrollment_id = 5;
    registrar_pkg.record_score(5, 105, v_msg);
    SELECT score INTO v_after  FROM enrollments WHERE enrollment_id = 5;
    show('P9', 'Rejected, score unchanged',
         v_msg || '   [before ' || NVL(TO_CHAR(v_before), 'NULL')
               || ', after '    || NVL(TO_CHAR(v_after),  'NULL') || ']',
         v_msg LIKE 'Rejected%'
         AND ((v_before IS NULL AND v_after IS NULL) OR v_before = v_after));

    -- P10: GPA recalculation
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    show('P10', '2.80 -> 3.05',
         NVL(TO_CHAR(v_old_gpa, 'FM0.00'), 'NULL') || ' -> '
         || NVL(TO_CHAR(v_new_gpa, 'FM0.00'), 'NULL'));

    -- P11: tuition
    show('P11', 'RWF 2,100,000 and RWF 1,500,000',
         reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) || ' and '
         || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

    -- P12: session summary
    DBMS_OUTPUT.PUT_LINE('P12 | Expected: Enrolled 1, Rejected 5, Scores saved 1, '
                         || 'Scores rejected 1, GPA updates 1');
    registrar_pkg.print_session_summary;
END;
/

-- ---------------------------------------------------------------------
-- P14: private routine called from outside the package.
-- Uncomment, run, take the screenshot of PLS-00302, then comment it again.
-- ---------------------------------------------------------------------
-- BEGIN
--     DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /

-- Log rows written by the test (visible before the rollback)
SELECT log_id, action, student_id, course_id, details
FROM   registrar_log
WHERE  log_id > :v_max_log
ORDER  BY log_id;

-- ---------------------------------------------------------------------
-- End of the transaction: undo everything
-- ---------------------------------------------------------------------
ROLLBACK;

-- ---------------------------------------------------------------------
-- P15: database back to its original state
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS enrollments_after_rollback,
       CASE WHEN COUNT(*) = 75 THEN 'PASS' ELSE 'CHECK' END AS p15_enrollments
FROM   enrollments;

SELECT COUNT(*) AS test_rows_in_log,
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'CHECK' END AS p15_log
FROM   registrar_log
WHERE  log_id > :v_max_log;

SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT course_id, max_students FROM courses WHERE course_id = 115;

-- ---------------------------------------------------------------------
-- README question 3: summary AFTER the rollback, BEFORE reset_session.
-- Package variables are not part of the transaction, so the counters
-- still show the test's numbers.
-- ---------------------------------------------------------------------
EXEC registrar_pkg.print_session_summary

-- ---------------------------------------------------------------------
-- P13: reset, then summary -> all counters 0
-- ---------------------------------------------------------------------
EXEC registrar_pkg.reset_session
EXEC registrar_pkg.print_session_summary
