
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
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    );

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;

END registrar_pkg;
/


CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- Private session counters
    v_enrolled          NUMBER := 0;
    v_rejected          NUMBER := 0;
    v_scores_saved      NUMBER := 0;
    v_scores_rejected   NUMBER := 0;
    v_gpas_updated      NUMBER := 0;

    v_session_start     TIMESTAMP := SYSTIMESTAMP;
    v_current_semester  VARCHAR2(50);

    ------------------------------------------------
    -- PRIVATE: Write an action to REGISTRAR_LOG
    ------------------------------------------------
    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO registrar_log (
            log_id,
            action,
            student_id,
            course_id,
            details,
            logged_by,
            logged_at
        )
        VALUES (
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            p_details,
            USER,
            SYSDATE
        );
    END log_action;


    ------------------------------------------------
    -- PRIVATE: Check enrollment eligibility
    ------------------------------------------------
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS

        v_student_status  students.status%TYPE;
        v_student_gpa     students.gpa%TYPE;
        v_course_code     courses.course_code%TYPE;
        v_seats_left      NUMBER;

    BEGIN
        -- Check student existence
        BEGIN
            SELECT status, gpa
            INTO v_student_status, v_student_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- Check student status
        IF NVL(v_student_status, 'UNKNOWN') <>
   reg_constants_pkg.c_student_active_status THEN
    RETURN 'STUDENT NOT ACTIVE';
END IF;

        -- Check course existence
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- Check duplicate enrollment
        DECLARE
            v_duplicate_count NUMBER;
        BEGIN
            SELECT COUNT(*)
            INTO v_duplicate_count
            FROM enrollments
            WHERE student_id = p_student_id
              AND course_id = p_course_id
              AND status = reg_constants_pkg.c_enrollment_active_status;

            IF v_duplicate_count > 0 THEN
                RETURN 'ALREADY ENROLLED';
            END IF;
        END;

        -- Check course capacity
        v_seats_left := reg_util_pkg.seats_left(p_course_id);

        IF NVL(v_seats_left, 0) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Check GPA requirement for 500-level courses
        IF SUBSTR(v_course_code, 3, 1) = '5'
           AND NVL(v_student_gpa, 0) <
               reg_constants_pkg.c_500_level_min_gpa
        THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    ------------------------------------------------
    -- PUBLIC: Enroll using course ID
    ------------------------------------------------
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    ) IS

        v_reason       VARCHAR2(100);
        v_student_name VARCHAR2(200);
        v_course_code  courses.course_code%TYPE;
        v_semester     courses.semester%TYPE;

    BEGIN
        v_reason := can_enroll(p_student_id, p_course_id);

        IF v_reason <> 'OK' THEN
            v_rejected := v_rejected + 1;

            p_message := 'Rejected: ' || v_reason;

            log_action(
                reg_constants_pkg.c_action_enroll_rejected,
                p_student_id,
                p_course_id,
                p_message
            );

            RETURN;
        END IF;

        SELECT course_code, semester
        INTO v_course_code, v_semester
        FROM courses
        WHERE course_id = p_course_id;

        v_student_name := reg_util_pkg.student_name(p_student_id);

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            grade,
            score,
            status
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            NULL,
            NULL,
            reg_constants_pkg.c_enrollment_active_status
        );

        v_enrolled := v_enrolled + 1;

        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code ||
                     ' (' || v_semester || ')';

        log_action(
            reg_constants_pkg.c_action_enroll,
            p_student_id,
            p_course_id,
            p_message
        );

    END enroll_student;


    ------------------------------------------------
    -- PUBLIC: Enroll using course code
    -- Calls the course ID overload
    ------------------------------------------------
    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS

        v_course_id courses.course_id%TYPE;

    BEGIN
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(course_code) = UPPER(p_course_code);

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_course_id := NULL;
        END;

        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    ------------------------------------------------
    -- PUBLIC: Record and validate a score
    ------------------------------------------------
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    ) IS

        v_student_id   enrollments.student_id%TYPE;
        v_course_id    enrollments.course_id%TYPE;
        v_rounded_score NUMBER;
        v_grade         VARCHAR2(2);

    BEGIN
        BEGIN
            SELECT student_id, course_id
            INTO v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_scores_rejected := v_scores_rejected + 1;
                p_message := 'Rejected: ENROLLMENT NOT FOUND';

                log_action(
                    reg_constants_pkg.c_action_score_rejected,
                    NULL,
                    NULL,
                    p_message
                );

                RETURN;
        END;

        -- Validate score range
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score
        THEN
            v_scores_rejected := v_scores_rejected + 1;

            p_message := 'Rejected: INVALID SCORE';

            log_action(
                reg_constants_pkg.c_action_score_rejected,
                v_student_id,
                v_course_id,
                p_message
            );

            RETURN;
        END IF;

        -- Round score and determine letter grade
        v_rounded_score := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_rounded_score);

        UPDATE enrollments
        SET score = v_rounded_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        v_scores_saved := v_scores_saved + 1;

        p_message := 'Score saved: ' ||
                     TO_CHAR(v_rounded_score) ||
                     ' (' || v_grade || ')';

        log_action(
            reg_constants_pkg.c_action_score,
            v_student_id,
            v_course_id,
            p_message
        );

    END record_score;


    ------------------------------------------------
    -- PUBLIC: Recalculate a student's GPA
    ------------------------------------------------
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS

        v_average_score NUMBER;
        v_graded_count  NUMBER;

    BEGIN
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT COUNT(score), AVG(score)
        INTO v_graded_count, v_average_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        p_new_gpa := p_old_gpa;

        IF v_graded_count > 0 THEN

            p_new_gpa := LEAST(
                ROUND(
                    v_average_score /
                    reg_constants_pkg.c_gpa_divisor,
                    2
                ),
                reg_constants_pkg.c_max_gpa
            );

            IF p_new_gpa <> p_old_gpa THEN

                UPDATE students
                SET gpa = p_new_gpa
                WHERE student_id = p_student_id;

                v_gpas_updated := v_gpas_updated + 1;

                log_action(
                    reg_constants_pkg.c_action_gpa_update,
                    p_student_id,
                    NULL,
                    'GPA changed from ' || p_old_gpa ||
                    ' to ' || p_new_gpa
                );

            END IF;
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;

    END recalculate_gpa;


    ------------------------------------------------
    -- PUBLIC: Print session counters
    ------------------------------------------------
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('================================');

        DBMS_OUTPUT.PUT_LINE('Current semester: ' ||
                             v_current_semester);

        DBMS_OUTPUT.PUT_LINE('Enrolled: ' ||
                             v_enrolled);

        DBMS_OUTPUT.PUT_LINE('Rejected: ' ||
                             v_rejected);

        DBMS_OUTPUT.PUT_LINE('Scores saved: ' ||
                             v_scores_saved);

        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' ||
                             v_scores_rejected);

        DBMS_OUTPUT.PUT_LINE('GPAs updated: ' ||
                             v_gpas_updated);

        DBMS_OUTPUT.PUT_LINE('Session started: ' ||
                             TO_CHAR(v_session_start,
                                     'DD-MON-YYYY HH24:MI:SS'));

        DBMS_OUTPUT.PUT_LINE('================================');
    END print_session_summary;


    ------------------------------------------------
    -- PUBLIC: Reset session counters
    ------------------------------------------------
    PROCEDURE reset_session IS
    BEGIN
        v_enrolled := 0;
        v_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        v_session_start := SYSTIMESTAMP;

        DBMS_OUTPUT.PUT_LINE(
            'Registrar session counters reset.'
        );
    END reset_session;


BEGIN
    -- Package initialization
    SELECT MAX(semester)
    INTO v_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || v_current_semester
    );

END registrar_pkg;
/
