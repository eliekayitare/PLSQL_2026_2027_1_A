-- PACKAGE : registrar_pkg
-- Purpose : Enrollment, scores, GPA and session statistics (R1-R9).
-- Public  : enroll_student (course ID/code), record_score, recalculate_gpa,
--           print_session_summary, reset_session.

CREATE OR REPLACE PACKAGE registrar_pkg IS
    PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2);
    PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2);
    PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2);
    PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER);
    PROCEDURE print_session_summary;
    PROCEDURE reset_session;
END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS
    g_session_started TIMESTAMP := SYSTIMESTAMP;
    g_semester VARCHAR2(40);
    g_students_enrolled PLS_INTEGER := 0;
    g_enrollments_rejected PLS_INTEGER := 0;
    g_scores_saved PLS_INTEGER := 0;
    g_scores_rejected PLS_INTEGER := 0;
    g_gpas_updated PLS_INTEGER := 0;

    -- PURPOSE: Return the first applicable enrollment rejection.
    -- PARAMS: p_student_id, p_course_id. RULES: R1-R4.
    FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2 IS
        v_status students.status%TYPE;
        v_gpa students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_count PLS_INTEGER;
        v_course_level NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
        EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
        END;
        IF v_status <> reg_constants_pkg.c_student_active OR v_status IS NULL THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;
        BEGIN
            SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
        EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
        END;
        SELECT COUNT(*) INTO v_count FROM enrollments
        WHERE student_id = p_student_id AND course_id = p_course_id;
        IF v_count > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN RETURN 'COURSE FULL'; END IF;
        v_course_level := TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));
        IF v_course_level >= reg_constants_pkg.c_500_level_min
           AND v_course_level < reg_constants_pkg.c_600_level_exclusive
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_gpa_500_min THEN
            RETURN 'GPA TOO LOW';
        END IF;
        RETURN 'OK';
    END can_enroll;

    -- PURPOSE: Write one registrar audit row. PARAMS: action, student, course, details. RULE: R8.
    PROCEDURE log_action(p_action IN VARCHAR2, p_student_id IN NUMBER,
                         p_course_id IN NUMBER, p_details IN VARCHAR2) IS
    BEGIN
        INSERT INTO registrar_log(log_id, action, student_id, course_id, details)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, SUBSTR(p_details, 1, 400));
    END log_action;

    -- PURPOSE: Apply enrollment logic for a course ID. PARAMS: student, course, result. RULES: R1-R4,R8,R9.
    PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2) IS
        v_reason VARCHAR2(40);
        v_first students.first_name%TYPE;
        v_last students.last_name%TYPE;
        v_code courses.course_code%TYPE;
    BEGIN
        v_reason := can_enroll(p_student_id, p_course_id);
        IF v_reason <> 'OK' THEN
            log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, p_course_id, v_reason);
            g_enrollments_rejected := g_enrollments_rejected + 1;
            p_message := 'Rejected: ' || v_reason;
            RETURN;
        END IF;
        SELECT first_name, last_name INTO v_first, v_last FROM students WHERE student_id = p_student_id;
        SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
        INSERT INTO enrollments(enrollment_id, student_id, course_id, enrollment_date, status, score, grade)
        VALUES(enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE,
               reg_constants_pkg.c_enrollment_active, NULL, NULL);
        log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id,
                   'Enrolled ' || v_first || ' ' || v_last || ' in ' || v_code);
        g_students_enrolled := g_students_enrolled + 1;
        p_message := 'Enrolled: ' || v_first || ' ' || v_last || ' in ' || v_code
                     || ' (' || NVL(g_semester, 'Unknown semester') || ')';
    END enroll_student;

    -- PURPOSE: Resolve a paper-form course code and delegate to the ID overload.
    -- PARAMS: student, course code, result. RULES: R1-R4,R8,R9.
    PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id INTO v_course_id FROM courses
            WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));
        EXCEPTION WHEN NO_DATA_FOUND THEN
            log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, NULL,
                       'COURSE NOT FOUND: ' || p_course_code);
            g_enrollments_rejected := g_enrollments_rejected + 1;
            p_message := 'Rejected: COURSE NOT FOUND';
            RETURN;
        END;
        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

    -- PURPOSE: Validate and save a rounded score. PARAMS: enrollment, score, result. RULES: R5,R6,R8,R9.
    PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2) IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id enrollments.course_id%TYPE;
        v_rounded NUMBER;
        v_old_score enrollments.score%TYPE;
        v_display VARCHAR2(30);
    BEGIN
        BEGIN
            SELECT student_id, course_id, score INTO v_student_id, v_course_id, v_old_score
            FROM enrollments WHERE enrollment_id = p_enrollment_id;
        EXCEPTION WHEN NO_DATA_FOUND THEN
            log_action(reg_constants_pkg.c_log_score_rejected, NULL, NULL,
                       'Enrollment not found: ' || p_enrollment_id);
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: enrollment not found';
            RETURN;
        END;
        IF p_score IS NULL OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            log_action(reg_constants_pkg.c_log_score_rejected, v_student_id, v_course_id,
                       'Score outside allowed range: ' || NVL(TO_CHAR(p_score), 'NULL'));
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: score must be between 0 and 100';
            RETURN;
        END IF;
        v_rounded := reg_util_pkg.round_score(p_score);
        UPDATE enrollments SET score = v_rounded, grade = reg_util_pkg.letter_grade(v_rounded)
        WHERE enrollment_id = p_enrollment_id;
        log_action(reg_constants_pkg.c_log_score, v_student_id, v_course_id,
                   'Score ' || NVL(TO_CHAR(v_old_score), 'NULL') || ' -> ' || TO_CHAR(v_rounded));
        g_scores_saved := g_scores_saved + 1;
        v_display := TO_CHAR(v_rounded, 'FM990.0');
        IF v_rounded = TRUNC(v_rounded) THEN v_display := TO_CHAR(v_rounded, 'FM990'); END IF;
        p_message := 'Score saved: ' || v_display || ' (' || reg_util_pkg.letter_grade(v_rounded) || ')';
    END record_score;

    -- PURPOSE: Recalculate GPA only when at least one score is graded.
    -- PARAMS: student ID, old GPA OUT, new GPA OUT. RULES: R7-R9.
    PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER) IS
        v_average NUMBER;
    BEGIN
        SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
        p_new_gpa := p_old_gpa;
        SELECT AVG(score) INTO v_average FROM enrollments
        WHERE student_id = p_student_id AND score IS NOT NULL;
        IF v_average IS NULL THEN RETURN; END IF;
        p_new_gpa := ROUND(LEAST(v_average / reg_constants_pkg.c_gpa_divisor,
                                 reg_constants_pkg.c_gpa_max), 2);
        IF NVL(p_old_gpa, -1) <> p_new_gpa THEN
            UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
            log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, NULL,
                       'GPA ' || NVL(TO_CHAR(p_old_gpa), 'NULL') || ' -> ' || TO_CHAR(p_new_gpa, 'FM990.00'));
            g_gpas_updated := g_gpas_updated + 1;
        END IF;
    EXCEPTION WHEN NO_DATA_FOUND THEN p_old_gpa := NULL; p_new_gpa := NULL;
    END recalculate_gpa;

    -- PURPOSE: Print session counters and package-session start time. PARAMS: none. RULES: session state.
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('Session started: ' || TO_CHAR(g_session_started, 'YYYY-MM-DD HH24:MI:SS.FF'));
        DBMS_OUTPUT.PUT_LINE('Enrolled ' || g_students_enrolled || ', Rejected ' || g_enrollments_rejected
          || ', Scores saved ' || g_scores_saved || ', Scores rejected ' || g_scores_rejected
          || ', GPA updates ' || g_gpas_updated);
    END print_session_summary;

    -- PURPOSE: Reset counters for this package session. PARAMS: none. RULES: session state.
    PROCEDURE reset_session IS
    BEGIN
        g_students_enrolled := 0; g_enrollments_rejected := 0;
        g_scores_saved := 0; g_scores_rejected := 0; g_gpas_updated := 0;
    END reset_session;

BEGIN
    BEGIN
        SELECT semester INTO g_semester FROM courses WHERE ROWNUM = 1;
    EXCEPTION WHEN NO_DATA_FOUND THEN g_semester := 'Unknown semester';
    END;
    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

SHOW ERRORS PACKAGE registrar_pkg
SHOW ERRORS PACKAGE BODY registrar_pkg

-- README Q2: initialization runs once per database session, on first package
-- reference. Later calls in that same session reuse the initialized state;
-- a new database session initializes again with fresh zeroed counters.
