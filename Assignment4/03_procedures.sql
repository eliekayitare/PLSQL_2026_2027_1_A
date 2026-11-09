-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4 (Project): The AUCA Registrar Module
-- Phase 2 : Core Procedures (30 pts)
-- Script  : 03_procedures.sql
-- Run as  : lecturer (XEPDB1), after 01_ and 02_ scripts
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- Rule R9: no procedure below contains COMMIT or ROLLBACK.
-- The ROLLBACK statements in the test blocks at the end of this
-- file belong to the calling programs, not to the procedures.
-- ============================================================

SET SERVEROUTPUT ON


-- ============================================
-- PROCEDURE: pr_log_action
-- Purpose  : writes one row into REGISTRAR_LOG
-- Params   : p_action     IN registrar_log.action%TYPE
--            p_student_id IN registrar_log.student_id%TYPE
--            p_course_id  IN registrar_log.course_id%TYPE  DEFAULT NULL
--            p_details    IN registrar_log.details%TYPE    DEFAULT NULL
-- Rules    : R8 (logged_by = USER and logged_at = SYSDATE come
--            from the column defaults)
-- Author   : Cedrick Rukundo | ID: 27946
-- ============================================
CREATE OR REPLACE PROCEDURE pr_log_action ( p_action IN registrar_log.action%TYPE, p_student_id IN registrar_log.student_id%TYPE,
p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL, p_details IN registrar_log.details%TYPE DEFAULT NULL) IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id,
            p_course_id, SUBSTR(p_details, 1, 400));
END pr_log_action;
/


-- ============================================
-- PROCEDURE: pr_round_score
-- Purpose  : rounds a score to the nearest 0.5 and hands it back in the same parameter
-- Params   : p_score IN OUT enrollments.score%TYPE (NULL stays NULL)
-- Rules    : R5 (e.g. 87.3 becomes 87.5)
-- Author   : Cedrick Rukundo | ID: 27946
-- ============================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT enrollments.score%TYPE
) IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/


-- ============================================
-- PROCEDURE: pr_enroll_student
-- Purpose  : enrolls a student in a course if the rules allow it
-- Params   : p_student_id IN  students.student_id%TYPE
--            p_course_id  IN  courses.course_id%TYPE
--            p_message    OUT VARCHAR2
--              'Enrolled: [student name] in [course code]'
--              or 'Rejected: [reason]'
-- Uses     : fn_can_enroll, fn_student_name, pr_log_action
-- Rules    : R1, R2, R3, R4 (through fn_can_enroll), R8
-- Author   : Cedrick Rukundo | ID: 27946
-- ============================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  students.student_id%TYPE,
    p_course_id  IN  courses.course_id%TYPE,
    p_message    OUT VARCHAR2 )
    IS
    v_result      VARCHAR2(30);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN
        INSERT INTO enrollments
               (enrollment_id, student_id, course_id,
                enrollment_date, grade, score, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
                SYSDATE, NULL, NULL, 'Active');

        SELECT course_code
        INTO   v_course_code
        FROM   courses
        WHERE  course_id = p_course_id;

        pr_log_action('ENROLL', p_student_id, p_course_id,
                      'Enrolled in ' || v_course_code);
        p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                     || ' in ' || v_course_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
        p_message := 'Rejected: ' || v_result;
    END IF;
EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN   -- safety net for the UNIQUE(student, course)
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id,
                      'ALREADY ENROLLED');
        p_message := 'Rejected: ALREADY ENROLLED';
END pr_enroll_student;
/


-- ============================================
-- PROCEDURE: pr_record_score
-- Purpose  : saves a score and its letter grade for an enrollment
-- Params   : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--            p_score         IN  enrollments.score%TYPE
--            p_message       OUT VARCHAR2
--              'Score saved: 87.5 (B)' or 'Rejected: [reason]'
-- Uses     : pr_round_score, fn_letter_grade, pr_log_action
-- Rules    : R5, R6, R8
-- Author   : Cedrick Rukundo | ID: 27946
-- ============================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  enrollments.score%TYPE,
    p_message       OUT VARCHAR2
) IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_score      NUMBER;   -- plain NUMBER: it may hold an invalid value (e.g. 105)
    v_grade      enrollments.grade%TYPE;

    -- Formats a number without useless zeros (91 -> '91', 87.5 -> '87.5')
    FUNCTION fmt (p_number IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_number IS NULL THEN
            RETURN 'none';
        END IF;
        RETURN RTRIM(TO_CHAR(p_number, 'FM990.99',
                             'NLS_NUMERIC_CHARACTERS=''.,'''), '.');
    END fmt;
BEGIN
    -- Student, course and old score for the log (MAX never raises
    -- NO_DATA_FOUND: it gives NULL when the enrollment does not exist)
    SELECT MAX(student_id), MAX(course_id), MAX(score)
    INTO   v_student_id, v_course_id, v_old_score
    FROM   enrollments
    WHERE  enrollment_id = p_enrollment_id;

    -- R5: the score must be between 0 and 100
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Score ' || fmt(p_score) || ' is outside 0-100 (enrollment '
                      || p_enrollment_id || ')');
        p_message := 'Rejected: score must be between 0 and 100';
        RETURN;
    END IF;

    v_score := p_score;
    pr_round_score(v_score);              -- R5: nearest 0.5
    v_grade := fn_letter_grade(v_score);  -- R6

    UPDATE enrollments
    SET    score = v_score,
           grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    -- SQL%ROWCOUNT = 0 means no enrollment has this ID
    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL,
                      'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: enrollment not found';
    ELSE
        pr_log_action('SCORE', v_student_id, v_course_id,
                      'Score changed from ' || fmt(v_old_score) || ' to '
                      || fmt(v_score) || ' (' || v_grade || ') for enrollment '
                      || p_enrollment_id);
        p_message := 'Score saved: ' || fmt(v_score) || ' (' || v_grade || ')';
    END IF;
END pr_record_score;
/


-- ============================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose  : recalculates the GPA of one student
-- Params   : p_student_id IN  students.student_id%TYPE
--            p_old_gpa    OUT students.gpa%TYPE  (GPA before the call)
--            p_new_gpa    OUT students.gpa%TYPE  (GPA after the call)
--            With no graded course (or no change) both OUT
--            parameters hold the current GPA and nothing changes.
-- Uses     : fn_student_average, pr_log_action
-- Rules    : R7 (average / 25, 2 decimals, never above 4.00), R8
-- Author   : Cedrick Rukundo | ID: 27946
-- ============================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
) IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
    v_average NUMBER;
BEGIN
    BEGIN
        SELECT gpa
        INTO   v_old_gpa
        FROM   students
        WHERE  student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN       -- unknown student: nothing to do
            p_old_gpa := NULL;
            p_new_gpa := NULL;
            RETURN;
    END;

    v_new_gpa := v_old_gpa;           -- default: nothing changes
    v_average := fn_student_average(p_student_id);

    IF v_average IS NOT NULL THEN     -- at least one graded course
        v_new_gpa := LEAST(ROUND(v_average / 25, 2), 4);

        IF v_old_gpa IS NULL OR v_new_gpa <> v_old_gpa THEN
            UPDATE students
            SET    gpa = v_new_gpa
            WHERE  student_id = p_student_id;

            pr_log_action('GPA_UPDATE', p_student_id, NULL,
                'GPA changed from '
                || NVL(TO_CHAR(v_old_gpa, 'FM0.00',
                               'NLS_NUMERIC_CHARACTERS=''.,'''), 'none')
                || ' to '
                || TO_CHAR(v_new_gpa, 'FM0.00',
                           'NLS_NUMERIC_CHARACTERS=''.,'''));
        END IF;
    END IF;

    p_old_gpa := v_old_gpa;
    p_new_gpa := v_new_gpa;
END pr_recalculate_gpa;
/


-- ============================================================
-- TEST BLOCKS (every block that changes data ends with ROLLBACK)
-- ============================================================

-- ------------------------------------------------------------
-- Test 1: pr_round_score (87.3 must become 87.5)
-- ------------------------------------------------------------
DECLARE
    v_score NUMBER;
BEGIN
    v_score := 87.3;
    DBMS_OUTPUT.PUT_LINE('Before the call: ' || v_score);
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('After the call : ' || v_score);

    v_score := 91.2;  pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('91.2  -> ' || v_score);
    v_score := 74.75; pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('74.75 -> ' || v_score);
    v_score := 59.7;  pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('59.7  -> ' || v_score);
    v_score := 100;   pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('100   -> ' || v_score);
END;
/

-- ------------------------------------------------------------
-- Test 2: pr_log_action (with and without the DEFAULT parameters)
-- ------------------------------------------------------------
BEGIN
    pr_log_action('ENROLL', 1001);                              -- defaults used
    pr_log_action('GPA_UPDATE', 1001, 101, 'Test log message'); -- all parameters

    FOR r IN (SELECT log_id, action, student_id, course_id, details, logged_by
              FROM   registrar_log
              ORDER BY log_id) LOOP
        DBMS_OUTPUT.PUT_LINE(r.log_id || ' | ' || r.action || ' | ' || r.student_id
                             || ' | ' || r.course_id || ' | ' || r.details
                             || ' | ' || r.logged_by);
    END LOOP;
    ROLLBACK;
END;
/

-- ------------------------------------------------------------
-- Test 3: pr_enroll_student and pr_record_score
-- ------------------------------------------------------------
DECLARE
    v_message       VARCHAR2(200);
    v_enrollment_id enrollments.enrollment_id%TYPE;
BEGIN
    pr_enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('Enroll 1010 in 103 : ' || v_message);
    pr_enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('Enroll 1010 in 103 : ' || v_message);
    pr_enroll_student(9999, 101, v_message);
    DBMS_OUTPUT.PUT_LINE('Enroll 9999 in 101 : ' || v_message);
    pr_enroll_student(1030, 999, v_message);
    DBMS_OUTPUT.PUT_LINE('Enroll 1030 in 999 : ' || v_message);

    -- the ID of the new enrollment is found with SQL (not typed)
    SELECT enrollment_id
    INTO   v_enrollment_id
    FROM   enrollments
    WHERE  student_id = 1010 AND course_id = 103;

    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('Score 87.3         : ' || v_message);
    pr_record_score(v_enrollment_id, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('Score 105          : ' || v_message);
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('Score 80, enr. 9999: ' || v_message);

    DBMS_OUTPUT.PUT_LINE('--- REGISTRAR_LOG ---');
    FOR r IN (SELECT log_id, action, student_id, course_id, details
              FROM   registrar_log
              ORDER BY log_id) LOOP
        DBMS_OUTPUT.PUT_LINE(r.log_id || ' | ' || r.action || ' | ' || r.student_id
                             || ' | ' || r.course_id || ' | ' || r.details);
    END LOOP;
    ROLLBACK;
END;
/

-- ------------------------------------------------------------
-- Test 4: pr_recalculate_gpa
-- (student 1050: stored GPA 3.00, R7 GPA 3.62 in the baseline)
-- ------------------------------------------------------------
DECLARE
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    pr_recalculate_gpa(1050, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('1st call, student 1050: ' || v_old || ' -> ' || v_new);
    pr_recalculate_gpa(1050, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('2nd call, student 1050: ' || v_old || ' -> ' || v_new
                         || ' (no change, no second log row)');
    pr_recalculate_gpa(9999, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('Unknown student 9999  : old=[' || v_old || '] new=[' || v_new || ']');

    FOR r IN (SELECT log_id, action, student_id, details
              FROM   registrar_log
              ORDER BY log_id) LOOP
        DBMS_OUTPUT.PUT_LINE(r.log_id || ' | ' || r.action || ' | ' || r.student_id
                             || ' | ' || r.details);
    END LOOP;
    ROLLBACK;
END;
/

-- ============================================================
-- Checks: nothing was left behind and all procedures are VALID
-- ============================================================
SELECT (SELECT COUNT(*) FROM enrollments)    AS enrollments_rows,
       (SELECT COUNT(*) FROM registrar_log)  AS log_rows,
       (SELECT gpa FROM students WHERE student_id = 1050) AS gpa_1050
FROM   dual;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                       'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA')
ORDER BY object_name;
