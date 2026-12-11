-- ============================================================
-- AUCA - INSY 8311 Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
--
-- File   : 04_registrar_pkg.sql
-- Phase  : 3 - registrar_pkg: private routines, session state
--              and the initialization section
-- Author : Mutangana Benoni | ID: 20252SEN412
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action, the session counters, the
--           session start time and the current semester (all in
--           the body only - see README)
-- Depends : reg_constants_pkg, reg_util_pkg
-- Note    : no COMMIT or ROLLBACK anywhere (R9); the caller owns
--           the transaction.
-- Author  : Mutangana Benoni | ID: 20252SEN412
-- ===========================================
CREATE OR REPLACE PACKAGE registrar_pkg
IS

    -- Enroll by course id (the screen version).
    PROCEDURE enroll_student(p_student_id IN  NUMBER,
                             p_course_id  IN  NUMBER,
                             p_message    OUT VARCHAR2);

    -- Enroll by course code (the paper-form version).
    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2);

    -- Validate, round and store one score.
    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2);

    -- Recalculate one student's GPA and report both values.
    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER);

    -- Report what this session did, without writing anything.
    PROCEDURE print_session_summary;

    -- Set the session counters back to zero.
    PROCEDURE reset_session;

END registrar_pkg;
/

SHOW ERRORS PACKAGE registrar_pkg


CREATE OR REPLACE PACKAGE BODY registrar_pkg
IS

    -- ------------------------------------------------------------
    -- PRIVATE SESSION STATE (3.4)
    -- These variables live for as long as the database session. They
    -- are declared in the body, so no caller can read or change a
    -- counter directly: the only way in is through the public
    -- procedures, and the only way out is print_session_summary.
    -- ------------------------------------------------------------
    g_session_start     TIMESTAMP;
    g_current_semester  VARCHAR2(50);

    g_enrolled          PLS_INTEGER := 0;
    g_enroll_rejected   PLS_INTEGER := 0;
    g_scores_saved      PLS_INTEGER := 0;
    g_scores_rejected   PLS_INTEGER := 0;
    g_gpa_updates       PLS_INTEGER := 0;

    -- ------------------------------------------------------------
    -- FORWARD DECLARATIONS of the private routines, so that the
    -- public procedures below may call them in any order.
    -- ------------------------------------------------------------
    FUNCTION can_enroll(p_student_id IN NUMBER,
                        p_course_id  IN NUMBER) RETURN VARCHAR2;

    PROCEDURE log_action(p_action     IN VARCHAR2,
                         p_student_id IN NUMBER,
                         p_course_id  IN NUMBER DEFAULT NULL,
                         p_details    IN VARCHAR2 DEFAULT NULL);


    -- ===========================================
    -- FUNCTION: can_enroll                    (PRIVATE, 3.2)
    -- Purpose : decides whether one enrollment request is allowed.
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
    -- Returns : 'OK', or the first failing rule in the required
    --           order: STUDENT NOT FOUND, STUDENT NOT ACTIVE,
    --           COURSE NOT FOUND, ALREADY ENROLLED, COURSE FULL,
    --           GPA TOO LOW
    -- Rules   : R1, R2, R3 (through reg_util_pkg.seats_left), R4
    -- Private : it is a decision internal to enrollment. Exposing
    --           it would let a caller read the rules and then insert
    --           an ENROLLMENTS row itself, bypassing the log.
    -- ===========================================
    FUNCTION can_enroll(p_student_id IN NUMBER,
                        p_course_id  IN NUMBER) RETURN VARCHAR2
    IS
        v_status      students.status%TYPE;
        v_gpa         students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_level       NUMBER;
        v_duplicates  NUMBER;
        v_seats       NUMBER;
    BEGIN
        -- R1 part 1: the student must exist.
        BEGIN
            SELECT status, gpa
              INTO v_status, v_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN reg_constants_pkg.c_reason_no_student;
        END;

        -- R1 part 2: the student must be Active.
        IF v_status IS NULL
           OR v_status <> reg_constants_pkg.c_status_active THEN
            RETURN reg_constants_pkg.c_reason_not_active;
        END IF;

        -- The course must exist. Its code is read here because the
        -- 500-level test (R4) is expressed in terms of the code.
        BEGIN
            SELECT course_code
              INTO v_course_code
              FROM courses
             WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN reg_constants_pkg.c_reason_no_course;
        END;

        -- R2: one student, one enrollment per course, whatever the
        -- status of that enrollment is.
        SELECT COUNT(*)
          INTO v_duplicates
          FROM enrollments
         WHERE student_id = p_student_id
           AND course_id  = p_course_id;

        IF v_duplicates > 0 THEN
            RETURN reg_constants_pkg.c_reason_duplicate;
        END IF;

        -- R3: capacity, answered by the shared utility function.
        v_seats := reg_util_pkg.seats_left(p_course_id);

        IF v_seats IS NULL OR v_seats <= 0 THEN
            RETURN reg_constants_pkg.c_reason_course_full;
        END IF;

        -- R4: the digits inside the course code give the level, so
        -- 'CS501' is a 500-level course. NVL on the GPA treats a
        -- student with no GPA yet as not qualified.
        v_level := TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));

        IF v_level IS NOT NULL
           AND v_level >= reg_constants_pkg.c_level_senior
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_senior THEN
            RETURN reg_constants_pkg.c_reason_gpa_too_low;
        END IF;

        RETURN reg_constants_pkg.c_ok;
    END can_enroll;


    -- ===========================================
    -- PROCEDURE: log_action                   (PRIVATE, 3.2)
    -- Purpose : writes exactly one REGISTRAR_LOG row.
    -- Params  : p_action, p_student_id, p_course_id, p_details
    -- Rules   : R8 (the five action names come from the constants
    --           package), R9 (no COMMIT here)
    -- Private : it is the module's own audit trail. If it were
    --           public, anyone could write log rows that no real
    --           action produced, and the trail would prove nothing.
    -- ===========================================
    PROCEDURE log_action(p_action     IN VARCHAR2,
                         p_student_id IN NUMBER,
                         p_course_id  IN NUMBER DEFAULT NULL,
                         p_details    IN VARCHAR2 DEFAULT NULL)
    IS
    BEGIN
        INSERT INTO registrar_log (log_id, action, student_id,
                                   course_id, details,
                                   logged_by, logged_at)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id,
                p_course_id, SUBSTR(p_details, 1, 400),
                USER, SYSDATE);
        -- No COMMIT: rule R9. The caller decides.
    END log_action;


    -- ===========================================
    -- PROCEDURE: enroll_student (version 1, by course id)
    -- Purpose : enrolls an eligible student, or records why not.
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER,
    --           p_message OUT VARCHAR2
    -- Rules   : R1-R4 through can_enroll, R8 through log_action,
    --           R9 (no transaction control)
    -- ===========================================
    PROCEDURE enroll_student(p_student_id IN  NUMBER,
                             p_course_id  IN  NUMBER,
                             p_message    OUT VARCHAR2)
    IS
        v_reason      VARCHAR2(30);
        v_course_code courses.course_code%TYPE;
    BEGIN
        v_reason := can_enroll(p_student_id, p_course_id);

        IF v_reason = reg_constants_pkg.c_ok THEN

            INSERT INTO enrollments (enrollment_id, student_id,
                                     course_id, enrollment_date,
                                     status, score, grade)
            VALUES (enrollment_seq.NEXTVAL, p_student_id,
                    p_course_id, SYSDATE,
                    reg_constants_pkg.c_status_active, NULL, NULL);

            SELECT course_code
              INTO v_course_code
              FROM courses
             WHERE course_id = p_course_id;

            log_action(reg_constants_pkg.c_action_enroll,
                       p_student_id,
                       p_course_id,
                       'Enrolled in ' || v_course_code ||
                       ' for ' || g_current_semester);

            g_enrolled := g_enrolled + 1;

            p_message := 'Enrolled: ' ||
                         reg_util_pkg.student_name(p_student_id) ||
                         ' in ' || v_course_code ||
                         ' (' || g_current_semester || ')';
        ELSE
            log_action(reg_constants_pkg.c_action_enroll_rejected,
                       p_student_id,
                       p_course_id,
                       v_reason);

            g_enroll_rejected := g_enroll_rejected + 1;

            p_message := 'Rejected: ' || v_reason;
        END IF;
    END enroll_student;


    -- ===========================================
    -- PROCEDURE: enroll_student (version 2, by course code)
    -- Purpose : the same service for staff holding a paper form
    --           that only shows the code, e.g. 'CS202'.
    -- Params  : p_student_id IN NUMBER, p_course_code IN VARCHAR2,
    --           p_message OUT VARCHAR2
    -- Rules   : it translates the code into an id and then calls
    --           version 1, so the enrollment logic exists once.
    -- ===========================================
    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2)
    IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id
              INTO v_course_id
              FROM courses
             WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                -- The code is unknown, so there is no id to pass on.
                -- This rejection is logged and counted here.
                log_action(reg_constants_pkg.c_action_enroll_rejected,
                           p_student_id,
                           NULL,
                           reg_constants_pkg.c_reason_no_course ||
                           ': ' || p_course_code);

                g_enroll_rejected := g_enroll_rejected + 1;

                p_message := 'Rejected: ' ||
                             reg_constants_pkg.c_reason_no_course;
                RETURN;
        END;

        -- Everything else is version 1's work.
        enroll_student(p_student_id => p_student_id,
                       p_course_id  => v_course_id,
                       p_message    => p_message);
    END enroll_student;


    -- ===========================================
    -- PROCEDURE: record_score
    -- Purpose : validates, rounds and stores one score with its
    --           letter grade.
    -- Params  : p_enrollment_id IN NUMBER, p_score IN NUMBER,
    --           p_message OUT VARCHAR2
    -- Rules   : R5 (range and rounding), R6 (letter grade),
    --           R8 (log), R9 (no transaction control)
    -- ===========================================
    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2)
    IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_old_score  enrollments.score%TYPE;
        v_new_score  enrollments.score%TYPE;
        v_grade      enrollments.grade%TYPE;
    BEGIN
        -- Step 1: the enrollment must exist.
        BEGIN
            SELECT student_id, course_id, score
              INTO v_student_id, v_course_id, v_old_score
              FROM enrollments
             WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_action(reg_constants_pkg.c_action_score_rejected,
                           NULL, NULL,
                           'Enrollment ' || p_enrollment_id ||
                           ' not found');

                g_scores_rejected := g_scores_rejected + 1;
                p_message := 'Rejected: enrollment not found';
                RETURN;
        END;

        -- Step 2: R5 range check. Nothing is written to ENROLLMENTS
        -- when the score is refused, so the old score stays.
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN

            log_action(reg_constants_pkg.c_action_score_rejected,
                       v_student_id, v_course_id,
                       'Invalid score ' ||
                       NVL(TO_CHAR(p_score), 'NULL') ||
                       ' for enrollment ' || p_enrollment_id);

            g_scores_rejected := g_scores_rejected + 1;

            p_message := 'Rejected: score must be between ' ||
                         reg_constants_pkg.c_score_min || ' and ' ||
                         reg_constants_pkg.c_score_max;
            RETURN;
        END IF;

        -- Step 3: R5 rounding and R6 grade, both from reg_util_pkg.
        v_new_score := reg_util_pkg.round_score(p_score);
        v_grade     := reg_util_pkg.letter_grade(v_new_score);

        UPDATE enrollments
           SET score = v_new_score,
               grade = v_grade
         WHERE enrollment_id = p_enrollment_id;

        log_action(reg_constants_pkg.c_action_score,
                   v_student_id, v_course_id,
                   'Enrollment ' || p_enrollment_id ||
                   ': old score ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
                   ', new score ' || TO_CHAR(v_new_score) ||
                   ' (' || v_grade || ')');

        g_scores_saved := g_scores_saved + 1;

        p_message := 'Score saved: ' || TO_CHAR(v_new_score) ||
                     ' (' || v_grade || ')';
    END record_score;


    -- ===========================================
    -- PROCEDURE: recalculate_gpa
    -- Purpose : recomputes one student's GPA from the graded scores.
    -- Params  : p_student_id IN NUMBER,
    --           p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
    -- Rules   : R7 (divisor, maximum and scale from the constants
    --           package; no change when nothing is graded yet),
    --           R8 (log only a real change), R9
    -- ===========================================
    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER)
    IS
        v_current  students.gpa%TYPE;
        v_average  NUMBER;
    BEGIN
        BEGIN
            SELECT gpa
              INTO v_current
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                -- Nothing to report for a student who does not exist.
                p_old_gpa := NULL;
                p_new_gpa := NULL;
                RETURN;
        END;

        p_old_gpa := v_current;
        p_new_gpa := v_current;

        -- R7: only graded enrollments take part in the average.
        SELECT AVG(score)
          INTO v_average
          FROM enrollments
         WHERE student_id = p_student_id
           AND score IS NOT NULL;

        IF v_average IS NULL THEN
            -- No course graded yet, so the GPA is left alone.
            RETURN;
        END IF;

        p_new_gpa := LEAST(reg_constants_pkg.c_gpa_max,
                           ROUND(v_average / reg_constants_pkg.c_gpa_divisor,
                                 reg_constants_pkg.c_gpa_scale));

        IF p_new_gpa <> NVL(v_current, -1) THEN
            UPDATE students
               SET gpa = p_new_gpa
             WHERE student_id = p_student_id;

            log_action(reg_constants_pkg.c_action_gpa_update,
                       p_student_id, NULL,
                       'GPA ' || NVL(TO_CHAR(v_current), 'NULL') ||
                       ' -> ' || TO_CHAR(p_new_gpa));

            g_gpa_updates := g_gpa_updates + 1;
        END IF;
    END recalculate_gpa;


    -- ===========================================
    -- PROCEDURE: print_session_summary
    -- Purpose : shows what this session has done so far. It reads
    --           the private counters and writes nothing at all,
    --           which is exactly what the Registrar asked for.
    -- Params  : none
    -- Rules   : R9 (and no INSERT either)
    -- ===========================================
    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('============================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Session started : ' ||
            TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS.FF3'));
        DBMS_OUTPUT.PUT_LINE('Semester        : ' ||
            NVL(g_current_semester, 'not set'));
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled);
        DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_enroll_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_updates);
        DBMS_OUTPUT.PUT_LINE('============================================');
    END print_session_summary;


    -- ===========================================
    -- PROCEDURE: reset_session
    -- Purpose : puts the five counters back to zero so that a new
    --           working session can be measured. The start time is
    --           kept, because the package was still loaded at that
    --           moment and that is what it records.
    -- Params  : none
    -- ===========================================
    PROCEDURE reset_session
    IS
    BEGIN
        g_enrolled        := 0;
        g_enroll_rejected := 0;
        g_scores_saved    := 0;
        g_scores_rejected := 0;
        g_gpa_updates     := 0;

        DBMS_OUTPUT.PUT_LINE('registrar_pkg session counters reset to zero.');
    END reset_session;


-- ------------------------------------------------------------
-- INITIALIZATION SECTION (3.4)
-- The statements between this BEGIN and the END of the body run
-- once per session, the first time anything in registrar_pkg is
-- touched, and never again in that session.
-- ------------------------------------------------------------
BEGIN
    g_session_start := SYSTIMESTAMP;

    -- The current semester is read from COURSES. MAX gives the
    -- latest semester value on file, which is the one the registrar
    -- is enrolling into.
    BEGIN
        SELECT MAX(semester)
          INTO g_current_semester
          FROM courses;
    EXCEPTION
        WHEN OTHERS THEN
            g_current_semester := NULL;
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' ||
                         NVL(g_current_semester, 'unknown semester'));

END registrar_pkg;
/

SHOW ERRORS PACKAGE BODY registrar_pkg

PROMPT
PROMPT --- Compilation status of registrar_pkg

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'REGISTRAR_PKG'
 ORDER BY object_type;

PROMPT
PROMPT ============================================================
PROMPT PHASE 3 CHECK: the initialization section runs once only
PROMPT ============================================================

PROMPT
PROMPT --- First touch of the package in this session
BEGIN
    registrar_pkg.print_session_summary;
END;
/

PROMPT
PROMPT --- Second touch in the SAME session: no 'loaded' line again
BEGIN
    registrar_pkg.print_session_summary;
END;
/

PROMPT
PROMPT --- The private elements are not reachable from outside.
PROMPT --- Uncomment either call to capture the PLS-00302 error.
-- Remove the leading "-- " from the four lines below to reproduce
-- the error, then put it back so that the script runs clean.
-- (Line comments are used here on purpose: a lone "/" inside a
--  /* ... */ block would still be read as a terminator.)
--
-- BEGIN
--     DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /

PROMPT
PROMPT ============================================================
PROMPT END OF PHASE 3
PROMPT ============================================================
