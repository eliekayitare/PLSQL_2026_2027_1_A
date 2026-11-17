-- =====================================================================
-- Assignment 5 - Script 04 : registrar_pkg (Phase 3)
-- Author : Semigabo Irakoze Klevis | ID: 27974
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9), with per-session
--           counters and an initialization section
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : Semigabo Irakoze Klevis | ID: 27974
-- ===========================================
CREATE OR REPLACE PACKAGE registrar_pkg IS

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

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

    -- -----------------------------------------------------------------
    -- Private package variables (session state).
    -- They live as long as the database session, and each session has
    -- its own copy. Nobody outside the body can read or change them.
    -- -----------------------------------------------------------------
    g_enrolled         PLS_INTEGER := 0;
    g_rejected         PLS_INTEGER := 0;
    g_scores_saved     PLS_INTEGER := 0;
    g_scores_rejected  PLS_INTEGER := 0;
    g_gpa_updates      PLS_INTEGER := 0;
    g_session_start    TIMESTAMP;
    g_semester         VARCHAR2(50);

    -- ===========================================
    -- PROCEDURE: log_action (PRIVATE)
    -- Purpose : writes one row to REGISTRAR_LOG; the only place in the
    --           module that inserts into the log
    -- Params  : p_action, p_student_id, p_course_id (default NULL),
    --           p_details (default NULL), all IN
    -- Rules   : R8, R9 (no COMMIT)
    -- ===========================================
    PROCEDURE log_action (p_action     IN registrar_log.action%TYPE,
                          p_student_id IN registrar_log.student_id%TYPE,
                          p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
                          p_details    IN VARCHAR2                     DEFAULT NULL) IS
    BEGIN
        -- logged_by and logged_at fill themselves from their DEFAULTs
        INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
                SUBSTR(p_details, 1, 400));
    END log_action;

    -- ===========================================
    -- FUNCTION: can_enroll (PRIVATE)
    -- Purpose : decides whether a student may enroll in a course
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
    -- Returns : 'OK' or the first failing rule, in this order:
    --           STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND,
    --           ALREADY ENROLLED, COURSE FULL, GPA TOO LOW
    -- Rules   : R1, R2, R3 (reg_util_pkg.seats_left), R4
    -- ===========================================
    FUNCTION can_enroll (p_student_id IN NUMBER,
                         p_course_id  IN NUMBER) RETURN VARCHAR2 IS
        v_status  students.status%TYPE;
        v_gpa     students.gpa%TYPE;
        v_code    courses.course_code%TYPE;
        v_count   NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa INTO v_status, v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
        END;

        -- R1
        IF NVL(v_status, '-') <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        BEGIN
            SELECT course_code INTO v_code
            FROM   courses
            WHERE  course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
        END;

        -- R2: any existing row blocks it (UNIQUE(student_id, course_id))
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    course_id  = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- R3
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- R4: level = first digit of the course code
        IF REGEXP_SUBSTR(v_code, '[0-9]') = reg_constants_pkg.c_level_500_digit
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_gpa_min_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- ===========================================
    -- PROCEDURE: enroll_student (version 1: by course ID)
    -- Purpose : enrolls the student if can_enroll allows it, otherwise
    --           records the rejection; updates the session counters
    -- Params  : p_student_id IN, p_course_id IN, p_message OUT
    -- Rules   : R1-R4 (can_enroll), R8 (log_action), R9
    -- ===========================================
    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_id   IN  NUMBER,
                             p_message     OUT VARCHAR2) IS
        v_check   VARCHAR2(30);
        v_code    courses.course_code%TYPE;
        v_new_id  enrollments.enrollment_id%TYPE;
    BEGIN
        v_check := can_enroll(p_student_id, p_course_id);

        IF v_check = 'OK' THEN
            SELECT course_code INTO v_code
            FROM   courses
            WHERE  course_id = p_course_id;

            INSERT INTO enrollments
                (enrollment_id, student_id, course_id, enrollment_date,
                 grade, score, status)
            VALUES
                (enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE),
                 NULL, NULL, reg_constants_pkg.c_enrollment_active)
            RETURNING enrollment_id INTO v_new_id;

            log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id,
                       'Enrollment ' || v_new_id || ' created in ' || v_code);
            g_enrolled := g_enrolled + 1;

            p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                         || ' in ' || v_code || ' (' || g_semester || ')';
        ELSE
            log_action(reg_constants_pkg.c_log_enroll_rejected,
                       p_student_id, p_course_id, v_check);
            g_rejected := g_rejected + 1;

            p_message := 'Rejected: ' || v_check;
        END IF;

    EXCEPTION
        -- safety net if another session inserted the same pair
        -- between the check and the insert
        WHEN DUP_VAL_ON_INDEX THEN
            log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, p_course_id,
                       'ALREADY ENROLLED (caught by unique constraint)');
            g_rejected := g_rejected + 1;
            p_message  := 'Rejected: ALREADY ENROLLED';
    END enroll_student;

    -- ===========================================
    -- PROCEDURE: enroll_student (version 2: by course code)
    -- Purpose : finds the course_id for a code such as 'CS202', then
    --           calls version 1 so the enrollment logic exists once
    -- Params  : p_student_id IN, p_course_code IN, p_message OUT
    -- Rules   : R1-R4 and R8 through version 1; R8 for an unknown code
    -- ===========================================
    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        -- inner block: only the lookup's NO_DATA_FOUND is handled here
        BEGIN
            SELECT course_id INTO v_course_id
            FROM   courses
            WHERE  course_code = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, NULL,
                           'COURSE NOT FOUND: ' || p_course_code);
                g_rejected := g_rejected + 1;
                p_message  := 'Rejected: COURSE NOT FOUND';
                RETURN;
        END;

        -- a NUMBER second argument -> Oracle calls version 1
        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

    -- ===========================================
    -- PROCEDURE: record_score
    -- Purpose : validates, rounds and saves a score with its grade
    -- Params  : p_enrollment_id IN, p_score IN, p_message OUT
    -- Rules   : R5 (range + reg_util_pkg.round_score),
    --           R6 (reg_util_pkg.letter_grade), R8, R9
    -- ===========================================
    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2) IS
        v_score       NUMBER;
        v_grade       enrollments.grade%TYPE;
        v_old_score   enrollments.score%TYPE;
        v_student_id  enrollments.student_id%TYPE;
        v_course_id   enrollments.course_id%TYPE;
    BEGIN
        -- MAX() returns NULLs for a missing ID instead of raising
        -- NO_DATA_FOUND; the UPDATE's SQL%ROWCOUNT detects that case
        SELECT MAX(score), MAX(student_id), MAX(course_id)
        INTO   v_old_score, v_student_id, v_course_id
        FROM   enrollments
        WHERE  enrollment_id = p_enrollment_id;

        -- R5: range check first, nothing is changed if it fails
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            log_action(reg_constants_pkg.c_log_score_rejected, v_student_id, v_course_id,
                       'Enrollment ' || p_enrollment_id || ': score '
                       || NVL(TO_CHAR(p_score), 'NULL') || ' outside '
                       || reg_constants_pkg.c_score_min || '-' || reg_constants_pkg.c_score_max
                       || ', score unchanged');
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: score ' || NVL(TO_CHAR(p_score), 'NULL')
                         || ' must be between ' || reg_constants_pkg.c_score_min
                         || ' and ' || reg_constants_pkg.c_score_max;
            RETURN;
        END IF;

        v_score := reg_util_pkg.round_score(p_score);     -- R5
        v_grade := reg_util_pkg.letter_grade(v_score);    -- R6

        UPDATE enrollments
        SET    score = v_score,
               grade = v_grade
        WHERE  enrollment_id = p_enrollment_id;

        IF SQL%ROWCOUNT = 0 THEN
            log_action(reg_constants_pkg.c_log_score_rejected, NULL, NULL,
                       'Enrollment ' || p_enrollment_id || ' not found');
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
        ELSE
            log_action(reg_constants_pkg.c_log_score, v_student_id, v_course_id,
                       'Enrollment ' || p_enrollment_id || ': old score '
                       || NVL(TO_CHAR(v_old_score), 'none') || ', new score '
                       || v_score || ' (' || v_grade || ')');
            g_scores_saved := g_scores_saved + 1;
            p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
        END IF;
    END record_score;

    -- ===========================================
    -- PROCEDURE: recalculate_gpa
    -- Purpose : recalculates one student's GPA from the graded scores
    -- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
    -- Rules   : R7, R8 (only real changes are logged), R9
    -- ===========================================
    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER) IS
        v_avg NUMBER;
    BEGIN
        SELECT gpa INTO p_old_gpa
        FROM   students
        WHERE  student_id = p_student_id;

        -- AVG skips NULL scores; with nothing graded it returns NULL
        SELECT AVG(score) INTO v_avg
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    score IS NOT NULL;

        -- R7: recalculated only when at least one course is graded
        IF v_avg IS NULL THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor,
                                 reg_constants_pkg.c_gpa_decimals),
                           reg_constants_pkg.c_gpa_max);

        IF p_old_gpa IS NULL OR p_new_gpa <> p_old_gpa THEN
            UPDATE students
            SET    gpa = p_new_gpa
            WHERE  student_id = p_student_id;

            log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, NULL,
                       'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'none')
                       || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00'));
            g_gpa_updates := g_gpa_updates + 1;
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN       -- unknown student
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

    -- ===========================================
    -- PROCEDURE: print_session_summary
    -- Purpose : prints the session counters and the start time
    -- Params  : none
    -- Rules   : none (reads private state only, writes nothing)
    -- ===========================================
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== registrar_pkg session summary =====');
        DBMS_OUTPUT.PUT_LINE('Session started : '
                             || TO_CHAR(g_session_start, 'DD-MON-YYYY HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Semester        : ' || g_semester);
        DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled);
        DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_updates);
    END print_session_summary;

    -- ===========================================
    -- PROCEDURE: reset_session
    -- Purpose : sets the five counters back to zero
    -- Params  : none
    -- Rules   : none
    -- ===========================================
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled        := 0;
        g_rejected        := 0;
        g_scores_saved    := 0;
        g_scores_rejected := 0;
        g_gpa_updates     := 0;
        DBMS_OUTPUT.PUT_LINE('registrar_pkg: session counters reset.');
    END reset_session;

-- ---------------------------------------------------------------------
-- Initialization section: runs ONCE per session, the first time
-- anything in the package is referenced
-- ---------------------------------------------------------------------
BEGIN
    g_session_start := SYSTIMESTAMP;

    BEGIN
        -- current semester = the one most courses belong to
        -- (the latest one if there is a tie)
        SELECT semester
        INTO   g_semester
        FROM  (SELECT semester
               FROM   courses
               WHERE  semester IS NOT NULL
               GROUP  BY semester
               ORDER  BY COUNT(*) DESC, semester DESC)
        WHERE  ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_semester := 'unknown semester';
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

-- ---------------------------------------------------------------------
-- Compilation check
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- README question 2: when does the initialization section run?
-- First call in this session -> the 'loaded for' line appears.
-- Second call               -> it does not appear again.
-- (Then open a new unshared worksheet, Ctrl+Shift+N, and call it there:
--  a new session runs the initialization again.)
-- ---------------------------------------------------------------------
EXEC registrar_pkg.print_session_summary
EXEC registrar_pkg.print_session_summary

-- ---------------------------------------------------------------------
-- Quick smoke test (the full test is Phase 5), then undone
-- ---------------------------------------------------------------------
DECLARE
    v_msg     VARCHAR2(400);
    v_enr_id  enrollments.enrollment_id%TYPE;
    v_old     NUMBER;
    v_new     NUMBER;
BEGIN
    registrar_pkg.reset_session;

    registrar_pkg.enroll_student(1010, 'CS202', v_msg);
    DBMS_OUTPUT.PUT_LINE('enroll 1010 CS202 : ' || v_msg);
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('enroll 1001 CS101 : ' || v_msg);

    SELECT e.enrollment_id INTO v_enr_id
    FROM   enrollments e JOIN courses c ON c.course_id = e.course_id
    WHERE  e.student_id = 1010 AND c.course_code = 'CS202';

    registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('score ' || v_enr_id || ' 87.3   : ' || v_msg);
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('score 5 105       : ' || v_msg);

    registrar_pkg.recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('GPA 1010          : ' || TO_CHAR(v_old, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

    registrar_pkg.print_session_summary;
END;
/

ROLLBACK;

SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;   -- 75
