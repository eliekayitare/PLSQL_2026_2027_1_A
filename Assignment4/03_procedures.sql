-- =====================================================================
-- Assignment 4
-- Script 3
-- GAJU Belyse | ID: 28915
-- =====================================================================

SET SERVEROUTPUT ON

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : sole procedure responsible for inserting rows into REGISTRAR_LOG
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE  DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE    DEFAULT NULL
-- Rules   : R8, R9
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE   DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log
        (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES
        (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
         SUBSTR(p_details, 1, 400), USER, SYSDATE);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a numeric score to the nearest 0.5 in place
-- Params  : p_score IN OUT enrollments.score%TYPE
-- Rules   : R5
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT enrollments.score%TYPE
)
IS
BEGIN
    -- Multiplying by 2, rounding, and dividing by 2 snaps values to 0.5 steps;
    -- NULL stays NULL.
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student when fn_can_enroll returns 'OK', or logs why not
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
-- Rules   : R1-R4 (via fn_can_enroll), R8, R9
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  students.student_id%TYPE,
    p_course_id  IN  courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_check       VARCHAR2(30);
    v_course_code courses.course_code%TYPE;
    v_new_id      enrollments.enrollment_id%TYPE;
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);

    IF v_check = 'OK' THEN
        SELECT course_code
        INTO   v_course_code
        FROM   courses
        WHERE  course_id = p_course_id;

        INSERT INTO enrollments
            (enrollment_id, student_id, course_id, enrollment_date,
             grade, score, status)
        VALUES
            (enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE),
             NULL, NULL, 'Active')
        RETURNING enrollment_id INTO v_new_id;

        pr_log_action(p_action     => 'ENROLL',
                      p_student_id => p_student_id,
                      p_course_id  => p_course_id,
                      p_details    => 'Enrollment ' || v_new_id || ' created in '
                                      || v_course_code);

        p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                     || ' in ' || v_course_code;
    ELSE
        pr_log_action(p_action     => 'ENROLL_REJECTED',
                      p_student_id => p_student_id,
                      p_course_id  => p_course_id,
                      p_details    => v_check);

        p_message := 'Rejected: ' || v_check;
    END IF;

EXCEPTION
    -- Guard against a race condition where another session inserts the same
    -- student-course pair between fn_can_enroll and the INSERT statement.
    WHEN DUP_VAL_ON_INDEX THEN
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id,
                      'ALREADY ENROLLED (caught by unique constraint)');
        p_message := 'Rejected: ALREADY ENROLLED';
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds, and records a score and letter grade
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2
-- Rules   : R5 (range + pr_round_score), R6 (fn_letter_grade), R8, R9
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  enrollments.score%TYPE,
    p_message       OUT VARCHAR2
)
IS
    -- Use an unconstrained NUMBER copy so out-of-range inputs like 1000
    -- reach the range check instead of raising a numeric precision error first.
    v_score      NUMBER := p_score;
    v_grade      enrollments.grade%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
BEGIN
    -- MAX() returns NULLs when no row matches, allowing SQL%ROWCOUNT on the
    -- subsequent UPDATE to handle missing enrollment IDs cleanly.
    SELECT MAX(score), MAX(student_id), MAX(course_id)
    INTO   v_old_score, v_student_id, v_course_id
    FROM   enrollments
    WHERE  enrollment_id = p_enrollment_id;

    -- R5 range check runs before any data modification
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id || ': score '
                      || NVL(TO_CHAR(p_score), 'NULL')
                      || ' is outside 0-100, score left unchanged');
        p_message := 'Rejected: score ' || NVL(TO_CHAR(p_score), 'NULL')
                     || ' must be between 0 and 100';
        RETURN;
    END IF;

    pr_round_score(v_score);                 -- R5 rounding
    v_grade := fn_letter_grade(v_score);     -- R6 letter grade

    UPDATE enrollments
    SET    score = v_score,
           grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL,
                      'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
    ELSE
        pr_log_action('SCORE', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id || ': old score '
                      || NVL(TO_CHAR(v_old_score), 'none')
                      || ', new score ' || v_score || ' (' || v_grade || ')');
        p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : updates a single student's GPA from graded scores when changed
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE
--           p_new_gpa    OUT students.gpa%TYPE
-- Rules   : R7 (via fn_student_average), R8, R9
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_avg NUMBER;
BEGIN
    SELECT gpa
    INTO   p_old_gpa
    FROM   students
    WHERE  student_id = p_student_id;

    v_avg := fn_student_average(p_student_id);

    -- Leave GPA unchanged if the student has no graded courses
    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_avg / 25, 2), 4);

    -- Only update and log when the GPA actually changes
    IF p_old_gpa IS NULL OR p_new_gpa <> p_old_gpa THEN
        UPDATE students
        SET    gpa = p_new_gpa
        WHERE  student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, NULL,
                      'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'none')
                      || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00')
                      || ' (average ' || v_avg || ')');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/

-- Check procedure compilation status
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type = 'PROCEDURE'
AND    object_name LIKE 'PR\_%' ESCAPE '\'
ORDER  BY object_name;

-- =====================================================================
-- Phase 2 unit tests (rolled back at the end so Script 05 starts clean)
-- =====================================================================

-- Test 2.2: pr_round_score
DECLARE
    v_score enrollments.score%TYPE := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- 2.2 pr_round_score ---');
    DBMS_OUTPUT.PUT_LINE('Before the call: ' || v_score);
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('After the call : ' || v_score);

    v_score := 91.2;  pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('91.2  -> ' || v_score);
    v_score := 64.75; pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('64.75 -> ' || v_score);
END;
/

-- Tests 2.1, 2.3, 2.4, and 2.5
DECLARE
    v_msg     VARCHAR2(200);
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- 2.1 pr_log_action (defaults used) ---');
    pr_log_action('ENROLL', 1001);
    DBMS_OUTPUT.PUT_LINE('pr_log_action called with defaults (see log query below)');

    DBMS_OUTPUT.PUT_LINE('--- 2.3 pr_enroll_student ---');
    pr_enroll_student(1010, 103, v_msg);  DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_enroll_student(1001, 101, v_msg);  DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_enroll_student(1016, 110, v_msg);  DBMS_OUTPUT.PUT_LINE(v_msg);

    DBMS_OUTPUT.PUT_LINE('--- 2.4 pr_record_score ---');
    pr_record_score(3, 91.2, v_msg);      DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_record_score(5, 105, v_msg);       DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_record_score(9999, 80, v_msg);     DBMS_OUTPUT.PUT_LINE(v_msg);

    DBMS_OUTPUT.PUT_LINE('--- 2.5 pr_recalculate_gpa ---');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('1001: ' || TO_CHAR(v_old_gpa, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
END;
/

SELECT log_id, action, student_id, course_id, details, logged_by,
       TO_CHAR(logged_at, 'DD-MON-YYYY HH24:MI:SS') AS logged_at
FROM   registrar_log
ORDER  BY log_id;

ROLLBACK;