-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions),
--           record_score, recalculate_gpa,
--           print_session_summary, reset_session
-- Author  : Melissa | ID: 28478
-- ===========================================

SET SERVEROUTPUT ON

-- ── Specification ───────────────────────────────
CREATE OR REPLACE PACKAGE registrar_pkg AS

    -- Enroll by course_id (R1-R4, R8, R9)
    PROCEDURE enroll_student(
        p_student_id IN  students.student_id%TYPE,
        p_course_id  IN  courses.course_id%TYPE,
        p_message    OUT VARCHAR2
    );

    -- Enroll by course_code - overloaded version (R1-R4, R8, R9)
    PROCEDURE enroll_student(
        p_student_id  IN  students.student_id%TYPE,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    );

    -- Record and validate a score (R5, R6, R8, R9)
    PROCEDURE record_score(
        p_enrollment_id IN  enrollments.enrollment_id%TYPE,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    );

    -- Recalculate a student's GPA (R7, R8, R9)
    PROCEDURE recalculate_gpa(
        p_student_id IN  students.student_id%TYPE,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    -- Print session counters and start time
    PROCEDURE print_session_summary;

    -- Reset all session counters to zero
    PROCEDURE reset_session;

END registrar_pkg;
/


-- ── Body ────────────────────────────────────────
CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- Private session state variables
    v_session_start   TIMESTAMP;
    v_semester        VARCHAR2(100);
    v_enrolled        NUMBER := 0;
    v_rejected        NUMBER := 0;
    v_scores_saved    NUMBER := 0;
    v_scores_rejected NUMBER := 0;
    v_gpas_updated    NUMBER := 0;

    -- log_action (private): inserts one row into REGISTRAR_LOG (R8)
    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER   DEFAULT NULL,
        p_details    IN VARCHAR2 DEFAULT NULL
    ) AS
    BEGIN
        INSERT INTO registrar_log
            (log_id, action, student_id, course_id, details, logged_by, logged_at)
        VALUES
            (registrar_log_seq.NEXTVAL, p_action, p_student_id,
             p_course_id, p_details, USER, SYSDATE);
    END;

    -- enroll_student(id): enrolls student if all rules pass (R1-R4, R8, R9)
    PROCEDURE enroll_student(
        p_student_id IN  students.student_id%TYPE,
        p_course_id  IN  courses.course_id%TYPE,
        p_message    OUT VARCHAR2
    ) AS
        v_result      VARCHAR2(50);
        v_course_code courses.course_code%TYPE;
        v_crs_sem     courses.semester%TYPE;
    BEGIN
        v_result := reg_util_pkg.can_enroll(p_student_id, p_course_id);

        IF v_result = 'OK' THEN
            SELECT course_code, semester
              INTO v_course_code, v_crs_sem
              FROM courses WHERE course_id = p_course_id;

            INSERT INTO enrollments
                (enrollment_id, student_id, course_id,
                 enrollment_date, status, score, grade)
            VALUES
                (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
                 SYSDATE, reg_constants_pkg.c_enroll_status, NULL, NULL);

            log_action(reg_constants_pkg.c_log_enroll,
                p_student_id, p_course_id, 'Enrolled successfully');

            p_message := 'Enrolled: '
                || reg_util_pkg.student_name(p_student_id)
                || ' in ' || v_course_code
                || ' (' || NVL(v_crs_sem, v_semester) || ')';

            v_enrolled := v_enrolled + 1;
        ELSE
            log_action(reg_constants_pkg.c_log_enroll_rej,
                p_student_id, p_course_id, v_result);
            p_message := 'Rejected: ' || v_result;
            v_rejected := v_rejected + 1;
        END IF;
    END;

    -- enroll_student(code): resolves course_id then calls ID version (R1-R4, R8, R9)
    PROCEDURE enroll_student(
        p_student_id  IN  students.student_id%TYPE,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    ) AS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id INTO v_course_id
              FROM courses WHERE course_code = p_course_code;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_action(reg_constants_pkg.c_log_enroll_rej,
                    p_student_id, NULL, 'COURSE NOT FOUND: ' || p_course_code);
                p_message := 'Rejected: COURSE NOT FOUND';
                v_rejected := v_rejected + 1;
                RETURN;
        END;
        enroll_student(p_student_id, v_course_id, p_message);
    END;

    -- record_score: validates range, rounds, sets grade (R5, R6, R8, R9)
    PROCEDURE record_score(
        p_enrollment_id IN  enrollments.enrollment_id%TYPE,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    ) AS
        v_rounded   NUMBER;
        v_grade     VARCHAR2(2);
        v_old_score enrollments.score%TYPE;
        v_stu_id    students.student_id%TYPE;
        v_crs_id    courses.course_id%TYPE;
    BEGIN
        IF p_score < reg_constants_pkg.c_score_min
        OR p_score > reg_constants_pkg.c_score_max THEN
            log_action(reg_constants_pkg.c_log_score_rej, NULL, NULL,
                'Score ' || p_score || ' out of range for enrollment '
                || p_enrollment_id);
            p_message := 'Rejected, score unchanged';
            v_scores_rejected := v_scores_rejected + 1;
            RETURN;
        END IF;

        BEGIN
            SELECT score, student_id, course_id
              INTO v_old_score, v_stu_id, v_crs_id
              FROM enrollments WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_action(reg_constants_pkg.c_log_score_rej, NULL, NULL,
                    'Enrollment ' || p_enrollment_id || ' not found');
                p_message := 'Rejected, enrollment not found';
                v_scores_rejected := v_scores_rejected + 1;
                RETURN;
        END;

        v_rounded := reg_util_pkg.round_score(p_score);
        v_grade   := reg_util_pkg.letter_grade(v_rounded);

        UPDATE enrollments
           SET score = v_rounded, grade = v_grade
         WHERE enrollment_id = p_enrollment_id;

        IF SQL%ROWCOUNT = 0 THEN
            p_message := 'Rejected, enrollment not found';
            v_scores_rejected := v_scores_rejected + 1;
            RETURN;
        END IF;

        log_action(reg_constants_pkg.c_log_score, v_stu_id, v_crs_id,
            'Old: ' || NVL(TO_CHAR(v_old_score), 'NULL')
            || ', New: ' || v_rounded || ' (' || v_grade || ')');

        p_message := 'Score saved: ' || v_rounded || ' (' || v_grade || ')';
        v_scores_saved := v_scores_saved + 1;
    END;

    -- recalculate_gpa: avg/25 capped at 4.00, logs change (R7, R8, R9)
    PROCEDURE recalculate_gpa(
        p_student_id IN  students.student_id%TYPE,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) AS
        v_current_gpa students.gpa%TYPE;
        v_avg_score   NUMBER;
        v_new_gpa     NUMBER;
    BEGIN
        SELECT gpa INTO v_current_gpa
          FROM students WHERE student_id = p_student_id;

        v_avg_score := reg_util_pkg.student_average(p_student_id);
        p_old_gpa   := v_current_gpa;

        IF v_avg_score IS NULL THEN
            p_new_gpa := v_current_gpa;
            RETURN;
        END IF;

        v_new_gpa := ROUND(
            LEAST(v_avg_score / reg_constants_pkg.c_gpa_divisor,
                  reg_constants_pkg.c_gpa_max), 2);
        p_new_gpa := v_new_gpa;

        IF v_new_gpa <> NVL(v_current_gpa, -1) THEN
            UPDATE students SET gpa = v_new_gpa
             WHERE student_id = p_student_id;

            log_action(reg_constants_pkg.c_log_gpa_update,
                p_student_id, NULL,
                'Old: ' || NVL(TO_CHAR(v_current_gpa), 'NULL')
                || ', New: ' || v_new_gpa);

            v_gpas_updated := v_gpas_updated + 1;
        END IF;
    END;

    -- print_session_summary: prints all session counters and start time
    PROCEDURE print_session_summary AS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== Registrar Session Summary =====');
        DBMS_OUTPUT.PUT_LINE('Session started : '
            || TO_CHAR(v_session_start, 'DD-MON-YYYY HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Semester        : ' || NVL(v_semester, 'Unknown'));
        DBMS_OUTPUT.PUT_LINE('-------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Students enrolled   : ' || v_enrolled);
        DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || v_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved        : ' || v_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected     : ' || v_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPAs updated        : ' || v_gpas_updated);
        DBMS_OUTPUT.PUT_LINE('=====================================');
    END;

    -- reset_session: sets all counters back to zero
    PROCEDURE reset_session AS
    BEGIN
        v_enrolled        := 0;
        v_rejected        := 0;
        v_scores_saved    := 0;
        v_scores_rejected := 0;
        v_gpas_updated    := 0;
        v_session_start   := SYSTIMESTAMP;
        DBMS_OUTPUT.PUT_LINE('Session counters reset.');
    END;

-- Initialization: runs once per session on first reference
BEGIN
    v_session_start   := SYSTIMESTAMP;
    v_enrolled        := 0;
    v_rejected        := 0;
    v_scores_saved    := 0;
    v_scores_rejected := 0;
    v_gpas_updated    := 0;
    BEGIN
        SELECT MAX(semester) INTO v_semester FROM courses;
    EXCEPTION
        WHEN OTHERS THEN v_semester := 'Unknown';
    END;
    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || NVL(v_semester, 'Unknown'));
END registrar_pkg;
/

PROMPT === registrar_pkg status ===
SELECT object_name, object_type, status FROM user_objects
 WHERE object_name = 'REGISTRAR_PKG' ORDER BY object_type;

PROMPT === enroll_student test (by ID) ===
DECLARE v_msg VARCHAR2(200); BEGIN
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

PROMPT === enroll_student test (by course code) ===
DECLARE v_msg VARCHAR2(200); BEGIN
    registrar_pkg.enroll_student(1010, 'CS202', v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

PROMPT === enroll rejected: ALREADY ENROLLED ===
DECLARE v_msg VARCHAR2(200); BEGIN
    registrar_pkg.enroll_student(1001, 101, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

PROMPT === record_score test ===
DECLARE v_msg VARCHAR2(200); BEGIN
    registrar_pkg.record_score(76, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

PROMPT === recalculate_gpa test ===
DECLARE v_old NUMBER; v_new NUMBER; BEGIN
    registrar_pkg.recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old || ' -> New GPA: ' || v_new);
END;
/

PROMPT === print_session_summary ===
BEGIN registrar_pkg.print_session_summary; END;
/
