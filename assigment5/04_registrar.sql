-- =====================================================================
-- Assignment 5 - Script 04: registrar_pkg (Phase 3)
-- Author : Mugisha Freddy | ID: 20251SEN002
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- =====================================================================
-- PACKAGE: registrar_pkg
-- Handles course enrollments, score entry, GPA recalculation (R1-R9),
-- session-level counters, and one-time initialization per session.
--
-- Public procedures:
--   enroll_student (by course_id or course_code)
--   record_score
--   recalculate_gpa
--   print_session_summary
--   reset_session
-- =====================================================================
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
    -- Private session state (isolated per database session; hidden from
    -- callers outside the package body).
    -- -----------------------------------------------------------------
    g_enrolled         PLS_INTEGER := 0;
    g_rejected         PLS_INTEGER := 0;
    g_scores_saved     PLS_INTEGER := 0;
    g_scores_rejected  PLS_INTEGER := 0;
    g_gpa_updates      PLS_INTEGER := 0;
    g_session_start    TIMESTAMP;
    g_semester         VARCHAR2(50);

    -- =================================================================
    -- PROCEDURE: log_action (private)
    -- Central audit writer for REGISTRAR_LOG (Rules R8 and R9; no COMMIT).
    -- =================================================================
    PROCEDURE log_action (p_action     IN registrar_log.action%TYPE,
                          p_student_id IN registrar_log.student_id%TYPE,
                          p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
                          p_details    IN VARCHAR2                     DEFAULT NULL) IS
    BEGIN
        -- logged_by and logged_at rely on table column defaults
        INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
                SUBSTR(p_details, 1, 400));
    END log_action;

    -- =================================================================
    -- FUNCTION: can_enroll (private)
    -- Checks enrollment eligibility against R1-R4 in priority order and
    -- returns 'OK' or the first rejection reason:
    --   STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND,
    --   ALREADY ENROLLED, COURSE FULL, GPA TOO LOW
    -- =================================================================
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

        -- Rule R1: student must be active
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

        -- Rule R2: prevent duplicate enrollment rows
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    course_id  = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- Rule R3: ensure seats remain
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Rule R4: verify minimum GPA for 500-level courses
        IF REGEXP_SUBSTR(v_code, '[0-9]') = reg_constants_pkg.c_level_500_digit
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_gpa_min_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- =================================================================
    -- PROCEDURE: enroll_student (overload 1: by course_id)
    -- Enrolls a student when can_enroll passes; otherwise logs and counts
    -- the rejection (Rules R1-R4, R8, R9).
    -- =================================================================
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
        -- Guard against race conditions hitting the unique (student_id, course_id) index
        WHEN DUP_VAL_ON_INDEX THEN
            log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, p_course_id,
                       'ALREADY ENROLLED (caught by unique constraint)');
            g_rejected := g_rejected + 1;
            p_message  := 'Rejected: ALREADY ENROLLED';
    END enroll_student;

    -- =================================================================
    -- PROCEDURE: enroll_student (overload 2: by course_code)
    -- Looks up course_id from p_course_code and delegates to the ID
    -- overload, or logs a rejection if the course code does not exist.
    -- =================================================================
    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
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

        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

    -- =================================================================
    -- PROCEDURE: record_score
    -- Validates score range (Rule R5), rounds to step, assigns letter
    -- grade (Rule R6), updates the enrollment, and logs outcome (R8, R9).
    -- =================================================================
    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2) IS
        v_score       NUMBER;
        v_grade       enrollments.grade%TYPE;
        v_old_score   enrollments.score%TYPE;
        v_student_id  enrollments.student_id%TYPE;
        v_course_id   enrollments.course_id%TYPE;
    BEGIN
        -- MAX() avoids NO_DATA_FOUND on missing enrollments; SQL%ROWCOUNT catches it below
        SELECT MAX(score), MAX(student_id), MAX(course_id)
        INTO   v_old_score, v_student_id, v_course_id
        FROM   enrollments
        WHERE  enrollment_id = p_enrollment_id;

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

        v_score := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_score);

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

    -- =================================================================
    -- PROCEDURE: recalculate_gpa
    -- Recomputes a student's GPA from non-NULL enrollment scores (Rule R7)
    -- and updates/logs only when the GPA actually changes (Rule R8, R9).
    -- =================================================================
    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER) IS
        v_avg NUMBER;
    BEGIN
        SELECT gpa INTO p_old_gpa
        FROM   students
        WHERE  student_id = p_student_id;

        SELECT AVG(score) INTO v_avg
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    score IS NOT NULL;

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
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

    -- =================================================================
    -- PROCEDURE: print_session_summary
    -- Displays session start time, active semester, and activity counts.
    -- =================================================================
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

    -- =================================================================
    -- PROCEDURE: reset_session
    -- Resets all five session counters back to zero.
    -- =================================================================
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
-- Package initialization: runs once per session on first reference
-- ---------------------------------------------------------------------
BEGIN
    g_session_start := SYSTIMESTAMP;

    BEGIN
        -- Pick the semester with the most courses (latest on ties)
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

-- Check package spec and body status
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

-- Verify one-time initialization per session:
-- First call prints 'loaded for ...'; subsequent calls in the same session do not.
EXEC registrar_pkg.print_session_summary
EXEC registrar_pkg.print_session_summary

-- Smoke test block (rolled back at the end so table state stays clean)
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