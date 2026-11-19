-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : Storing the functions and procedures for registsrion
-- Public : enroll_student, record_score, reclaculate_gpa, print_session_sumary, reset_session
-- Author : MUGISHA INTWALI Prince | ID: 20253sen036
-- ===========================================

CREATE OR REPLACE PACKAGE registrar_pkg IS

    PROCEDURE enroll_student( p_student_id IN NUMBER, p_course_id  IN NUMBER, p_message    OUT VARCHAR2 );
    PROCEDURE enroll_student( p_student_id  IN NUMBER, p_course_code IN VARCHAR2, p_message     OUT VARCHAR2);
    PROCEDURE record_score( p_enrollment_id IN NUMBER, p_score   IN NUMBER, p_message  OUT VARCHAR2 );
    PROCEDURE recalculate_gpa( p_student_id IN NUMBER, p_old_gpa    OUT NUMBER,p_new_gpa    OUT NUMBER);
    PROCEDURE print_session_summary;
    PROCEDURE reset_session;

END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

    ------------------------------------------------------------------
    -- PRIVATE SESSION VARIABLES
    ------------------------------------------------------------------

    g_students_enrolled    PLS_INTEGER := 0;
    g_enrollments_rejected PLS_INTEGER := 0;
    g_scores_saved         PLS_INTEGER := 0;
    g_scores_rejected      PLS_INTEGER := 0;
    g_gpas_updated         PLS_INTEGER := 0;

    g_session_start        TIMESTAMP WITH TIME ZONE;
    g_current_semester     COURSES.SEMESTER%TYPE;


    ------------------------------------------------------------------
    -- PRIVATE PROCEDURE: LOG_ACTION
    -- Records registrar operations in REGISTRAR_LOG.
    ------------------------------------------------------------------

    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER DEFAULT NULL,
        p_details    IN VARCHAR2 DEFAULT NULL
    ) IS
    BEGIN

        INSERT INTO REGISTRAR_LOG (
            LOG_ID,
            ACTION,
            STUDENT_ID,
            COURSE_ID,
            DETAILS,
            LOGGED_BY,
            LOGGED_AT
        )
        VALUES (
            REGISTRAR_LOG_SEQ.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            p_details,
            USER,
            SYSDATE
        );

    END log_action;


    ------------------------------------------------------------------
    -- PRIVATE FUNCTION: CAN_ENROLL
    -- Checks whether a student is allowed to enroll in a course.
    ------------------------------------------------------------------

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS

        v_student_status STUDENTS.STATUS%TYPE;
        v_student_gpa    STUDENTS.GPA%TYPE;
        v_course_code    COURSES.COURSE_CODE%TYPE;
        v_count          NUMBER;

    BEGIN

        -- 1. Check whether the student exists.

        BEGIN

            SELECT STATUS, GPA
            INTO v_student_status, v_student_gpa
            FROM STUDENTS
            WHERE STUDENT_ID = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;


        -- 2. Check whether the student is active.

        IF v_student_status IS NULL
           OR v_student_status <> reg_constants_pkg.c_student_active
        THEN

            RETURN 'STUDENT NOT ACTIVE';

        END IF;


        -- 3. Check whether the course exists.

        BEGIN

            SELECT COURSE_CODE
            INTO v_course_code
            FROM COURSES
            WHERE COURSE_ID = p_course_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;


        -- 4. Check whether the student is already enrolled.

        SELECT COUNT(*)
        INTO v_count
        FROM ENROLLMENTS
        WHERE STUDENT_ID = p_student_id
          AND COURSE_ID = p_course_id
          AND STATUS = reg_constants_pkg.c_enrollment_active;

        IF v_count > 0 THEN

            RETURN 'ALREADY ENROLLED';

        END IF;


        -- 5. Check available seats.

        IF NVL(reg_util_pkg.seats_left(p_course_id), 0) <= 0 THEN

            RETURN 'COURSE FULL';

        END IF;


        -- 6. Check GPA requirement for 500-level courses.

        IF REGEXP_LIKE(v_course_code, '^[A-Za-z]*5[0-9]{2}$')
           AND NVL(v_student_gpa, 0) <
               reg_constants_pkg.c_min_gpa_500
        THEN

            RETURN 'GPA TOO LOW';

        END IF;


        RETURN 'OK';

    END can_enroll;


    ------------------------------------------------------------------
    -- 1. ENROLL STUDENT USING COURSE ID
    ------------------------------------------------------------------

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    ) IS

        v_result      VARCHAR2(100);
        v_student     VARCHAR2(120);
        v_course_code COURSES.COURSE_CODE%TYPE;

    BEGIN

        -- Validate enrollment.

        v_result := can_enroll(
            p_student_id,
            p_course_id
        );


        -- Reject enrollment if validation fails.

        IF v_result <> 'OK' THEN

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_result
            );

            p_message := 'Rejected: ' || v_result;

            g_enrollments_rejected :=
                g_enrollments_rejected + 1;

            RETURN;

        END IF;


        -- Retrieve course information.

        SELECT COURSE_CODE
        INTO v_course_code
        FROM COURSES
        WHERE COURSE_ID = p_course_id;


        -- Retrieve student name.

        v_student := reg_util_pkg.student_name(p_student_id);


        -- Create the enrollment.

        INSERT INTO ENROLLMENTS (
            ENROLLMENT_ID,
            STUDENT_ID,
            COURSE_ID,
            ENROLLMENT_DATE,
            SCORE,
            GRADE,
            STATUS
        )
        VALUES (
            ENROLLMENT_SEQ.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            NULL,
            NULL,
            reg_constants_pkg.c_enrollment_active
        );


        -- Record successful enrollment.

        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id,
            p_course_id,
            'Enrolled ' || v_student ||
            ' in ' || v_course_code ||
            ' (' || g_current_semester || ')'
        );


        -- Update session counter.

        g_students_enrolled := g_students_enrolled + 1;


        -- Return success message.

        p_message := 'Enrolled: ' || v_student ||
                     ' in ' || v_course_code ||
                     ' (' || g_current_semester || ')';

    END enroll_student;


    ------------------------------------------------------------------
    -- 2. ENROLL STUDENT USING COURSE CODE
    ------------------------------------------------------------------

    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS

        v_course_id COURSES.COURSE_ID%TYPE;

    BEGIN

        -- Find the course ID using its course code.

        BEGIN

            SELECT COURSE_ID
            INTO v_course_id
            FROM COURSES
            WHERE COURSE_CODE = p_course_code;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND: ' || p_course_code
                );

                p_message := 'Rejected: COURSE NOT FOUND';

                g_enrollments_rejected :=
                    g_enrollments_rejected + 1;

                RETURN;

        END;


        -- Delegate enrollment to the course-ID procedure.

        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    ------------------------------------------------------------------
    -- 3. RECORD STUDENT SCORE
    ------------------------------------------------------------------

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    ) IS

        v_student_id ENROLLMENTS.STUDENT_ID%TYPE;
        v_course_id  ENROLLMENTS.COURSE_ID%TYPE;
        v_old_score  ENROLLMENTS.SCORE%TYPE;
        v_new_score  ENROLLMENTS.SCORE%TYPE;
        v_grade      ENROLLMENTS.GRADE%TYPE;

        v_old_gpa NUMBER;
        v_new_gpa NUMBER;

    BEGIN

        -- Find the enrollment.

        BEGIN

            SELECT STUDENT_ID, COURSE_ID, SCORE
            INTO v_student_id, v_course_id, v_old_score
            FROM ENROLLMENTS
            WHERE ENROLLMENT_ID = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'ENROLLMENT NOT FOUND: ' || p_enrollment_id
                );

                p_message := 'Rejected: ENROLLMENT NOT FOUND';

                g_scores_rejected := g_scores_rejected + 1;

                RETURN;

        END;


        -- Validate score.

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max
        THEN

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'INVALID SCORE: ' ||
                NVL(TO_CHAR(p_score), 'NULL')
            );

            p_message := 'Rejected: SCORE MUST BE BETWEEN 0 AND 100';

            g_scores_rejected := g_scores_rejected + 1;

            RETURN;

        END IF;


        -- Round score to the nearest 0.5.

        v_new_score := reg_util_pkg.round_score(p_score);


        -- Calculate letter grade.

        v_grade := reg_util_pkg.letter_grade(v_new_score);


        -- Update enrollment score and grade.

        UPDATE ENROLLMENTS
        SET SCORE = v_new_score,
            GRADE = v_grade
        WHERE ENROLLMENT_ID = p_enrollment_id;


        -- Log successful score update.

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            'Score changed from ' ||
            NVL(TO_CHAR(v_old_score), 'NULL') ||
            ' to ' || TO_CHAR(v_new_score) ||
            ' (' || v_grade || ')'
        );


        -- Update session counter.

        g_scores_saved := g_scores_saved + 1;


        -- Recalculate student's GPA.

        recalculate_gpa(
            v_student_id,
            v_old_gpa,
            v_new_gpa
        );


        -- Return success message.

        p_message := 'Score saved: ' ||
                     TO_CHAR(
                         v_new_score,
                         'FM990D0',
                         'NLS_NUMERIC_CHARACTERS = ''.,'''
                     ) ||
                     ' (' || v_grade || ')';

    END record_score;


    ------------------------------------------------------------------
    -- 4. RECALCULATE STUDENT GPA
    ------------------------------------------------------------------

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS

        v_average_score NUMBER;
        v_graded_count  NUMBER;

    BEGIN

        -- Retrieve current GPA.

        BEGIN

            SELECT GPA
            INTO p_old_gpa
            FROM STUDENTS
            WHERE STUDENT_ID = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                p_old_gpa := NULL;
                p_new_gpa := NULL;

                RETURN;

        END;


        -- Calculate average of graded scores.

        SELECT COUNT(*), AVG(SCORE)
        INTO v_graded_count, v_average_score
        FROM ENROLLMENTS
        WHERE STUDENT_ID = p_student_id
          AND SCORE IS NOT NULL
          AND GRADE IS NOT NULL;


        -- Do not change GPA if no courses have been graded.

        IF v_graded_count = 0 THEN

            p_new_gpa := p_old_gpa;

            RETURN;

        END IF;


        -- GPA = average score / 25.
        -- Round to 2 decimal places and cap at 4.00.

        p_new_gpa := LEAST(
            ROUND(
                v_average_score /
                reg_constants_pkg.c_gpa_divisor,
                2
            ),
            reg_constants_pkg.c_gpa_max
        );


        -- Update and log only when GPA changes.

        IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN

            UPDATE STUDENTS
            SET GPA = p_new_gpa
            WHERE STUDENT_ID = p_student_id;


            -- Record GPA update.

            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'GPA changed from ' ||
                NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ' to ' || TO_CHAR(p_new_gpa)
            );


            -- Update GPA session counter.

            g_gpas_updated := g_gpas_updated + 1;

        END IF;

    END recalculate_gpa;


    ------------------------------------------------------------------
    -- 5. PRINT SESSION SUMMARY
    ------------------------------------------------------------------

    PROCEDURE print_session_summary IS

    BEGIN

        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('       REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('======================================');


        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(
                g_session_start,
                'YYYY-MM-DD HH24:MI:SS TZH:TZM'
            )
        );


        DBMS_OUTPUT.PUT_LINE(
            'Semester: ' || NVL(g_current_semester, 'Not set')
        );


        DBMS_OUTPUT.PUT_LINE('--------------------------------------');


        DBMS_OUTPUT.PUT_LINE(
            'Students enrolled: ' || g_students_enrolled
        );


        DBMS_OUTPUT.PUT_LINE(
            'Enrollments rejected: ' || g_enrollments_rejected
        );


        DBMS_OUTPUT.PUT_LINE(
            'Scores saved: ' || g_scores_saved
        );


        DBMS_OUTPUT.PUT_LINE(
            'Scores rejected: ' || g_scores_rejected
        );


        DBMS_OUTPUT.PUT_LINE(
            'GPAs updated: ' || g_gpas_updated
        );


        DBMS_OUTPUT.PUT_LINE('======================================');

    END print_session_summary;


    ------------------------------------------------------------------
    -- 6. RESET SESSION COUNTERS
    ------------------------------------------------------------------

    PROCEDURE reset_session IS

    BEGIN

        g_students_enrolled    := 0;
        g_enrollments_rejected := 0;
        g_scores_saved         := 0;
        g_scores_rejected      := 0;
        g_gpas_updated         := 0;


        DBMS_OUTPUT.PUT_LINE(
            'Registrar session counters have been reset.'
        );

    END reset_session;


    ------------------------------------------------------------------
    -- PACKAGE INITIALIZATION SECTION
    -- Runs once when the package is first loaded in a session.
    ------------------------------------------------------------------

BEGIN

    -- Record package session start time.

    g_session_start := SYSTIMESTAMP;


    -- Read a semester from COURSES.

    BEGIN

        SELECT SEMESTER
        INTO g_current_semester
        FROM COURSES
        WHERE SEMESTER IS NOT NULL
          AND ROWNUM = 1;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN

            g_current_semester := 'Not set';

    END;


    -- Display initialization message.

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || g_current_semester
    );

END registrar_pkg;
/