 File: 04_registrar_pkg.sql
-- PACKAGE: registrar_pkg
-- Purpose: Enrollment, scores, GPA, and session tracking (R1-R9)
-- Public : enroll_student (2 versions), record_score, recalculate_gpa,
--          print_session_summary, reset_session
-- Author : MURISA FRANCINE
ID:20252SEN235
-- ============================================================================

CREATE OR REPLACE PACKAGE registrar_pkg AS
    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    );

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

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;
END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- Private session state
    g_session_start     TIMESTAMP;
    g_current_semester  VARCHAR2(50);
    g_enrolled_cnt      PLS_INTEGER := 0;
    g_rejected_cnt      PLS_INTEGER := 0;
    g_scores_saved_cnt  PLS_INTEGER := 0;
    g_scores_rej_cnt    PLS_INTEGER := 0;
    g_gpa_updated_cnt   PLS_INTEGER := 0;

    -- Purpose: Write an audit entry to REGISTRAR_LOG without committing
    -- Params : p_action, p_student_id, p_course_id, p_details
    -- Rules  : R8, R9
    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO registrar_log (
            log_id, action, student_id, course_id, details, logged_by, logged_at
        ) VALUES (
            registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400), USER, SYSDATE
        );
    END log_action;


    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS
        v_stu_status  students.status%TYPE;
        v_stu_gpa     students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_course_lvl  NUMBER;
        v_seats       NUMBER;
        v_exists_cnt  NUMBER;
        v_num_part    VARCHAR2(20);
    BEGIN
        
        BEGIN
            SELECT status, gpa
            INTO v_stu_status, v_stu_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- 2. Student active (R1)
        IF v_stu_status IS NULL OR UPPER(v_stu_status) <> UPPER(reg_constants_pkg.c_status_active) THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- 3. Course exists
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
        INTO v_exists_cnt
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_exists_cnt > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;
        v_seats := reg_util_pkg.seats_left(p_course_id);
        IF v_seats IS NULL OR v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        v_num_part := REGEXP_SUBSTR(v_course_code, '[0-9]+');
        IF v_num_part IS NOT NULL THEN
            v_course_lvl := TO_NUMBER(v_num_part);
            IF v_course_lvl >= reg_constants_pkg.c_course_500_min
               AND NVL(v_stu_gpa, 0) < reg_constants_pkg.c_min_gpa_500_lvl THEN
                RETURN 'GPA TOO LOW';
            END IF;
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- Purpose: Enroll a student by numeric course ID
    -- Params : p_student_id (IN), p_course_id (IN), p_message (OUT)
    -- Rules  : R1, R2, R3, R4, R8, R9
    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    ) IS
        v_reason      VARCHAR2(50);
        v_course_code courses.course_code%TYPE;
        v_stu_name    VARCHAR2(200);
    BEGIN
        v_reason := can_enroll(p_student_id, p_course_id);

        IF v_reason <> 'OK' THEN
            g_rejected_cnt := g_rejected_cnt + 1;
            p_message := 'Rejected: ' || v_reason;
            log_action(
                reg_constants_pkg.c_act_enroll_rej,
                p_student_id,
                p_course_id,
                p_message
            );
            RETURN;
        END IF;

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        INSERT INTO enrollments (
            student_id, course_id, status
        ) VALUES (
            p_student_id, p_course_id, reg_constants_pkg.c_status_active
        );

        v_stu_name := reg_util_pkg.student_name(p_student_id);
        g_enrolled_cnt := g_enrolled_cnt + 1;
        p_message := 'Enrolled: ' || v_stu_name || ' in ' || v_course_code || ' (' || g_current_semester || ')';

        log_action(
            reg_constants_pkg.c_act_enroll,
            p_student_id,
            p_course_id,
            p_message
        );
    END enroll_student;

    -- Purpose: Enroll a student by course code via ID overload
    -- Params : p_student_id (IN), p_course_code (IN), p_message (OUT)
    -- Rules  : R1, R2, R3, R4, R8, R9
    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

        enroll_student(p_student_id, v_course_id, p_message);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_rejected_cnt := g_rejected_cnt + 1;
            p_message := 'Rejected: COURSE NOT FOUND';
            log_action(
                reg_constants_pkg.c_act_enroll_rej,
                p_student_id,
                NULL,
                p_message || ' (' || p_course_code || ')'
            );
    END enroll_student;

    -- Purpose: Validate, round, and store a score for an enrollment
    -- Params : p_enrollment_id (IN), p_score (IN), p_message (OUT)
    -- Rules  : R5, R6, R8, R9
    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    ) IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_old_score  enrollments.score%TYPE;
        v_rounded    NUMBER;
        v_grade      VARCHAR2(5);
    BEGIN
        BEGIN
            SELECT student_id, course_id, score
            INTO v_student_id, v_course_id, v_old_score
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                g_scores_rej_cnt := g_scores_rej_cnt + 1;
                p_message := 'Rejected: ENROLLMENT NOT FOUND';
                log_action(
                    reg_constants_pkg.c_act_score_rej,
                    NULL,
                    NULL,
                    p_message || ' (ID ' || p_enrollment_id || ')'
                );
                RETURN;
        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            g_scores_rej_cnt := g_scores_rej_cnt + 1;
            p_message := 'Rejected: INVALID SCORE';
            log_action(
                reg_constants_pkg.c_act_score_rej,
                v_student_id,
                v_course_id,
                p_message || ' (' || NVL(TO_CHAR(p_score), 'NULL') || ')'
            );
            RETURN;
        END IF;

        v_rounded := reg_util_pkg.round_score(p_score);
        v_grade   := reg_util_pkg.letter_grade(v_rounded);

        UPDATE enrollments
        SET score = v_rounded,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        g_scores_saved_cnt := g_scores_saved_cnt + 1;
        p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')';

        log_action(
            reg_constants_pkg.c_act_score,
            v_student_id,
            v_course_id,
            'Enrollment ' || p_enrollment_id || ': ' || NVL(TO_CHAR(v_old_score), 'NULL') || ' -> ' || p_message
        );
    END record_score;
    
    
    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS
        v_avg_score NUMBER;
        v_cnt_graded NUMBER;
        v_raw_gpa   NUMBER;
    BEGIN
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT COUNT(*), AVG(score)
        INTO v_cnt_graded, v_avg_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        IF v_cnt_graded = 0 OR v_avg_score IS NULL THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        v_raw_gpa := ROUND(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2);
        p_new_gpa := LEAST(v_raw_gpa, reg_constants_pkg.c_gpa_max);

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        g_gpa_updated_cnt := g_gpa_updated_cnt + 1;

        log_action(
            reg_constants_pkg.c_act_gpa_update,
            p_student_id,
            NULL,
            'GPA updated: ' || TO_CHAR(NVL(p_old_gpa, 0), 'FM9.00') || ' -> ' || TO_CHAR(p_new_gpa, 'FM9.00')
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

    -- Purpose: Display session start time and activity counters
    -- Params : None
    -- Rules  : R9
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== Registrar Session Summary ===');
        DBMS_OUTPUT.PUT_LINE('Session started : ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS.FF2'));
        DBMS_OUTPUT.PUT_LINE('Semester        : ' || g_current_semester);
        DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled_cnt);
        DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_rejected_cnt);
        DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved_cnt);
        DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rej_cnt);
        DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_updated_cnt);
    END print_session_summary;

    -- Purpose: Reset session counters to zero
    -- Params : None
    -- Rules  : R9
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
        FROM (
            SELECT semester
            FROM courses
            WHERE semester IS NOT NULL
            ORDER BY course_id DESC
        )
        WHERE ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_current_semester := 'Current Semester';
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/
