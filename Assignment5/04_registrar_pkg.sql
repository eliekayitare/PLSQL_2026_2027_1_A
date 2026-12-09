-- ===========================================
-- package : registrar_pkg
-- purpose : enrollment, score recording and GPA management (rules r1–r9)
-- rules   : r1–r9
-- public  : enroll_student (overloaded by course_id / course_code),
--           record_score, recalculate_gpa, batch_recalculate_gpas,
--           print_session_summary, reset_session
-- author  : David Iyera
-- id      : 28055
-- ===========================================

-- Package specification
CREATE OR REPLACE PACKAGE registrar_pkg AS
    -- Enroll by course_id
    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    );

    -- Enroll by course_code (overload)
    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    );

    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    );

    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    PROCEDURE batch_recalculate_gpas(
        p_min_graded IN  NUMBER DEFAULT 1,
        p_changed    OUT NUMBER,
        p_unchanged  OUT NUMBER
    );

    PROCEDURE print_session_summary;
    PROCEDURE reset_session;
END registrar_pkg;
/

-- Package body
CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- Private session counters
    g_enrolled        NUMBER    := 0;
    g_rejected        NUMBER    := 0;
    g_scores_saved    NUMBER    := 0;
    g_scores_rejected NUMBER    := 0;
    g_gpa_updates     NUMBER    := 0;
    g_started         TIMESTAMP := SYSTIMESTAMP;

    -- Private logging helper
    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER  DEFAULT NULL,
        p_details    IN VARCHAR2 DEFAULT NULL
    ) IS
    BEGIN
        INSERT INTO registrar_log
            (log_id, action, student_id, course_id, details)
        VALUES
            (registrar_log_seq.nextval, p_action, p_student_id, p_course_id, p_details);
    END log_action;

    -- Enroll by course_id
    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    ) IS
        v_check       VARCHAR2(30);
        v_course_code courses.course_code%TYPE;
    BEGIN
        v_check := reg_util_pkg.can_enroll(p_student_id, p_course_id);

        IF v_check = 'ok' THEN
            INSERT INTO enrollments
                (enrollment_id, student_id, course_id, enrollment_date, status, score, grade)
            VALUES
                (enrollment_seq.nextval, p_student_id, p_course_id, SYSDATE,
                 reg_constants_pkg.c_enrollment_active, NULL, NULL);

            SELECT course_code INTO v_course_code
              FROM courses WHERE course_id = p_course_id;

            log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id,
                       'enrolled in ' || v_course_code);

            p_message  := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id) ||
                          ' in ' || v_course_code;
            g_enrolled := g_enrolled + 1;
        ELSE
            log_action(reg_constants_pkg.c_log_enroll_rejected,
                       p_student_id, p_course_id, v_check);
            p_message  := 'Rejected: ' || v_check;
            g_rejected := g_rejected + 1;
        END IF;
    END enroll_student;

    -- Enroll by course_code (overload — resolves to course_id then delegates)
    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id INTO v_course_id
              FROM courses WHERE course_code = p_course_code;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message  := 'Rejected: course not found';
                g_rejected := g_rejected + 1;
                RETURN;
        END;
        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    ) IS
        v_score      NUMBER := p_score;
        v_old_score  enrollments.score%TYPE;
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_grade      enrollments.grade%TYPE;
    BEGIN
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max
        THEN
            BEGIN
                SELECT student_id, course_id INTO v_student_id, v_course_id
                  FROM enrollments WHERE enrollment_id = p_enrollment_id;
            EXCEPTION WHEN NO_DATA_FOUND THEN NULL; END;

            log_action(reg_constants_pkg.c_log_score_rejected,
                       v_student_id, v_course_id,
                       'invalid score ' || NVL(TO_CHAR(p_score), 'null'));
            p_message         := 'Rejected: score must be 0–100';
            g_scores_rejected := g_scores_rejected + 1;
            RETURN;
        END IF;

        BEGIN
            SELECT student_id, course_id, score
              INTO v_student_id, v_course_id, v_old_score
              FROM enrollments WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_action(reg_constants_pkg.c_log_score_rejected, NULL, NULL,
                           'enrollment not found: ' || p_enrollment_id);
                p_message         := 'Rejected: enrollment not found';
                g_scores_rejected := g_scores_rejected + 1;
                RETURN;
        END;

        v_score := reg_util_pkg.round_score(v_score);
        v_grade := reg_util_pkg.letter_grade(v_score);

        UPDATE enrollments
           SET score = v_score, grade = v_grade
         WHERE enrollment_id = p_enrollment_id;

        log_action(reg_constants_pkg.c_log_score, v_student_id, v_course_id,
                   'enrollment ' || p_enrollment_id || ': ' ||
                   NVL(TO_CHAR(v_old_score), 'null') || ' -> ' || TO_CHAR(v_score));

        p_message      := 'Score saved: ' || TO_CHAR(v_score) || ' (' || v_grade || ')';
        g_scores_saved := g_scores_saved + 1;
    END record_score;

    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS
        v_avg NUMBER;
    BEGIN
        SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
        p_new_gpa := p_old_gpa;
        v_avg     := reg_util_pkg.student_average(p_student_id);

        IF v_avg IS NULL THEN RETURN; END IF;

        p_new_gpa := LEAST(reg_constants_pkg.c_gpa_max,
                           ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2));

        IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN
            UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
            log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, NULL,
                       NVL(TO_CHAR(p_old_gpa), 'null') || ' -> ' || TO_CHAR(p_new_gpa));
            g_gpa_updates := g_gpa_updates + 1;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN p_old_gpa := NULL; p_new_gpa := NULL;
    END recalculate_gpa;

    PROCEDURE batch_recalculate_gpas(
        p_min_graded IN  NUMBER DEFAULT 1,
        p_changed    OUT NUMBER,
        p_unchanged  OUT NUMBER
    ) IS
        CURSOR c_active IS SELECT student_id FROM students WHERE status = 'Active';
        v_graded NUMBER;
        v_old    NUMBER;
        v_new    NUMBER;
    BEGIN
        p_changed := 0; p_unchanged := 0;
        FOR r IN c_active LOOP
            SELECT COUNT(*) INTO v_graded FROM enrollments
             WHERE student_id = r.student_id AND score IS NOT NULL;
            IF v_graded >= NVL(p_min_graded, 1) THEN
                recalculate_gpa(r.student_id, v_old, v_new);
                IF NVL(v_old, -1) <> NVL(v_new, -1) THEN p_changed := p_changed + 1;
                ELSE p_unchanged := p_unchanged + 1; END IF;
            END IF;
        END LOOP;
    END batch_recalculate_gpas;

    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== Session Summary ===');
        DBMS_OUTPUT.PUT_LINE('Started  : ' || TO_CHAR(g_started, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Enrolled : ' || g_enrolled);
        DBMS_OUTPUT.PUT_LINE('Rejected (enroll)  : ' || g_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved       : ' || g_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected    : ' || g_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPA updates        : ' || g_gpa_updates);
    END print_session_summary;

    PROCEDURE reset_session IS
    BEGIN
        g_enrolled := 0; g_rejected := 0;
        g_scores_saved := 0; g_scores_rejected := 0;
        g_gpa_updates := 0;
        g_started := SYSTIMESTAMP;
    END reset_session;

END registrar_pkg;
/
