--------------------------------------------------------------------------------
-- PACKAGE: registrar_pkg
-- Purpose: Enrollment, score recording, GPA recalculation, session state,and initialization (R1-R10)
-- Public   : enroll_student (2 versions), record_score, recalculate_gpa,print_session_summary, reset_session
-- Author   : Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

CREATE OR REPLACE PACKAGE registrar_pkg AS
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    );

    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    );

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    );

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    PROCEDURE print_session_summary;
    PROCEDURE reset_session;
END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS
    -- Private session state variables (Phase 3.4)
    g_session_start    TIMESTAMP;
    g_current_semester VARCHAR2(50);
    g_enrolled_cnt     NUMBER := 0;
    g_rejected_cnt     NUMBER := 0;
    g_scores_saved_cnt NUMBER := 0;
    g_scores_rej_cnt   NUMBER := 0;
    g_gpa_updated_cnt  NUMBER := 0;

    -- Private helper: writes one audit row to REGISTRAR_LOG (R8, R9)
    -- Params: p_action IN, p_student_id IN, p_course_id IN DEFAULT NULL, p_details IN DEFAULT NULL
    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER DEFAULT NULL,
        p_details    IN VARCHAR2 DEFAULT NULL
    ) IS
    BEGIN
        INSERT INTO registrar_log (
            log_id, action, student_id, course_id, details
        ) VALUES (
            registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details
        );
    END log_action;

    -- Private helper: checks enrollment rules in strict order (R1-R4)
    -- Params: p_student_id IN, p_course_id IN | Returns: VARCHAR2
    FUNCTION can_enroll(
        p_student_id IN students.student_id%TYPE,
        p_course_id  IN courses.course_id%TYPE
    ) RETURN VARCHAR2 IS
        v_status      students.status%TYPE;
        v_gpa         students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_seats       NUMBER;
        v_enrolled    NUMBER;
        v_course_num  VARCHAR2(20);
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

        IF v_status <> reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        SELECT COUNT(*)
        INTO v_enrolled
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_enrolled > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        v_seats := reg_util_pkg.seats_left(p_course_id);
        IF v_seats IS NULL OR v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        v_course_num := REGEXP_SUBSTR(v_course_code, '[0-9]+');
        IF v_course_num IS NOT NULL AND SUBSTR(v_course_num, 1, 1) = '5' THEN
            IF NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
                RETURN 'GPA TOO LOW';
            END IF;
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- Public procedure: enroll student by course_id (R1-R4, R8, R9)
    -- Params: p_student_id IN, p_course_id IN, p_message OUT
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    ) IS
        v_check       VARCHAR2(100);
        v_course_code courses.course_code%TYPE;
        v_next_id     NUMBER;
    BEGIN
        v_check := can_enroll(p_student_id, p_course_id);

        IF v_check = 'OK' THEN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

            SELECT NVL(MAX(enrollment_id), 0) + 1
            INTO v_next_id
            FROM enrollments;

            INSERT INTO enrollments (
                enrollment_id, student_id, course_id, enrollment_date, status, score, grade
            ) VALUES (
                v_next_id, p_student_id, p_course_id, SYSDATE,
                reg_constants_pkg.c_status_active, NULL, NULL
            );

            log_action(
                reg_constants_pkg.c_act_enroll,
                p_student_id,
                p_course_id,
                'Enrolled in ' || v_course_code || ' (' || g_current_semester || ')'
            );
            g_enrolled_cnt := g_enrolled_cnt + 1;
            p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                         || ' in ' || v_course_code || ' (' || g_current_semester || ')';
        ELSE
            log_action(
                reg_constants_pkg.c_act_enroll_rejected,
                p_student_id,
                p_course_id,
                v_check
            );
            g_rejected_cnt := g_rejected_cnt + 1;
            p_message := 'Rejected: ' || v_check;
        END IF;
    END enroll_student;

    -- Public overload: enroll student by course_code, delegating to ID version (R1-R4, R8, R9)
    -- Params: p_student_id IN, p_course_code IN, p_message OUT
    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_action(
                    reg_constants_pkg.c_act_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND (' || p_course_code || ')'
                );
                g_rejected_cnt := g_rejected_cnt + 1;
                p_message := 'Rejected: COURSE NOT FOUND';
                RETURN;
        END;

        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

    -- Public procedure: validate, round, and save score + letter grade (R5, R6, R8, R9)
    -- Params: p_enrollment_id IN, p_score IN, p_message OUT
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    ) IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_old_score  enrollments.score%TYPE;
        v_rounded    NUMBER;
        v_grade      enrollments.grade%TYPE;
    BEGIN
        BEGIN
            SELECT student_id, course_id, score
            INTO v_student_id, v_course_id, v_old_score
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_action(
                    reg_constants_pkg.c_act_score_rejected,
                    NULL,
                    NULL,
                    'Enrollment ' || p_enrollment_id || ' not found'
                );
                g_scores_rej_cnt := g_scores_rej_cnt + 1;
                p_message := 'Rejected, enrollment not found';
                RETURN;
        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score THEN
            log_action(
                reg_constants_pkg.c_act_score_rejected,
                v_student_id,
                v_course_id,
                'Score ' || NVL(TO_CHAR(p_score), 'NULL') || ' out of range'
            );
            g_scores_rej_cnt := g_scores_rej_cnt + 1;
            p_message := 'Rejected, score unchanged';
            RETURN;
        END IF;

        v_rounded := reg_util_pkg.round_score(p_score);
        v_grade   := reg_util_pkg.letter_grade(v_rounded);

        UPDATE enrollments
        SET score = v_rounded,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        IF SQL%ROWCOUNT = 0 THEN
            g_scores_rej_cnt := g_scores_rej_cnt + 1;
            p_message := 'Rejected, enrollment not found';
            RETURN;
        END IF;

        log_action(
            reg_constants_pkg.c_act_score,
            v_student_id,
            v_course_id,
            'Enrollment ' || p_enrollment_id || ': '
            || NVL(TO_CHAR(v_old_score), 'NULL') || ' -> ' || TO_CHAR(v_rounded)
            || ' (' || v_grade || ')'
        );
        g_scores_saved_cnt := g_scores_saved_cnt + 1;
        p_message := 'Score saved: ' || TO_CHAR(v_rounded) || ' (' || v_grade || ')';
    END record_score;

    -- Public procedure: recalculate GPA from graded scores when >= 1 exists (R7, R8, R9)
    -- Params: p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS
        v_avg      NUMBER;
        v_calc_gpa NUMBER;
    BEGIN
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT AVG(score)
        INTO v_avg
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        IF v_avg IS NULL THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        v_calc_gpa := ROUND(
            LEAST(v_avg / reg_constants_pkg.c_gpa_divisor, reg_constants_pkg.c_max_gpa),
            2
        );
        p_new_gpa := v_calc_gpa;

        IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN
            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            log_action(
                reg_constants_pkg.c_act_gpa_update,
                p_student_id,
                NULL,
                'GPA ' || NVL(TO_CHAR(p_old_gpa, '0.00'), 'NULL')
                || ' -> ' || TO_CHAR(p_new_gpa, '0.00')
            );
            g_gpa_updated_cnt := g_gpa_updated_cnt + 1;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

    -- Public procedure: print session counters and start timestamp
    -- Params: None | Rules: None
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== REGISTRAR SESSION SUMMARY ===');
        DBMS_OUTPUT.PUT_LINE('Session Started : ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS.FF2'));
        DBMS_OUTPUT.PUT_LINE('Semester        : ' || g_current_semester);
        DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled_cnt);
        DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_rejected_cnt);
        DBMS_OUTPUT.PUT_LINE('Scores Saved    : ' || g_scores_saved_cnt);
        DBMS_OUTPUT.PUT_LINE('Scores Rejected : ' || g_scores_rej_cnt);
        DBMS_OUTPUT.PUT_LINE('GPA Updates     : ' || g_gpa_updated_cnt);
    END print_session_summary;

    -- Public procedure: reset session counters to zero
    -- Params: None | Rules: None
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled_cnt     := 0;
        g_rejected_cnt     := 0;
        g_scores_saved_cnt := 0;
        g_scores_rej_cnt   := 0;
        g_gpa_updated_cnt  := 0;
    END reset_session;

BEGIN
    g_session_start := SYSTIMESTAMP;

    BEGIN
        SELECT semester
        INTO g_current_semester
        FROM courses
        WHERE semester IS NOT NULL
          AND ROWNUM = 1;
    EXCEPTION
        WHEN OTHERS THEN
            g_current_semester := 'Current Term';
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/
