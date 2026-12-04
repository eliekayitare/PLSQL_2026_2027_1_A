SET SERVEROUTPUT ON;

-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9) with a per-session summary
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action, the five session counters, g_started, g_semester
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The specification lists exactly the routines other programs may call. Spec and body
-- headings must match character for character (names, modes, types).
CREATE OR REPLACE PACKAGE registrar_pkg IS
    PROCEDURE enroll_student (p_student_id IN NUMBER,
                              p_course_id  IN NUMBER,
                              p_message    OUT VARCHAR2);

    PROCEDURE enroll_student (p_student_id  IN NUMBER,
                              p_course_code IN VARCHAR2,
                              p_message     OUT VARCHAR2);

    PROCEDURE record_score (p_enrollment_id IN NUMBER,
                            p_score         IN NUMBER,
                            p_message       OUT VARCHAR2);

    PROCEDURE recalculate_gpa (p_student_id IN NUMBER,
                               p_old_gpa    OUT NUMBER,
                               p_new_gpa    OUT NUMBER);

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;
END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

    -- ---- private session state: it lives as long as the session, not the transaction ----
    g_semester         courses.semester%TYPE;
    g_started          TIMESTAMP;
    g_enrolled         NUMBER := 0;
    g_rejected         NUMBER := 0;
    g_scores_saved     NUMBER := 0;
    g_scores_rejected  NUMBER := 0;
    g_gpa_updates      NUMBER := 0;

    -- -------------------------------------------
    -- log_action (PRIVATE)
    -- Purpose : writes one row to REGISTRAR_LOG with the user and the time
    -- Params  : p_action, p_student_id IN; p_course_id, p_details IN (default NULL)
    -- Rules   : R8, R9 (no COMMIT or ROLLBACK)
    -- -------------------------------------------
    PROCEDURE log_action (
        p_action     IN registrar_log.action%TYPE,
        p_student_id IN registrar_log.student_id%TYPE,
        p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
        p_details    IN registrar_log.details%TYPE   DEFAULT NULL
    ) IS
    BEGIN
        INSERT INTO registrar_log (log_id, action, student_id, course_id, details, logged_by, logged_at)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
                SUBSTR(p_details, 1, 400), USER, SYSDATE);
    END log_action;

    -- -------------------------------------------
    -- can_enroll (PRIVATE)
    -- Purpose : returns 'OK' or the first enrollment rule that fails
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
    -- Returns : 'OK', 'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
    --           'ALREADY ENROLLED', 'COURSE FULL' or 'GPA TOO LOW'
    -- Rules   : R1, R2, R3, R4
    -- -------------------------------------------
    FUNCTION can_enroll (p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2 IS
        v_status  students.status%TYPE;
        v_gpa     students.gpa%TYPE;
        v_code    courses.course_code%TYPE;
        v_already NUMBER;
    BEGIN
        -- the student must exist
        BEGIN
            SELECT status, gpa
            INTO   v_status, v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- R1: the student must be Active
        IF NVL(v_status, 'none') <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- the course must exist (a NULL ID matches no course)
        BEGIN
            SELECT course_code
            INTO   v_code
            FROM   courses
            WHERE  course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- R2: no double enrollment
        SELECT COUNT(*)
        INTO   v_already
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    course_id  = p_course_id;

        IF v_already > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- R3: seats must be left
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- R4: 500-level courses need the minimum GPA
        IF SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1) = reg_constants_pkg.c_advanced_level
           AND v_gpa < reg_constants_pkg.c_min_gpa_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- -------------------------------------------
    -- enroll_student (version 1, by course ID)
    -- Purpose : enrolls a student when every rule passes and logs the outcome
    -- Params  : p_student_id IN, p_course_id IN, p_message OUT
    -- Returns : 'Enrolled: [name] in [code] ([semester])' or 'Rejected: [reason]'
    -- Rules   : R1-R4 (through can_enroll), R8, R9
    -- -------------------------------------------
    -- All the enrollment logic lives here, once. The counters are updated on every path.
    PROCEDURE enroll_student (p_student_id IN NUMBER,
                              p_course_id  IN NUMBER,
                              p_message    OUT VARCHAR2) IS
        v_result VARCHAR2(30);
        v_code   courses.course_code%TYPE;
    BEGIN
        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result = 'OK' THEN
            INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, grade, score, status)
            VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE), NULL, NULL,
                    reg_constants_pkg.c_enrollment_active);

            SELECT course_code
            INTO   v_code
            FROM   courses
            WHERE  course_id = p_course_id;

            log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id, 'Enrolled in ' || v_code);
            g_enrolled := g_enrolled + 1;
            p_message  := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                          || ' in ' || v_code || ' (' || g_semester || ')';
        ELSE
            log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id, v_result);
            g_rejected := g_rejected + 1;
            p_message  := 'Rejected: ' || v_result;
        END IF;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id, 'ALREADY ENROLLED');
            g_rejected := g_rejected + 1;
            p_message  := 'Rejected: ALREADY ENROLLED';
        WHEN OTHERS THEN
            p_message := 'Error: ' || SQLERRM;
    END enroll_student;

    -- -------------------------------------------
    -- enroll_student (version 2, by course code)
    -- Purpose : finds the course ID from the code, then calls version 1
    -- Params  : p_student_id IN, p_course_code IN, p_message OUT
    -- Returns : the same messages as version 1
    -- Rules   : R1-R4, R8, R9 (through version 1)
    -- -------------------------------------------
    -- An unknown code gives a NULL ID. A NULL ID matches no course, so version 1 answers
    -- 'COURSE NOT FOUND' itself (after checking the student), logs it and counts it.
    PROCEDURE enroll_student (p_student_id  IN NUMBER,
                              p_course_code IN VARCHAR2,
                              p_message     OUT VARCHAR2) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id
            INTO   v_course_id
            FROM   courses
            WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_course_id := NULL;
        END;

        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

    -- -------------------------------------------
    -- record_score
    -- Purpose : validates, rounds and stores a score and its letter grade
    -- Params  : p_enrollment_id IN, p_score IN, p_message OUT
    -- Returns : 'Score saved: 87.5 (B)' or a rejection text
    -- Rules   : R5, R6, R8, R9
    -- -------------------------------------------
    -- A first lookup collects the student, course and old score for the log (it may find
    -- nothing). SQL%ROWCOUNT is read right after the UPDATE to detect an unknown enrollment.
    PROCEDURE record_score (p_enrollment_id IN NUMBER,
                            p_score         IN NUMBER,
                            p_message       OUT VARCHAR2) IS
        v_score   enrollments.score%TYPE;
        v_student enrollments.student_id%TYPE;
        v_course  enrollments.course_id%TYPE;
        v_old     enrollments.score%TYPE;
        v_grade   enrollments.grade%TYPE;
    BEGIN
        BEGIN
            SELECT student_id, course_id, score
            INTO   v_student, v_course, v_old
            FROM   enrollments
            WHERE  enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score THEN
            log_action(reg_constants_pkg.c_act_score_rejected, v_student, v_course,
                       'Enrollment ' || p_enrollment_id || ': score ' || NVL(TO_CHAR(p_score), 'NULL')
                       || ' is outside ' || reg_constants_pkg.c_min_score || '-' || reg_constants_pkg.c_max_score);
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: score must be between ' || reg_constants_pkg.c_min_score
                         || ' and ' || reg_constants_pkg.c_max_score || ' (score unchanged)';
        ELSE
            v_score := reg_util_pkg.round_score(p_score);
            v_grade := reg_util_pkg.letter_grade(v_score);

            UPDATE enrollments
            SET    score = v_score,
                   grade = v_grade
            WHERE  enrollment_id = p_enrollment_id;

            IF SQL%ROWCOUNT = 0 THEN
                log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                           'Enrollment ' || p_enrollment_id || ' not found');
                g_scores_rejected := g_scores_rejected + 1;
                p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
            ELSE
                log_action(reg_constants_pkg.c_act_score, v_student, v_course,
                           'Enrollment ' || p_enrollment_id || ': ' || NVL(TO_CHAR(v_old), 'none')
                           || ' -> ' || v_score);
                g_scores_saved := g_scores_saved + 1;
                p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
            END IF;
        END IF;
    END record_score;

    -- -------------------------------------------
    -- recalculate_gpa
    -- Purpose : recalculates one student's GPA from the graded scores
    -- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
    -- Returns : nothing; the OUT parameters carry the GPA before and after
    -- Rules   : R7, R8, R9
    -- -------------------------------------------
    -- With nothing graded the average is NULL, so nothing changes and both OUT parameters
    -- return the current GPA. The update, the log row and the counter only happen on a change.
    PROCEDURE recalculate_gpa (p_student_id IN NUMBER,
                               p_old_gpa    OUT NUMBER,
                               p_new_gpa    OUT NUMBER) IS
        v_old students.gpa%TYPE;
        v_new students.gpa%TYPE;
        v_avg NUMBER;
    BEGIN
        SELECT gpa
        INTO   v_old
        FROM   students
        WHERE  student_id = p_student_id;

        v_new := v_old;

        SELECT AVG(score)
        INTO   v_avg
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    score IS NOT NULL;

        IF v_avg IS NOT NULL THEN
            v_new := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, reg_constants_pkg.c_gpa_decimals),
                           reg_constants_pkg.c_gpa_max);

            IF v_old IS NULL OR v_new <> v_old THEN
                UPDATE students
                SET    gpa = v_new
                WHERE  student_id = p_student_id;

                log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                           'GPA ' || TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
                g_gpa_updates := g_gpa_updates + 1;
            END IF;
        END IF;

        p_old_gpa := v_old;
        p_new_gpa := v_new;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

    -- -------------------------------------------
    -- print_session_summary
    -- Purpose : prints the session counters and the time the session started
    -- Params  : none
    -- Rules   : none (writes nothing to the database)
    -- -------------------------------------------
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== REGISTRAR SESSION SUMMARY =====');
        DBMS_OUTPUT.PUT_LINE('Session started  : ' || TO_CHAR(g_started, 'DD-MON-YYYY HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Students enrolled: ' || g_enrolled);
        DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || g_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved     : ' || g_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected  : ' || g_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPA updates      : ' || g_gpa_updates);
        DBMS_OUTPUT.PUT_LINE('=====================================');
    END print_session_summary;

    -- -------------------------------------------
    -- reset_session
    -- Purpose : sets the five counters back to zero (the start time is kept)
    -- Params  : none
    -- Rules   : none
    -- -------------------------------------------
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled        := 0;
        g_rejected        := 0;
        g_scores_saved    := 0;
        g_scores_rejected := 0;
        g_gpa_updates     := 0;
    END reset_session;

-- ---- initialization section: runs once, the first time the package is used in a session ----
BEGIN
    g_started := SYSTIMESTAMP;

    BEGIN
        SELECT MAX(semester)
        INTO   g_semester
        FROM   courses;
    EXCEPTION
        WHEN OTHERS THEN
            g_semester := NULL;
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/
