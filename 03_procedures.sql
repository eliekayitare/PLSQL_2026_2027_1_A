-- NZIZA Ian | ID: 29188

-- ============================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG
-- Params  : p_action IN, p_student_id IN, p_course_id IN, p_details IN
-- Rules   : R8, R9
-- ============================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END pr_log_action;
/

-- ============================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5, R9
-- ============================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('Rounded score: ' || v_score);
END;
/

-- ============================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student after checking the rules
-- Params  : p_student_id IN, p_course_id IN, p_message OUT
-- Rules   : R1, R2, R3, R4, R8, R9
-- ============================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_answer VARCHAR2(100);
    v_code   courses.course_code%TYPE;
BEGIN
    v_answer := fn_can_enroll(p_student_id, p_course_id);

    IF v_answer = 'OK' THEN
        SELECT course_code
        INTO v_code
        FROM courses
        WHERE course_id = p_course_id;

        INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active');

        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled in ' || v_code);
        p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' [' || v_code || ']';
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_answer);
        p_message := 'Rejected: ' || v_answer;
    END IF;
END pr_enroll_student;
/

-- ============================================
-- PROCEDURE: pr_record_score
-- Purpose : saves a validated score and grade
-- Params  : p_enrollment_id IN, p_score IN, p_message OUT
-- Rules   : R5, R6, R8, R9
-- ============================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN enrollments.score%TYPE,
    p_message       OUT VARCHAR2
)
IS
    v_score      enrollments.score%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
BEGIN
    BEGIN
        SELECT student_id, course_id, score
        INTO v_student_id, v_course_id, v_old_score
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;
    END;

    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id || ': score out of range (' || p_score || ')');
        p_message := 'Rejected: score must be between 0 and 100';
        RETURN;
    END IF;

    v_score := p_score;
    pr_round_score(v_score);

    UPDATE enrollments
    SET score = v_score,
        grade = fn_letter_grade(v_score)
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL,
                      'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: enrollment not found';
    ELSE
        pr_log_action('SCORE', v_student_id, v_course_id,
                      'Old score: ' || NVL(TO_CHAR(v_old_score), 'none') || ', new score: ' || v_score);
        p_message := 'Score saved: ' || v_score || ' (' || fn_letter_grade(v_score) || ')';
    END IF;
END pr_record_score;
/

-- ============================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates one student's GPA
-- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
-- Rules   : R7, R8, R9
-- ============================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    v_average := fn_student_average(p_student_id);

    IF v_average IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    p_new_gpa := LEAST(4, ROUND(v_average / 25, 2));

    IF p_new_gpa <> NVL(p_old_gpa, -1) THEN
        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, NULL,
                      'Old GPA: ' || p_old_gpa || ', new GPA: ' || p_new_gpa);
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/
