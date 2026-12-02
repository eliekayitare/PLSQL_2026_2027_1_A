-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0 - Packages
-- Script : 04_registrar_pkg.sql
-- Run as : HUSSINA (XEPDB1)
-- Author : Umutoni Hussina | ID: 28222
-- ============================================================

-- PACKAGE SPECIFICATION
-- Public: two enroll_student overloads, record_score,
-- recalculate_gpa, print_session_summary, reset_session.
-- Private eligibility and logging routines remain in the body.

CREATE OR REPLACE PACKAGE registrar_pkg AS
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    );

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    );

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    );

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    );

    PROCEDURE print_session_summary;
    PROCEDURE reset_session;
END registrar_pkg;
/

-- PACKAGE BODY
CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

-- Private session state. These variables exist for this database
-- session and are not stored in database tables.
    g_enrolled_count       PLS_INTEGER := 0;
    g_rejected_count       PLS_INTEGER := 0;
    g_scores_saved_count  PLS_INTEGER := 0;
    g_scores_rejected_count PLS_INTEGER := 0;
    g_gpa_updated_count   PLS_INTEGER := 0;
    g_session_start       TIMESTAMP;
    g_current_semester    VARCHAR2(30);

-- PRIVATE FUNCTION: can_enroll
-- Parameters: student ID and course ID. Rules R1-R4.
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER
    ) RETURN VARCHAR2 IS
        v_status       students.status%TYPE;
        v_student_gpa  students.gpa%TYPE;
        v_course_code  courses.course_code%TYPE;
        v_course_count NUMBER;
        v_duplicate    NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa
            INTO v_status, v_student_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF UPPER(v_status) <> UPPER(reg_constants_pkg.c_active_status) THEN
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
        INTO v_duplicate
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id
          AND UPPER(status) = 'ACTIVE';

        IF v_duplicate > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        IF NVL(reg_util_pkg.seats_left(p_course_id), 0) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        IF SUBSTR(UPPER(v_course_code), 3, 1) = '5'
           AND NVL(v_student_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

-- PRIVATE PROCEDURE: log_action
    PROCEDURE log_action(
        p_action IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_details IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO registrar_log (
            log_id, action, student_id, course_id,
            details, logged_by, logged_at
        )
        VALUES (
            registrar_log_seq.NEXTVAL, p_action, p_student_id,
            p_course_id, SUBSTR(p_details, 1, 400), USER, SYSDATE
        );
    END log_action;

-- PUBLIC PROCEDURE: enroll_student by course ID.
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    ) IS
        v_reason      VARCHAR2(100);
        v_student     VARCHAR2(120);
        v_course_code courses.course_code%TYPE;
        v_enrollment_id NUMBER;
    BEGIN
        v_reason := can_enroll(p_student_id, p_course_id);

        IF v_reason <> 'OK' THEN
            g_rejected_count := g_rejected_count + 1;
            p_message := 'Rejected: ' || v_reason;
            log_action(reg_constants_pkg.c_log_enroll_rejected,
                       p_student_id, p_course_id, p_message);
            RETURN;
        END IF;

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        v_student := reg_util_pkg.student_name(p_student_id);

        INSERT INTO enrollments (
            enrollment_id, student_id, course_id,
            enrollment_date, grade, score, status
        )
        VALUES (
            enrollment_seq.NEXTVAL, p_student_id, p_course_id,
            SYSDATE, NULL, NULL, reg_constants_pkg.c_active_status
        )
        RETURNING enrollment_id INTO v_enrollment_id;

        g_enrolled_count := g_enrolled_count + 1;
        p_message := 'Enrolled: ' || v_student || ' in ' ||
                     v_course_code || ' (' || g_current_semester || ')';

        log_action(reg_constants_pkg.c_log_enroll,
                   p_student_id, p_course_id,
                   p_message || '; enrollment_id=' || v_enrollment_id);
    END enroll_student;

-- PUBLIC PROCEDURE: enroll_student by course code.
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    ) IS
        v_course_id NUMBER;
    BEGIN
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                g_rejected_count := g_rejected_count + 1;
                p_message := 'Rejected: COURSE NOT FOUND';
                log_action(reg_constants_pkg.c_log_enroll_rejected,
                           p_student_id, NULL, p_message);
                RETURN;
        END;

        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

-- PUBLIC PROCEDURE: record_score.
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    ) IS
        v_student_id NUMBER;
        v_course_id NUMBER;
        v_rounded_score NUMBER;
        v_grade VARCHAR2(2);
    BEGIN
        SELECT student_id, course_id
        INTO v_student_id, v_course_id
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            g_scores_rejected_count := g_scores_rejected_count + 1;
            p_message := 'Rejected: SCORE MUST BE BETWEEN 0 AND 100';
            log_action(reg_constants_pkg.c_log_score_rejected,
                       v_student_id, v_course_id, p_message);
            RETURN;
        END IF;

        v_rounded_score := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_rounded_score);

        UPDATE enrollments
        SET score = v_rounded_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        g_scores_saved_count := g_scores_saved_count + 1;
        p_message := 'Score saved: ' || TO_CHAR(v_rounded_score) ||
                     ' (' || v_grade || ')';

        log_action(reg_constants_pkg.c_log_score,
                   v_student_id, v_course_id,
                   p_message || '; enrollment_id=' || p_enrollment_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_scores_rejected_count := g_scores_rejected_count + 1;
            p_message := 'Rejected: ENROLLMENT NOT FOUND';
            log_action(reg_constants_pkg.c_log_score_rejected,
                       NULL, NULL, p_message);
    END record_score;

-- PUBLIC PROCEDURE: recalculate_gpa.
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    ) IS
        v_average_score NUMBER;
        v_score_count NUMBER;
    BEGIN
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT AVG(score), COUNT(score)
        INTO v_average_score, v_score_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        p_new_gpa := p_old_gpa;

        IF v_score_count > 0 THEN
            p_new_gpa := ROUND(
                LEAST(v_average_score / reg_constants_pkg.c_gpa_divisor,
                      reg_constants_pkg.c_gpa_max), 2
            );

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            g_gpa_updated_count := g_gpa_updated_count + 1;

            log_action(reg_constants_pkg.c_log_gpa_update,
                       p_student_id, NULL,
                       'GPA changed from ' || TO_CHAR(p_old_gpa) ||
                       ' to ' || TO_CHAR(p_new_gpa));
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

-- PUBLIC PROCEDURE: print_session_summary.
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Session started: ' ||
                             TO_CHAR(g_session_start, 'DD-MON-YYYY HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || g_enrolled_count);
        DBMS_OUTPUT.PUT_LINE('Rejected: ' || g_rejected_count);
        DBMS_OUTPUT.PUT_LINE('Scores saved: ' || g_scores_saved_count);
        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || g_scores_rejected_count);
        DBMS_OUTPUT.PUT_LINE('GPA updates: ' || g_gpa_updated_count);
    END print_session_summary;

-- PUBLIC PROCEDURE: reset_session.
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled_count := 0;
        g_rejected_count := 0;
        g_scores_saved_count := 0;
        g_scores_rejected_count := 0;
        g_gpa_updated_count := 0;
    END reset_session;

-- PACKAGE INITIALIZATION
BEGIN
    g_session_start := SYSTIMESTAMP;

    BEGIN
        SELECT MAX(semester)
        INTO g_current_semester
        FROM courses;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_current_semester := 'Unknown semester';
    END;

    IF g_current_semester IS NULL THEN
        g_current_semester := 'Unknown semester';
    END IF;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/

-- Confirm package specification and body status.
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;
