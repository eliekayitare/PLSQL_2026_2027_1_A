-- ===========================================
-- script  : 03_procedures
-- purpose : core registrar procedures for logging, enrollment, scoring and GPA
-- rules   : r1-r9
-- author  : David Iyera
-- id      : 28055
-- ===========================================

-- ===========================================
-- procedure : pr_log_action
-- purpose   : inserts one audit row into registrar_log; no commit/rollback inside
-- params    : p_action IN VARCHAR2, p_student_id IN NUMBER,
--             p_course_id IN NUMBER DEFAULT NULL,
--             p_details   IN VARCHAR2 DEFAULT NULL
-- rules     : r8
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE  DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE     DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log
        (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES
        (registrar_log_seq.nextval, p_action, p_student_id, p_course_id,
         p_details, USER, SYSDATE);
END pr_log_action;
/

-- ===========================================
-- procedure : pr_round_score
-- purpose   : rounds a score to the nearest 0.5 (in-out parameter)
-- params    : p_score IN OUT NUMBER
-- rules     : r5
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('Rounded score = ' || TO_CHAR(v_score));
END;
/

-- ===========================================
-- procedure : pr_enroll_student
-- purpose   : validates enrollment rules and inserts the row (or rejects)
-- params    : p_student_id IN students.student_id%TYPE,
--             p_course_id  IN courses.course_id%TYPE,
--             p_message    OUT VARCHAR2
-- rules     : r1, r2, r3, r4, r8, r9
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN  students.student_id%TYPE,
    p_course_id  IN  courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_check       VARCHAR2(30);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);

    IF v_check = 'ok' THEN
        INSERT INTO enrollments
            (enrollment_id, student_id, course_id, enrollment_date,
             grade, score, status)
        VALUES
            (enrollment_seq.nextval, p_student_id, p_course_id,
             SYSDATE, NULL, NULL, 'Active');

        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;

        pr_log_action('enroll', p_student_id, p_course_id,
                      'enrolled in ' || v_course_code);

        p_message := 'ENROLLED: ' || fn_student_name(p_student_id) ||
                     ' in ' || v_course_code;
    ELSE
        pr_log_action('enroll_rejected', p_student_id, p_course_id, v_check);
        p_message := 'REJECTED: ' || v_check;
    END IF;
EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        pr_log_action('enroll_rejected', p_student_id, p_course_id,
                      'already enrolled');
        p_message := 'REJECTED: already enrolled';
END pr_enroll_student;
/

-- ===========================================
-- procedure : pr_record_score
-- purpose   : validates, rounds and stores a score with its letter grade
-- params    : p_enrollment_id IN enrollments.enrollment_id%TYPE,
--             p_score         IN NUMBER,
--             p_message       OUT VARCHAR2
-- rules     : r5, r6, r8, r9
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN  enrollments.enrollment_id%TYPE,
    p_score         IN  NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_score      NUMBER := p_score;
    v_old_score  enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_grade      enrollments.grade%TYPE;
BEGIN
    -- Reject immediately when score is out of range
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        BEGIN
            SELECT student_id, course_id
              INTO v_student_id, v_course_id
              FROM enrollments
             WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_student_id := NULL;
                v_course_id  := NULL;
        END;

        pr_log_action('score_rejected', v_student_id, v_course_id,
                      'invalid score ' || NVL(TO_CHAR(p_score), 'null') ||
                      ' for enrollment ' || p_enrollment_id);

        p_message := 'REJECTED: score must be between 0 and 100';
        RETURN;
    END IF;

    -- Fetch the enrollment row
    BEGIN
        SELECT student_id, course_id, score
          INTO v_student_id, v_course_id, v_old_score
          FROM enrollments
         WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pr_log_action('score_rejected', NULL, NULL,
                          'enrollment not found: ' || p_enrollment_id);
            p_message := 'REJECTED: enrollment not found';
            RETURN;
    END;

    -- r5: round to nearest 0.5; r6: derive letter grade
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
       SET score = v_score,
           grade = v_grade
     WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 1 THEN
        pr_log_action('score', v_student_id, v_course_id,
                      'enrollment ' || p_enrollment_id || ': ' ||
                      NVL(TO_CHAR(v_old_score), 'null') || ' -> ' || TO_CHAR(v_score));
        p_message := 'SCORE SAVED: ' || TO_CHAR(v_score) || ' (' || v_grade || ')';
    ELSE
        pr_log_action('score_rejected', v_student_id, v_course_id,
                      'update affected 0 rows for enrollment ' || p_enrollment_id);
        p_message := 'REJECTED: enrollment not found';
    END IF;
END pr_record_score;
/

-- ===========================================
-- procedure : pr_recalculate_gpa
-- purpose   : recalculates a student's GPA from graded scores (average/25, capped at 4.00)
--             and updates the students table when the value changes
-- params    : p_student_id IN  students.student_id%TYPE,
--             p_old_gpa    OUT NUMBER,
--             p_new_gpa    OUT NUMBER
-- rules     : r7, r8, r9
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  students.student_id%TYPE,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
)
IS
    v_average NUMBER;
BEGIN
    SELECT gpa
      INTO p_old_gpa
      FROM students
     WHERE student_id = p_student_id;

    p_new_gpa := p_old_gpa;
    v_average  := fn_student_average(p_student_id);

    -- No graded scores means nothing to update
    IF v_average IS NULL THEN RETURN; END IF;

    p_new_gpa := LEAST(4.00, ROUND(v_average / 25, 2));

    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN
        UPDATE students
           SET gpa = p_new_gpa
         WHERE student_id = p_student_id;

        pr_log_action('gpa_update', p_student_id, NULL,
                      'gpa ' || NVL(TO_CHAR(p_old_gpa), 'null') ||
                      ' -> ' || TO_CHAR(p_new_gpa));
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/
