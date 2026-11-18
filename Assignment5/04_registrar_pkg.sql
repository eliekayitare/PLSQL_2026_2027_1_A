-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5 (Project): Registrar Module 2.0 - Packages
-- Phase 3 : registrar_pkg - private routines, state, initialization (30 pts)
-- Script  : 04_registrar_pkg.sql
-- Run as  : lecturer (XEPDB1), after 03_reg_util_pkg.sql
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- Rule R9: no routine in this package contains COMMIT or ROLLBACK.
-- The caller decides.
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200

-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : (body only) log_action, can_enroll, the 5 session
--           counters, the session start time, the semester,
--           c_nls
-- Uses    : reg_constants_pkg, reg_util_pkg
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
CREATE OR REPLACE PACKAGE registrar_pkg IS

    -- Enroll a student by course ID
    PROCEDURE enroll_student (p_student_id IN  NUMBER,
                              p_course_id  IN  NUMBER,
                              p_message    OUT VARCHAR2);

    -- Enroll a student by course code (e.g. 'CS202'); calls the ID version
    PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                              p_course_code IN  VARCHAR2,
                              p_message     OUT VARCHAR2);

    PROCEDURE record_score (p_enrollment_id IN  NUMBER,
                            p_score         IN  NUMBER,
                            p_message       OUT VARCHAR2);

    PROCEDURE recalculate_gpa (p_student_id IN  NUMBER,
                               p_old_gpa    OUT NUMBER,
                               p_new_gpa    OUT NUMBER);

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;

END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

    -- ------------------------------------------------------------
    -- PRIVATE session state: lives as long as the database session
    -- ------------------------------------------------------------
    g_enrolled         NUMBER := 0;   -- students enrolled
    g_enroll_rejected  NUMBER := 0;   -- enrollments rejected
    g_scores_saved     NUMBER := 0;   -- scores saved
    g_scores_rejected  NUMBER := 0;   -- scores rejected
    g_gpa_updates      NUMBER := 0;   -- GPAs updated

    g_session_start    TIMESTAMP;                    -- set by the initialization section
    g_semester         courses.semester%TYPE;        -- set by the initialization section

    -- PRIVATE constant: format of the decimal point in TO_CHAR (so that
    -- 3.5 is never written as 3,5 whatever the NLS settings are)
    c_nls CONSTANT VARCHAR2(40) := 'NLS_NUMERIC_CHARACTERS=''.,''';

    -- ============================================
    -- PRIVATE PROCEDURE: log_action
    -- Purpose : writes one row into REGISTRAR_LOG
    -- Params  : p_action     IN VARCHAR2 (one of the c_act_ constants)
    --           p_student_id IN NUMBER
    --           p_course_id  IN NUMBER
    --           p_details    IN VARCHAR2
    -- Rules   : R8 (logged_by and logged_at come from the column defaults)
    -- ============================================
    PROCEDURE log_action (p_action     IN VARCHAR2,
                          p_student_id IN NUMBER,
                          p_course_id  IN NUMBER,
                          p_details    IN VARCHAR2) IS
    BEGIN
        INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id,
                p_course_id, SUBSTR(p_details, 1, 400));
    END log_action;

    -- ============================================
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose : checks whether a student may enroll in a course
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
    -- Returns : 'OK' or the FIRST rule that fails, in this order:
    --           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE' (R1),
    --           'COURSE NOT FOUND', 'ALREADY ENROLLED' (R2),
    --           'COURSE FULL' (R3), 'GPA TOO LOW' (R4)
    -- Uses    : reg_util_pkg.seats_left, reg_constants_pkg
    -- ============================================
    FUNCTION can_enroll (p_student_id IN NUMBER,
                         p_course_id  IN NUMBER) RETURN VARCHAR2 IS
        v_status      students.status%TYPE;
        v_gpa         students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_existing    NUMBER;
    BEGIN
        -- 1. Does the student exist?
        BEGIN
            SELECT status, gpa
            INTO   v_status, v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- 2. R1: only Active students may enroll
        IF v_status IS NULL OR v_status <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- 3. Does the course exist?
        BEGIN
            SELECT course_code
            INTO   v_course_code
            FROM   courses
            WHERE  course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- 4. R2: no second enrollment in the same course
        --    (any status: ENROLLMENTS has UNIQUE(student_id, course_id))
        SELECT COUNT(*)
        INTO   v_existing
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    course_id  = p_course_id;

        IF v_existing > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- 5. R3: the course must have a free seat
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- 6. R4: 500-level courses need a minimum GPA
        IF REGEXP_SUBSTR(v_course_code, '[0-9]') = reg_constants_pkg.c_advanced_level_digit
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- ============================================
    -- PUBLIC PROCEDURE: enroll_student (by course ID)
    -- Purpose : enrolls a student in a course if the rules allow it
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER,
    --           p_message OUT VARCHAR2
    --             'Enrolled: [name] in [code] ([semester])'
    --             or 'Rejected: [reason]'
    -- Uses    : can_enroll, log_action, reg_util_pkg.student_name
    -- Rules   : R1, R2, R3, R4 (through can_enroll), R8
    -- ============================================
    PROCEDURE enroll_student (p_student_id IN  NUMBER,
                              p_course_id  IN  NUMBER,
                              p_message    OUT VARCHAR2) IS
        v_result      VARCHAR2(30);
        v_course_code courses.course_code%TYPE;
    BEGIN
        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result = 'OK' THEN
            INSERT INTO enrollments
                   (enrollment_id, student_id, course_id,
                    enrollment_date, grade, score, status)
            VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
                    SYSDATE, NULL, NULL, reg_constants_pkg.c_enrollment_active);

            SELECT course_code
            INTO   v_course_code
            FROM   courses
            WHERE  course_id = p_course_id;

            log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id,
                       'Enrolled in ' || v_course_code);
            g_enrolled := g_enrolled + 1;
            p_message  := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                          || ' in ' || v_course_code || ' (' || g_semester || ')';
        ELSE
            log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id,
                       p_course_id, v_result);
            g_enroll_rejected := g_enroll_rejected + 1;
            p_message := 'Rejected: ' || v_result;
        END IF;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN   -- safety net for UNIQUE(student, course)
            log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id,
                       p_course_id, 'ALREADY ENROLLED');
            g_enroll_rejected := g_enroll_rejected + 1;
            p_message := 'Rejected: ALREADY ENROLLED';
    END enroll_student;

    -- ============================================
    -- PUBLIC PROCEDURE: enroll_student (by course code)
    -- Purpose : finds the course ID of a course code, then calls
    --           the ID version, so the enrollment logic exists
    --           only once
    -- Params  : p_student_id IN NUMBER, p_course_code IN VARCHAR2,
    --           p_message OUT VARCHAR2
    -- Uses    : enroll_student (ID version), log_action
    -- Rules   : R1-R4 (through the ID version), R8
    -- ============================================
    PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                              p_course_code IN  VARCHAR2,
                              p_message     OUT VARCHAR2) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        -- MAX gives NULL (and not an error) when the code does not exist
        SELECT MAX(course_id)
        INTO   v_course_id
        FROM   courses
        WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));

        IF v_course_id IS NULL THEN
            log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id,
                       NULL, 'COURSE NOT FOUND (' || p_course_code || ')');
            g_enroll_rejected := g_enroll_rejected + 1;
            p_message := 'Rejected: COURSE NOT FOUND';
        ELSE
            enroll_student(p_student_id, v_course_id, p_message);   -- ID version
        END IF;
    END enroll_student;

    -- ============================================
    -- PUBLIC PROCEDURE: record_score
    -- Purpose : saves a score and its letter grade for an enrollment
    -- Params  : p_enrollment_id IN NUMBER, p_score IN NUMBER,
    --           p_message OUT VARCHAR2
    --             'Score saved: 87.5 (B)' or 'Rejected: [reason]'
    -- Uses    : reg_util_pkg.round_score, reg_util_pkg.letter_grade,
    --           log_action
    -- Rules   : R5, R6, R8
    -- ============================================
    PROCEDURE record_score (p_enrollment_id IN  NUMBER,
                            p_score         IN  NUMBER,
                            p_message       OUT VARCHAR2) IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_old_score  enrollments.score%TYPE;
        v_score      NUMBER;
        v_grade      enrollments.grade%TYPE;

        -- Writes a number without useless zeros (91 -> '91', 87.5 -> '87.5')
        FUNCTION fmt (p_number IN NUMBER) RETURN VARCHAR2 IS
        BEGIN
            IF p_number IS NULL THEN
                RETURN 'none';
            END IF;
            RETURN RTRIM(TO_CHAR(p_number, 'FM990.99', c_nls), '.');
        END fmt;
    BEGIN
        -- MAX never raises NO_DATA_FOUND: it gives NULL when the
        -- enrollment does not exist, so the rejection can still be logged
        SELECT MAX(student_id), MAX(course_id), MAX(score)
        INTO   v_student_id, v_course_id, v_old_score
        FROM   enrollments
        WHERE  enrollment_id = p_enrollment_id;

        -- R5: the score must be inside the allowed range
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score THEN
            log_action(reg_constants_pkg.c_act_score_rejected, v_student_id,
                       v_course_id,
                       'Score ' || fmt(p_score) || ' is outside '
                       || reg_constants_pkg.c_min_score || '-'
                       || reg_constants_pkg.c_max_score
                       || ' (enrollment ' || p_enrollment_id || ')');
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: score must be between '
                         || reg_constants_pkg.c_min_score || ' and '
                         || reg_constants_pkg.c_max_score;
            RETURN;
        END IF;

        v_score := reg_util_pkg.round_score(p_score);     -- R5
        v_grade := reg_util_pkg.letter_grade(v_score);    -- R6

        UPDATE enrollments
        SET    score = v_score,
               grade = v_grade
        WHERE  enrollment_id = p_enrollment_id;

        -- SQL%ROWCOUNT = 0 means no enrollment has this ID
        IF SQL%ROWCOUNT = 0 THEN
            log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                       'Enrollment ' || p_enrollment_id || ' not found');
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: enrollment not found';
        ELSE
            log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
                       'Score changed from ' || fmt(v_old_score) || ' to '
                       || fmt(v_score) || ' (' || v_grade || ') for enrollment '
                       || p_enrollment_id);
            g_scores_saved := g_scores_saved + 1;
            p_message := 'Score saved: ' || fmt(v_score) || ' (' || v_grade || ')';
        END IF;
    END record_score;

    -- ============================================
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- Purpose : recalculates the GPA of one student
    -- Params  : p_student_id IN NUMBER,
    --           p_old_gpa OUT NUMBER (GPA before the call),
    --           p_new_gpa OUT NUMBER (GPA after the call)
    --           With no graded course both OUT parameters hold the
    --           current GPA and nothing changes. For an unknown
    --           student both are NULL.
    -- Uses    : log_action, reg_constants_pkg
    -- Rules   : R7 (average / divisor, 2 decimals, never above the
    --           maximum, only when at least one course is graded), R8
    -- ============================================
    PROCEDURE recalculate_gpa (p_student_id IN  NUMBER,
                               p_old_gpa    OUT NUMBER,
                               p_new_gpa    OUT NUMBER) IS
        v_found   NUMBER;
        v_old_gpa students.gpa%TYPE;
        v_new_gpa students.gpa%TYPE;
        v_average NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO   v_found
        FROM   students
        WHERE  student_id = p_student_id;

        IF v_found = 0 THEN                -- unknown student: nothing to do
            p_old_gpa := NULL;
            p_new_gpa := NULL;
            RETURN;
        END IF;

        SELECT gpa
        INTO   v_old_gpa
        FROM   students
        WHERE  student_id = p_student_id;

        v_new_gpa := v_old_gpa;            -- default: nothing changes

        -- AVG ignores NULL scores and gives NULL when no row qualifies
        SELECT ROUND(AVG(score), 2)
        INTO   v_average
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    score IS NOT NULL;

        IF v_average IS NOT NULL THEN      -- at least one graded course
            v_new_gpa := LEAST(ROUND(v_average / reg_constants_pkg.c_gpa_divisor, 2),
                               reg_constants_pkg.c_gpa_max);

            IF v_old_gpa IS NULL OR v_new_gpa <> v_old_gpa THEN
                UPDATE students
                SET    gpa = v_new_gpa
                WHERE  student_id = p_student_id;

                log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                           'GPA changed from '
                           || NVL(TO_CHAR(v_old_gpa, 'FM0.00', c_nls), 'none')
                           || ' to ' || TO_CHAR(v_new_gpa, 'FM0.00', c_nls));
                g_gpa_updates := g_gpa_updates + 1;
            END IF;
        END IF;

        p_old_gpa := v_old_gpa;
        p_new_gpa := v_new_gpa;
    END recalculate_gpa;

    -- ============================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- Purpose : prints the session counters and the session start time
    --           (nothing is written to the database)
    -- Params  : none
    -- Rules   : none (reporting only)
    -- ============================================
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== REGISTRAR SESSION SUMMARY ===');
        DBMS_OUTPUT.PUT_LINE('Session started  : '
                             || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Semester         : ' || g_semester);
        DBMS_OUTPUT.PUT_LINE('Enrolled         : ' || g_enrolled);
        DBMS_OUTPUT.PUT_LINE('Rejected         : ' || g_enroll_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved     : ' || g_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected  : ' || g_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPA updates      : ' || g_gpa_updates);
    END print_session_summary;

    -- ============================================
    -- PUBLIC PROCEDURE: reset_session
    -- Purpose : sets the five session counters back to zero
    --           (the start time and the semester are not changed)
    -- Params  : none
    -- Rules   : none
    -- ============================================
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled        := 0;
        g_enroll_rejected := 0;
        g_scores_saved    := 0;
        g_scores_rejected := 0;
        g_gpa_updates     := 0;
    END reset_session;

-- ------------------------------------------------------------
-- INITIALIZATION SECTION: runs ONCE per session, the first time
-- anything from this package is used in that session
-- ------------------------------------------------------------
BEGIN
    g_session_start := SYSTIMESTAMP;

    SELECT MAX(semester)
    INTO   g_semester
    FROM   courses;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

-- ============================================================
-- Compile check: specification and body VALID, USER_ERRORS empty
-- (no routine of the package is called here, so the initialization
--  section has not run yet in this session)
-- ============================================================
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

SELECT name, type, line, text
FROM   user_errors
WHERE  name = 'REGISTRAR_PKG';
