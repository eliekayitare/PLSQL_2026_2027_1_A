/*
PACKAGE : registrar_pkg
Purpose : Enrollment, scores, GPA recalculation, and session state (R1-R9)
Public  : enroll_student (2 versions), record_score,
          recalculate_gpa, print_session_summary, reset_session
Author  : Eric Kayihura  ID: 29719
*/
CREATE OR REPLACE PACKAGE registrar_pkg IS

    PROCEDURE enroll_student(p_student_id IN  NUMBER,
                             p_course_id  IN  NUMBER,
                             p_message    OUT VARCHAR2);

    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2);

    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2);

    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_message    OUT VARCHAR2,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER);

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;

END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

    -- Private session state variables
    v_session_start       TIMESTAMP;
    v_current_semester    courses.semester%TYPE;
    v_enrolled_cnt        NUMBER := 0;
    v_rejected_cnt        NUMBER := 0;
    v_scores_saved_cnt    NUMBER := 0;
    v_scores_rejected_cnt NUMBER := 0;
    v_gpa_updated_cnt     NUMBER := 0;

    -- Purpose: Write one audit row to REGISTRAR_LOG (R8, R9: no COMMIT)
    -- Params : p_action, p_student_id, p_course_id, p_details
    PROCEDURE log_action(p_action     IN VARCHAR2,
                         p_student_id IN NUMBER,
                         p_course_id  IN NUMBER,
                         p_details    IN VARCHAR2) IS
    BEGIN
        INSERT INTO registrar_log (
            log_id, action, student_id, course_id, details, logged_by, logged_at
        ) VALUES (
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            p_details,
            USER,
            SYSDATE
        );
    END log_action;

    -- Purpose: Validate enrollment rules R1-R4 in exact priority order
    -- Params : p_student_id (IN), p_course_id (IN)
    FUNCTION can_enroll(p_student_id IN NUMBER,
                        p_course_id  IN NUMBER) RETURN VARCHAR2 IS
        v_stu_status   students.status%TYPE;
        v_stu_gpa      students.gpa%TYPE;
        v_course_code  courses.course_code%TYPE;
        v_dup_cnt      NUMBER;
    BEGIN
        -- 1. Check student existence and active status (R1)
        BEGIN
            SELECT status, gpa
            INTO v_stu_status, v_stu_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF v_stu_status <> reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- 2. Check course existence
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- 3. Check duplicate active enrollment (R2)
        SELECT COUNT(*)
        INTO v_dup_cnt
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id  = p_course_id
          AND status     = reg_constants_pkg.c_status_active;

        IF v_dup_cnt > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- 4. Check seat availability (R3)
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- 5. Check 500-level GPA requirement (R4)
        IF REGEXP_SUBSTR(v_course_code, '[0-9]') = reg_constants_pkg.c_500_level_prefix
           AND NVL(v_stu_gpa, 0) < reg_constants_pkg.c_500_level_min_gpa THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- Purpose: Enroll a student by course ID after validating R1-R4 (R8, R9)
    -- Params : p_student_id (IN), p_course_id (IN), p_message (OUT)
    PROCEDURE enroll_student(p_student_id IN  NUMBER,
                             p_course_id  IN  NUMBER,
                             p_message    OUT VARCHAR2) IS
        v_check       VARCHAR2(50);
        v_course_code courses.course_code%TYPE;
        v_semester    courses.semester%TYPE;
        v_new_id      NUMBER;
    BEGIN
        v_check := can_enroll(p_student_id, p_course_id);

        IF v_check <> 'OK' THEN
            p_message := 'Rejected: ' || v_check;
            v_rejected_cnt := v_rejected_cnt + 1;
            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                p_message
            );
            RETURN;
        END IF;

        SELECT course_code, NVL(semester, v_current_semester)
        INTO v_course_code, v_semester
        FROM courses
        WHERE course_id = p_course_id;

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_new_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id, student_id, course_id, enrollment_date, status
        ) VALUES (
            v_new_id, p_student_id, p_course_id, SYSDATE, reg_constants_pkg.c_status_active
        );

        p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id) ||
                     ' in ' || v_course_code || ' (' || v_semester || ')';
        v_enrolled_cnt := v_enrolled_cnt + 1;

        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id,
            p_course_id,
            p_message
        );
    END enroll_student;

    -- Purpose: Resolve course code to ID and delegate to ID version (R1-R4, R8)
    -- Params : p_student_id (IN), p_course_code (IN), p_message (OUT)
    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

        enroll_student(p_student_id, v_course_id, p_message);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected: COURSE NOT FOUND';
            v_rejected_cnt := v_rejected_cnt + 1;
            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                NULL,
                p_message || ' (' || p_course_code || ')'
            );
    END enroll_student;

    -- Purpose: Validate, round, and store score and letter grade (R5, R6, R8, R9)
    -- Params : p_enrollment_id (IN), p_score (IN), p_message (OUT)
    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2) IS
        v_student_id  enrollments.student_id%TYPE;
        v_course_id   enrollments.course_id%TYPE;
        v_rounded     NUMBER;
        v_grade       VARCHAR2(2);
    BEGIN
        BEGIN
            SELECT student_id, course_id
            INTO v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: ENROLLMENT NOT FOUND';
                v_scores_rejected_cnt := v_scores_rejected_cnt + 1;
                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    p_message || ' (ID ' || p_enrollment_id || ')'
                );
                RETURN;
        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            p_message := 'Rejected: SCORE OUT OF RANGE';
            v_scores_rejected_cnt := v_scores_rejected_cnt + 1;
            log_action(
                reg_constants_pkg.c_log_score_rejected,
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

        p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')';
        v_scores_saved_cnt := v_scores_saved_cnt + 1;

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            p_message
        );
    END record_score;

    -- Purpose: Recalculate student GPA from graded enrollments (R7, R8, R9)
    -- Params : p_student_id (IN), p_message (OUT), p_old_gpa (OUT), p_new_gpa (OUT)
    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_message    OUT VARCHAR2,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER) IS
        v_avg_score  NUMBER;
        v_graded_cnt NUMBER;
    BEGIN
        BEGIN
            SELECT gpa
            INTO p_old_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_old_gpa := NULL;
                p_new_gpa := NULL;
                p_message := 'Rejected: STUDENT NOT FOUND';
                RETURN;
        END;

        SELECT COUNT(score), AVG(score)
        INTO v_graded_cnt, v_avg_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        IF v_graded_cnt = 0 THEN
            p_new_gpa := p_old_gpa;
            p_message := 'No graded courses; GPA unchanged (' || TO_CHAR(NVL(p_old_gpa, 0), 'FM0.00') || ')';
            RETURN;
        END IF;

        p_new_gpa := LEAST(
            ROUND(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2),
            reg_constants_pkg.c_gpa_max
        );

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        p_message := 'GPA updated: ' || TO_CHAR(NVL(p_old_gpa, 0), 'FM0.00') ||
                     ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00');
        v_gpa_updated_cnt := v_gpa_updated_cnt + 1;

        log_action(
            reg_constants_pkg.c_log_gpa_update,
            p_student_id,
            NULL,
            p_message
        );
    END recalculate_gpa;

    -- Purpose: Display current session start timestamp and activity counters
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--- Registrar Session Summary ---');
        DBMS_OUTPUT.PUT_LINE('Session started : ' || TO_CHAR(v_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || v_enrolled_cnt);
        DBMS_OUTPUT.PUT_LINE('Rejected        : ' || v_rejected_cnt);
        DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || v_scores_saved_cnt);
        DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || v_scores_rejected_cnt);
        DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || v_gpa_updated_cnt);
    END print_session_summary;

    -- Purpose: Reset all session activity counters back to zero
    PROCEDURE reset_session IS
    BEGIN
        v_enrolled_cnt        := 0;
        v_rejected_cnt        := 0;
        v_scores_saved_cnt    := 0;
        v_scores_rejected_cnt := 0;
        v_gpa_updated_cnt     := 0;
    END reset_session;

BEGIN
    v_session_start := SYSTIMESTAMP;

    SELECT MAX(semester)
    INTO v_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || NVL(v_current_semester, 'Current Semester'));
END registrar_pkg;
/

-- Verification: Confirm package spec and body are VALID and test initialization
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

SET SERVEROUTPUT ON;
BEGIN
    registrar_pkg.print_session_summary;
    registrar_pkg.print_session_summary;
END;
/