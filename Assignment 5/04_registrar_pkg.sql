-- Name: NZIZA Ian | ID: 29188

-- ============================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : NZIZA Ian | ID: 29188
-- ============================================
CREATE OR REPLACE PACKAGE registrar_pkg AS
    PROCEDURE enroll_student (
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    );

    PROCEDURE enroll_student (
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    );

    PROCEDURE record_score (
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    );

    PROCEDURE recalculate_gpa (
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;
END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    g_enrolled        NUMBER := 0;
    g_enroll_rejected NUMBER := 0;
    g_scores_saved    NUMBER := 0;
    g_scores_rejected NUMBER := 0;
    g_gpa_updates     NUMBER := 0;
    g_session_start   TIMESTAMP;
    g_semester        VARCHAR2(50);

    -- ============================================
    -- PROCEDURE: log_action (private)
    -- Purpose : adds one row to REGISTRAR_LOG
    -- Params  : p_action IN, p_student_id IN, p_course_id IN, p_details IN
    -- Rules   : R8, R9
    -- ============================================
    PROCEDURE log_action (
        p_action     IN registrar_log.action%TYPE,
        p_student_id IN registrar_log.student_id%TYPE,
        p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
        p_details    IN registrar_log.details%TYPE DEFAULT NULL
    )
    IS
    BEGIN
        INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
    END log_action;

    -- ============================================
    -- FUNCTION: can_enroll (private)
    -- Purpose : checks if a student can enroll
    -- Params  : p_student_id IN, p_course_id IN
    -- Returns : 'OK' or the first rule that fails
    -- Rules   : R1, R2, R3, R4
    -- ============================================
    FUNCTION can_enroll (
        p_student_id IN students.student_id%TYPE,
        p_course_id  IN courses.course_id%TYPE
    ) RETURN VARCHAR2
    IS
        v_status students.status%TYPE;
        v_gpa    students.gpa%TYPE;
        v_code   courses.course_code%TYPE;
        v_count  NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa
            INTO v_status, v_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF NVL(v_status, 'x') <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        BEGIN
            SELECT course_code
            INTO v_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        IF REGEXP_SUBSTR(v_code, '[0-9]') = reg_constants_pkg.c_level_500_digit
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- ============================================
    -- PROCEDURE: enroll_student (version 1, by course ID)
    -- Purpose : enrolls a student if the rules allow
    -- Params  : p_student_id IN, p_course_id IN, p_message OUT
    -- Rules   : R1, R2, R3, R4, R8, R9
    -- ============================================
    PROCEDURE enroll_student (
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_answer VARCHAR2(100);
        v_code   courses.course_code%TYPE;
    BEGIN
        v_answer := can_enroll(p_student_id, p_course_id);

        IF v_answer = 'OK' THEN
            SELECT course_code
            INTO v_code
            FROM courses
            WHERE course_id = p_course_id;

            INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
            VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, reg_constants_pkg.c_enrollment_active);

            log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id, 'Enrolled in ' || v_code);
            g_enrolled := g_enrolled + 1;
            p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                         || ' in ' || v_code || ' (' || NVL(g_semester, 'n/a') || ')';
        ELSE
            log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id, v_answer);
            g_enroll_rejected := g_enroll_rejected + 1;
            p_message := 'Rejected: ' || v_answer;
        END IF;
    END enroll_student;

    -- ============================================
    -- PROCEDURE: enroll_student (version 2, by course code)
    -- Purpose : finds the course ID, then calls version 1
    -- Params  : p_student_id IN, p_course_code IN, p_message OUT
    -- Rules   : R1, R2, R3, R4, R8, R9
    -- ============================================
    PROCEDURE enroll_student (
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    )
    IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE course_code = p_course_code;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, NULL,
                           'COURSE NOT FOUND (' || p_course_code || ')');
                g_enroll_rejected := g_enroll_rejected + 1;
                p_message := 'Rejected: COURSE NOT FOUND';
                RETURN;
        END;

        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

    -- ============================================
    -- PROCEDURE: record_score
    -- Purpose : saves a score and its grade
    -- Params  : p_enrollment_id IN, p_score IN, p_message OUT
    -- Rules   : R5, R6, R8, R9
    -- ============================================
    PROCEDURE record_score (
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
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

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            log_action(reg_constants_pkg.c_act_score_rejected, v_student_id, v_course_id,
                       'Enrollment ' || p_enrollment_id || ': score out of range (' || p_score || ')');
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: score must be between ' || reg_constants_pkg.c_score_min
                         || ' and ' || reg_constants_pkg.c_score_max;
            RETURN;
        END IF;

        v_score := reg_util_pkg.round_score(p_score);

        UPDATE enrollments
        SET score = v_score,
            grade = reg_util_pkg.letter_grade(v_score)
        WHERE enrollment_id = p_enrollment_id;

        IF SQL%ROWCOUNT = 0 THEN
            log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                       'Enrollment ' || p_enrollment_id || ' not found');
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: enrollment not found';
        ELSE
            log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
                       'Old score: ' || NVL(TO_CHAR(v_old_score), 'none') || ', new score: ' || v_score);
            g_scores_saved := g_scores_saved + 1;
            p_message := 'Score saved: ' || v_score || ' (' || reg_util_pkg.letter_grade(v_score) || ')';
        END IF;
    END record_score;

    -- ============================================
    -- PROCEDURE: recalculate_gpa
    -- Purpose : updates one student's GPA
    -- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
    -- Rules   : R7, R8, R9
    -- ============================================
    PROCEDURE recalculate_gpa (
        p_student_id IN  NUMBER,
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

        SELECT ROUND(AVG(score), 2)
        INTO v_average
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        IF v_average IS NULL THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        p_new_gpa := LEAST(reg_constants_pkg.c_gpa_max,
                           ROUND(v_average / reg_constants_pkg.c_gpa_divisor, 2));

        IF p_new_gpa <> NVL(p_old_gpa, -1) THEN
            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                       'Old GPA: ' || p_old_gpa || ', new GPA: ' || p_new_gpa);
            g_gpa_updates := g_gpa_updates + 1;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

    -- ============================================
    -- PROCEDURE: print_session_summary
    -- Purpose : prints the counters of this session
    -- Params  : none
    -- Rules   : none (reads package state only, writes nothing to the database)
    -- ============================================
    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('SESSION SUMMARY (started ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS') || ')');
        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || g_enrolled);
        DBMS_OUTPUT.PUT_LINE('Rejected: ' || g_enroll_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved: ' || g_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || g_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPA updates: ' || g_gpa_updates);
    END print_session_summary;

    -- ============================================
    -- PROCEDURE: reset_session
    -- Purpose : sets all session counters back to zero
    -- Params  : none
    -- Rules   : none
    -- ============================================
    PROCEDURE reset_session
    IS
    BEGIN
        g_enrolled := 0;
        g_enroll_rejected := 0;
        g_scores_saved := 0;
        g_scores_rejected := 0;
        g_gpa_updates := 0;
    END reset_session;

BEGIN
    g_session_start := SYSTIMESTAMP;

    SELECT TO_CHAR(MAX(semester))
    INTO g_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || NVL(g_semester, 'n/a'));
END registrar_pkg;
/
