-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row to REGISTRAR_LOG
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE   DEFAULT NULL
-- Rules   : R8, R9 (no COMMIT)
-- Author  : ntwari prince | ID: 20251SEN295
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE   DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id,
                                details, logged_by, logged_at)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            p_details, USER, SYSDATE);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5 (rounding part)
-- Author  : Gusenga Arnold | ID: 29820
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student if all rules pass, logs the result
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
-- Rules   : R1-R4 (through fn_can_enroll), R8, R9
-- Author  : Gusenga Arnold | ID: 29820
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  students.student_id%TYPE,
    p_course_id  IN  courses.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_result VARCHAR2(50);
    v_code   courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN
        INSERT INTO enrollments (enrollment_id, student_id, course_id,
                                    enrollment_date, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
                SYSDATE, 'Active');

        SELECT course_code INTO v_code
        FROM   courses
        WHERE  course_id = p_course_id;

        pr_log_action('ENROLL', p_student_id, p_course_id,
                      'Enrolled in ' || v_code);
        p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                      || ' in ' || v_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
        p_message := 'Rejected: ' || v_result;
    END IF;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and saves a score and its letter grade
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  NUMBER
--           p_message       OUT VARCHAR2
-- Rules   : R5, R6, R8, R9
-- Author  : Gusenga Arnold | ID: 29820
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_score      NUMBER;
    v_grade      VARCHAR2(2);
BEGIN
    -- look up the enrollment (used for logging and for the old score)
    BEGIN
        SELECT student_id, course_id, score
        INTO   v_student_id, v_course_id, v_old_score
        FROM   enrollments
        WHERE  enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;   -- the ids stay NULL; UPDATE below reports it
    END;

    -- R5: range check
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id
                      || ': score out of range');
        p_message := 'Rejected: score must be between 0 and 100';
        RETURN;
    END IF;

    v_score := p_score;
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
    SET    score = v_score,
           grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    -- must be tested immediately after the UPDATE
    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL,
                      'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: enrollment not found';
    ELSE
        pr_log_action('SCORE', v_student_id, v_course_id,
                      'Old: ' || NVL(TO_CHAR(v_old_score), 'none')
                      || ', New: ' || v_score);
        p_message := 'Score saved: '
                     || RTRIM(TO_CHAR(v_score, 'FM990.9'), '.')
                     || ' (' || v_grade || ')';
    END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates a student's GPA from graded scores
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE
--           p_new_gpa    OUT students.gpa%TYPE
-- Rules   : R7, R8, R9
-- Author  : Gusenga Arnold | ID: 29820
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
) IS
    v_avg NUMBER;
BEGIN
    SELECT gpa INTO p_old_gpa
    FROM   students
    WHERE  student_id = p_student_id;

    v_avg := fn_student_average(p_student_id);

    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;      -- nothing graded: no change
        RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_avg / 25, 2), 4.00);

    IF p_new_gpa <> NVL(p_old_gpa, -1) THEN
        UPDATE students
        SET    gpa = p_new_gpa
        WHERE  student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, NULL,
                      'Old GPA: ' || p_old_gpa || ', New GPA: ' || p_new_gpa);
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;           -- student does not exist
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/

-- Test block

SET SERVEROUTPUT ON

DECLARE
    v_score NUMBER := 87.3;
    v_msg   VARCHAR2(200);
    v_old   students.gpa%TYPE;
    v_new   students.gpa%TYPE;
BEGIN
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('Rounded 87.3 -> ' || v_score);

    pr_enroll_student(1010, 103, v_msg);   DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_enroll_student(1001, 101, v_msg);   DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_enroll_student(9999, 101, v_msg);   DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_enroll_student(1030, 999, v_msg);   DBMS_OUTPUT.PUT_LINE(v_msg);

    pr_record_score(3,    91.2, v_msg);    DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_record_score(5,    105,  v_msg);    DBMS_OUTPUT.PUT_LINE(v_msg);
    pr_record_score(9999, 80,   v_msg);    DBMS_OUTPUT.PUT_LINE(v_msg);

    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('GPA 1001: ' || v_old || ' -> ' || v_new);
END;
/

SELECT action, COUNT(*) FROM registrar_log GROUP BY action;

ROLLBACK;