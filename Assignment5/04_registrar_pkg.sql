
-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : Handles enrollment, scores and GPA
--           and tracks the current session.
-- Public : enroll_student (2 versions),
--          record_score, recalculate_gpa,
--          print_session_summary, reset_session
-- Author : Mutangana Joseph | ID: 29061
-- ===========================================

CREATE OR REPLACE PACKAGE registrar_pkg AS

    -- Enrolls a student using course ID.
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    );

    -- Enrolls a student using course code.
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    );

    -- Records a student's score.
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    );

    -- Recalculates a student's GPA.
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    );

    -- Prints the current session summary.
    PROCEDURE print_session_summary;

    -- Resets the current session counters.
    PROCEDURE reset_session;

END registrar_pkg;
/


--Verify
SELECT
    object_name,
    object_type,
    status
FROM USER_OBJECTS
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;



-- ===========================================
-- PACKAGE BODY : registrar_pkg
-- Purpose : enrollment, scores, GPA and session management
-- Author : Mutangana Joseph | ID: 29061
-- ===========================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- ===========================================
    -- PRIVATE SESSION VARIABLES
    -- ===========================================

    v_students_enrolled NUMBER := 0;
    v_enrollments_rejected NUMBER := 0;
    v_scores_saved NUMBER := 0;
    v_scores_rejected NUMBER := 0;
    v_gpas_updated NUMBER := 0;

    v_session_start TIMESTAMP;
    v_current_semester COURSES.SEMESTER%TYPE;

    -- ===========================================
    -- PRIVATE PROCEDURE: log_action
    -- Purpose : Records an action in REGISTRAR_LOG
    -- Params : Action, student ID, course ID, details
    -- Rules : Uses existing log table and sequence
    -- ===========================================

    PROCEDURE log_action(
        p_action IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id IN NUMBER DEFAULT NULL,
        p_details IN VARCHAR2 DEFAULT NULL
    ) AS
    BEGIN
        INSERT INTO registrar_log(
            log_id,
            action,
            student_id,
            course_id,
            details
        )
        VALUES(
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            p_details
        );
    END log_action;


    -- ===========================================
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose : Checks whether a student can enroll
    -- Params : Student ID and course ID
    -- Returns : OK or the first failed validation rule
    -- Rules : R1, R2, R3 and R4
    -- ===========================================

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER
    ) RETURN VARCHAR2 AS

        v_status STUDENTS.STATUS%TYPE;
        v_course_code COURSES.COURSE_CODE%TYPE;
        v_gpa STUDENTS.GPA%TYPE;
        v_count NUMBER;

    BEGIN
        -- Check whether student exists
        BEGIN
            SELECT status, gpa
            INTO v_status, v_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- Check student status
        IF v_status <> reg_constants_pkg.c_student_status_active
           OR v_status IS NULL THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Check whether course exists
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
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id
          AND status = reg_constants_pkg.c_enrollment_status_active;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- Check available seats
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Check GPA for 500-level courses
        IF REGEXP_SUBSTR(v_course_code, '[0-9]+') BETWEEN '500' AND '599'
        AND (v_gpa IS NULL
                OR v_gpa < reg_constants_pkg.c_level_500_min_gpa) THEN

            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    -- ===========================================
    -- PROCEDURE: enroll_student (course ID)
    -- Purpose : Enrolls a student using course ID
    -- Params : Student ID, course ID, output message
    -- Rules : R1, R2, R3, R4, R8 and R9
    -- ===========================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    ) AS

        v_answer VARCHAR2(30);
        v_course_code COURSES.COURSE_CODE%TYPE;

    BEGIN
        v_answer := can_enroll(p_student_id, p_course_id);

        IF v_answer = 'OK' THEN

            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

            INSERT INTO enrollments(
                enrollment_id,
                student_id,
                course_id,
                enrollment_date,
                status
            )
            VALUES(
                enrollment_seq.NEXTVAL,
                p_student_id,
                p_course_id,
                SYSDATE,
                reg_constants_pkg.c_enrollment_status_active
            );

            p_message := 'Enrolled: '
                || reg_util_pkg.student_name(p_student_id)
                || ' in ' || v_course_code
                || ' for ' || v_current_semester;

            log_action(
                reg_constants_pkg.c_log_enroll,
                p_student_id,
                p_course_id,
                NULL
            );

            v_students_enrolled := v_students_enrolled + 1;

        ELSE

            p_message := 'Rejected: ' || v_answer;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_answer
            );

            v_enrollments_rejected := v_enrollments_rejected + 1;

        END IF;

    END enroll_student;


    -- ===========================================
    -- PROCEDURE: enroll_student (course code)
    -- Purpose : Enrolls a student using course code
    -- Params : Student ID, course code, output message
    -- Rules : R1, R2, R3, R4, R8 and R9
    -- ===========================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    ) AS

        v_course_id COURSES.COURSE_ID%TYPE;

    BEGIN
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE course_code = p_course_code;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                p_message := 'Rejected: COURSE NOT FOUND';

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND: ' || p_course_code
                );

                v_enrollments_rejected := v_enrollments_rejected + 1;

                RETURN;
        END;

        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- ===========================================
    -- PROCEDURE: record_score
    -- Purpose : Validates, rounds and saves a score
    -- Params : Enrollment ID, score, output message
    -- Rules : R5, R6, R8 and R9
    -- ===========================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    ) AS

        v_score NUMBER;
        v_grade VARCHAR2(2);
        v_student_id ENROLLMENTS.STUDENT_ID%TYPE;
        v_course_id ENROLLMENTS.COURSE_ID%TYPE;
        v_old_score ENROLLMENTS.SCORE%TYPE;

    BEGIN
        -- Check whether enrollment exists
        BEGIN
            SELECT student_id, course_id, score
            INTO v_student_id, v_course_id, v_old_score
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                p_message := 'Rejected: Enrollment not found';

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'Enrollment not found: ' || p_enrollment_id
                );

                v_scores_rejected := v_scores_rejected + 1;

                RETURN;
        END;

        -- Validate score
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN

            p_message := 'Rejected: Score must be between 0 and 100';

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'Invalid score: ' || p_score
            );

            v_scores_rejected := v_scores_rejected + 1;

        ELSE

            v_score := reg_util_pkg.round_score(p_score);
            v_grade := reg_util_pkg.letter_grade(v_score);

            UPDATE enrollments
            SET score = v_score,
                grade = v_grade
            WHERE enrollment_id = p_enrollment_id;

            p_message := 'Score saved: '
                || v_score || ' (' || v_grade || ')';

            log_action(
                reg_constants_pkg.c_log_score,
                v_student_id,
                v_course_id,
                'Old Score: '
                || NVL(TO_CHAR(v_old_score), 'NULL')
                || ', New Score: ' || v_score
            );

            v_scores_saved := v_scores_saved + 1;

        END IF;

    END record_score;


    -- ===========================================
    -- PROCEDURE: recalculate_gpa
    -- Purpose : Recalculates a student's GPA
    -- Params : Student ID, old GPA, new GPA
    -- Rules : R7, R8 and R9
    -- ===========================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    ) AS

        v_average NUMBER;

    BEGIN
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT AVG(score)
        INTO v_average
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        IF v_average IS NULL THEN

            p_new_gpa := p_old_gpa;

        ELSE

            p_new_gpa := LEAST(
                ROUND(
                    v_average / reg_constants_pkg.c_gpa_divisor,
                    2
                ),
                reg_constants_pkg.c_gpa_max
            );

            IF p_old_gpa IS NULL
               OR p_old_gpa <> p_new_gpa THEN

                UPDATE students
                SET gpa = p_new_gpa
                WHERE student_id = p_student_id;

                log_action(
                    reg_constants_pkg.c_log_gpa_update,
                    p_student_id,
                    NULL,
                    'Old GPA: '
                    || NVL(TO_CHAR(p_old_gpa), 'NULL')
                    || ', New GPA: ' || p_new_gpa
                );

                v_gpas_updated := v_gpas_updated + 1;

            END IF;

        END IF;

    END recalculate_gpa;


    -- ===========================================
    -- PROCEDURE: print_session_summary
    -- Purpose : Displays package session statistics
    -- Params : None
    -- Rules : Displays current session counters
    -- ===========================================

    PROCEDURE print_session_summary AS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('================================');

        DBMS_OUTPUT.PUT_LINE(
            'Session Started: ' || TO_CHAR(v_session_start)
        );

        DBMS_OUTPUT.PUT_LINE(
            'Students Enrolled: ' || v_students_enrolled
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments Rejected: ' || v_enrollments_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores Saved: ' || v_scores_saved
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores Rejected: ' || v_scores_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPAs Updated: ' || v_gpas_updated
        );

        DBMS_OUTPUT.PUT_LINE('================================');
    END print_session_summary;


    -- ===========================================
    -- PROCEDURE: reset_session
    -- Purpose : Resets all session counters
    -- Params : None
    -- Rules : Resets counters without changing database data
    -- ===========================================

    PROCEDURE reset_session AS
    BEGIN
        v_students_enrolled := 0;
        v_enrollments_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE('Registrar session counters reset.');
    END reset_session;


-- ===========================================
-- PACKAGE INITIALIZATION
-- Purpose : Sets session start time and current semester
-- Rules : Runs once when package is first referenced
-- ===========================================

BEGIN

    v_session_start := SYSTIMESTAMP;

    SELECT MAX(semester)
    INTO v_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || v_current_semester
    );

END registrar_pkg;
/
