-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action, session counters,
--           g_session_start, g_semester
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- ===========================================
CREATE OR REPLACE PACKAGE registrar_pkg AS

    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_id   IN  NUMBER,
                             p_message     OUT VARCHAR2);

    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2);

    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2);

    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER);

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;

END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- =================================================================
    -- PRIVATE STATE (one copy per database session)
    -- =================================================================
    g_enrolled        PLS_INTEGER := 0;   -- successful enrollments
    g_rejected        PLS_INTEGER := 0;   -- rejected enrollments
    g_scores_saved    PLS_INTEGER := 0;   -- scores stored
    g_scores_rejected PLS_INTEGER := 0;   -- scores refused
    g_gpa_updates     PLS_INTEGER := 0;   -- GPAs recalculated and stored
    g_session_start   TIMESTAMP WITH TIME ZONE;   -- set by initialization
    g_semester        courses.semester%TYPE;      -- set by initialization

    -- =================================================================
    -- PRIVATE ROUTINES
    -- =================================================================

    -- -----------------------------------------------------------------
    -- log_action (private)
    -- Purpose : write one row to REGISTRAR_LOG
    -- Params  : p_action     - one of the c_act_* constants
    --           p_student_id - student concerned (may be NULL)
    --           p_course_id  - course concerned (may be NULL)
    --           p_details    - free text, cut to 400 characters
    -- Rules   : R8; R9 (no COMMIT - the caller decides)
    -- -----------------------------------------------------------------
    PROCEDURE log_action(p_action     IN VARCHAR2,
                         p_student_id IN NUMBER,
                         p_course_id  IN NUMBER,
                         p_details    IN VARCHAR2) IS
    BEGIN
        INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
                SUBSTR(p_details, 1, 400));
    END log_action;

    -- -----------------------------------------------------------------
    -- can_enroll (private)
    -- Purpose : check whether a student may enroll in a course
    -- Params  : p_student_id, p_course_id
    -- Returns : 'OK' or the FIRST failing rule, in this order:
    --           STUDENT NOT FOUND, STUDENT NOT ACTIVE (R1),
    --           COURSE NOT FOUND, ALREADY ENROLLED (R2),
    --           COURSE FULL (R3), GPA TOO LOW (R4)
    -- -----------------------------------------------------------------
    FUNCTION can_enroll(p_student_id IN NUMBER,
                        p_course_id  IN NUMBER) RETURN VARCHAR2 IS
        v_status students.status%TYPE;
        v_gpa    students.gpa%TYPE;
        v_code   courses.course_code%TYPE;
        v_count  PLS_INTEGER;
        v_level  NUMBER;
    BEGIN
        -- student exists?
        BEGIN
            SELECT status, gpa
            INTO   v_status, v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- R1: only Active students
        IF v_status IS NULL OR v_status <> reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- course exists?
        BEGIN
            SELECT course_code
            INTO   v_code
            FROM   courses
            WHERE  course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- R2: not twice in the same course
        SELECT COUNT(*)
        INTO   v_count
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    course_id  = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- R3: capacity (Active enrollments only, via reg_util_pkg)
        IF NVL(reg_util_pkg.seats_left(p_course_id), 0) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- R4: 500-level course needs GPA >= 3.0
        v_level := TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+'));
        IF v_level BETWEEN reg_constants_pkg.c_level_500_min
                       AND reg_constants_pkg.c_level_500_max
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500_level THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- =================================================================
    -- PUBLIC ROUTINES
    -- =================================================================

    -- -----------------------------------------------------------------
    -- enroll_student (by course ID) - the only place with enrollment logic
    -- Purpose : enroll a student if can_enroll says 'OK'
    -- Params  : p_student_id, p_course_id (IN); p_message (OUT)
    -- Rules   : R1-R4 via can_enroll, R8 logging, R9 no COMMIT
    -- Message : 'Enrolled: [name] in [code] ([semester])' or 'Rejected: [reason]'
    -- -----------------------------------------------------------------
    PROCEDURE enroll_student(p_student_id IN  NUMBER,
                             p_course_id  IN  NUMBER,
                             p_message    OUT VARCHAR2) IS
        v_check VARCHAR2(30);
        v_code  courses.course_code%TYPE;
    BEGIN
        v_check := can_enroll(p_student_id, p_course_id);

        IF v_check = 'OK' THEN
            INSERT INTO enrollments (enrollment_id, student_id, course_id,
                                     enrollment_date, status)
            VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
                    SYSDATE, reg_constants_pkg.c_enroll_active);

            SELECT course_code INTO v_code
            FROM   courses
            WHERE  course_id = p_course_id;

            p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                         || ' in ' || v_code || ' (' || g_semester || ')';

            log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id,
                       p_message);
            g_enrolled := g_enrolled + 1;
        ELSE
            p_message := 'Rejected: ' || v_check;
            log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id,
                       p_course_id, v_check);
            g_rejected := g_rejected + 1;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            p_message := 'Error: ' || SQLERRM;
    END enroll_student;

    -- -----------------------------------------------------------------
    -- enroll_student (by course code, e.g. 'CS202')
    -- Purpose : find the course_id, then call the ID version
    -- Params  : p_student_id, p_course_code (IN); p_message (OUT)
    -- Rules   : 'Rejected: COURSE NOT FOUND' when the code is unknown;
    --           everything else is done by the ID version (logic exists once)
    -- -----------------------------------------------------------------
    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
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
                p_message := 'Rejected: COURSE NOT FOUND';
                log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id,
                           NULL, 'COURSE NOT FOUND: ' || p_course_code);
                g_rejected := g_rejected + 1;
                RETURN;
        END;

        enroll_student(p_student_id => p_student_id,
                       p_course_id  => v_course_id,
                       p_message    => p_message);
    EXCEPTION
        WHEN OTHERS THEN
            p_message := 'Error: ' || SQLERRM;
    END enroll_student;

    -- -----------------------------------------------------------------
    -- record_score
    -- Purpose : validate, round and store a score and its letter grade
    -- Params  : p_enrollment_id, p_score (IN); p_message (OUT)
    -- Rules   : R5 (0-100, rounded to 0.5), R6 (grade), R8, R9
    -- Message : 'Score saved: 87.5 (B)' or 'Rejected: ...'
    -- -----------------------------------------------------------------
    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2) IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_old_score  enrollments.score%TYPE;
        v_new_score  NUMBER;
        v_grade      enrollments.grade%TYPE;
    BEGIN
        -- enrollment must exist
        BEGIN
            SELECT student_id, course_id, score
            INTO   v_student_id, v_course_id, v_old_score
            FROM   enrollments
            WHERE  enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: ENROLLMENT NOT FOUND';
                log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                           'Enrollment ' || NVL(TO_CHAR(p_enrollment_id), 'NULL')
                           || ' not found');
                g_scores_rejected := g_scores_rejected + 1;
                RETURN;
        END;

        -- R5: score must be within the allowed range
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            p_message := 'Rejected: score ' || NVL(TO_CHAR(p_score), 'NULL')
                         || ' is outside ' || reg_constants_pkg.c_score_min
                         || '-' || reg_constants_pkg.c_score_max
                         || ', score unchanged';
            log_action(reg_constants_pkg.c_act_score_rejected, v_student_id,
                       v_course_id, 'Enrollment ' || p_enrollment_id
                       || ': invalid score ' || NVL(TO_CHAR(p_score), 'NULL'));
            g_scores_rejected := g_scores_rejected + 1;
            RETURN;
        END IF;

        -- R5 rounding, R6 grade
        v_new_score := reg_util_pkg.round_score(p_score);
        v_grade     := reg_util_pkg.letter_grade(v_new_score);

        UPDATE enrollments
        SET    score = v_new_score,
               grade = v_grade
        WHERE  enrollment_id = p_enrollment_id;

        p_message := 'Score saved: ' || TO_CHAR(v_new_score, 'FM990.0')
                     || ' (' || v_grade || ')';

        log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
                   'Enrollment ' || p_enrollment_id || ': score '
                   || NVL(TO_CHAR(v_old_score), 'NULL') || ' -> ' || v_new_score
                   || ' (' || v_grade || ')');
        g_scores_saved := g_scores_saved + 1;
    EXCEPTION
        WHEN OTHERS THEN
            p_message := 'Error: ' || SQLERRM;
    END record_score;

    -- -----------------------------------------------------------------
    -- recalculate_gpa
    -- Purpose : recompute and store a student's GPA
    -- Params  : p_student_id (IN); p_old_gpa, p_new_gpa (OUT)
    -- Rules   : R7 - AVG(graded scores) / 25, 2 decimals, max 4.00,
    --           only when at least one course is graded (otherwise the
    --           GPA is left as it is and new = old); R8; R9
    --           Unknown student -> both OUT values NULL
    -- -----------------------------------------------------------------
    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER) IS
        v_graded PLS_INTEGER;
        v_avg    NUMBER;
    BEGIN
        BEGIN
            SELECT gpa INTO p_old_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_old_gpa := NULL;
                p_new_gpa := NULL;
                RETURN;
        END;

        SELECT COUNT(score), AVG(score)
        INTO   v_graded, v_avg
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    score IS NOT NULL;

        IF v_graded = 0 THEN
            p_new_gpa := p_old_gpa;      -- R7: nothing graded, no change
            RETURN;
        END IF;

        p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor,
                                 reg_constants_pkg.c_gpa_decimals),
                           reg_constants_pkg.c_gpa_max);

        UPDATE students
        SET    gpa = p_new_gpa
        WHERE  student_id = p_student_id;

        log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                   'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL')
                   || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00')
                   || ' (' || v_graded || ' graded courses)');
        g_gpa_updates := g_gpa_updates + 1;
    END recalculate_gpa;

    -- -----------------------------------------------------------------
    -- print_session_summary
    -- Purpose : print this session's counters and its start time
    -- Rules   : reads package state only, writes nothing to the database
    -- -----------------------------------------------------------------
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('----- Registrar session summary -----');
        DBMS_OUTPUT.PUT_LINE('Session started : '
            || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Semester        : ' || g_semester);
        DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled);
        DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_updates);
        DBMS_OUTPUT.PUT_LINE('-------------------------------------');
    END print_session_summary;

    -- -----------------------------------------------------------------
    -- reset_session
    -- Purpose : set every session counter back to zero
    --           (the start time is kept: it marks when the package loaded)
    -- -----------------------------------------------------------------
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled        := 0;
        g_rejected        := 0;
        g_scores_saved    := 0;
        g_scores_rejected := 0;
        g_gpa_updates     := 0;
    END reset_session;

-- =====================================================================
-- INITIALIZATION SECTION: runs once per session, the first time any
-- element of registrar_pkg is referenced.
-- =====================================================================
BEGIN
    g_session_start := SYSTIMESTAMP;

    BEGIN
        SELECT MAX(semester) INTO g_semester FROM courses;
    EXCEPTION
        WHEN OTHERS THEN
            g_semester := NULL;
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for '
                         || NVL(g_semester, 'unknown semester'));
END registrar_pkg;
/

SHOW ERRORS PACKAGE BODY registrar_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;
