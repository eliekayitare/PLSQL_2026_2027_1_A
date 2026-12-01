-- ============================================================
-- FILE: 04_registrar_pkg.sql
-- PACKAGE: REGISTRAR_PKG
-- PURPOSE: Manage student enrollment, scores, GPA and logging
-- AUTHOR: GUSENGA arnold | ID: 29820
-- COURSE: INSY 8311
-- ASSIGNMENT: 5 - Registrar Module 2.0
--
-- BUSINESS RULES: R1, R2, R3, R4, R5, R6, R7, R8, R9
-- ============================================================


-- ============================================================
-- PART 1: PACKAGE SPECIFICATION
-- Public procedures available to users
-- ============================================================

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

-- ============================================================
-- PART 2: PACKAGE BODY
-- Private routines, counters and implementation
-- ============================================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- --------------------------------------------------------
    -- PRIVATE SESSION VARIABLES
    -- These variables are maintained for the current session.
    -- --------------------------------------------------------

    g_students_enrolled    NUMBER := 0;
    g_enrollments_rejected NUMBER := 0;
    g_scores_saved         NUMBER := 0;
    g_scores_rejected      NUMBER := 0;
    g_gpas_updated         NUMBER := 0;

    g_session_started TIMESTAMP WITH TIME ZONE;

    g_current_semester courses.semester%TYPE;


    -- ========================================================
    -- PRIVATE PROCEDURE: log_action
    -- Purpose: Insert an action into REGISTRAR_LOG.
    -- Parameters:
    --   p_action     IN VARCHAR2
    --   p_student_id IN students.student_id%TYPE
    --   p_course_id  IN courses.course_id%TYPE
    --   p_details    IN registrar_log.details%TYPE
    -- Returns: Nothing
    -- Rule: R8
    -- ========================================================

    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN students.student_id%TYPE,
        p_course_id  IN courses.course_id%TYPE,
        p_details    IN registrar_log.details%TYPE
    ) IS
    BEGIN

        INSERT INTO registrar_log (
            log_id,
            action,
            student_id,
            course_id,
            details
        )
        VALUES (
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            p_details
        );

    END log_action;


    -- ========================================================
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose: Check whether a student can enroll.
    -- Parameters:
    --   p_student_id IN NUMBER
    --   p_course_id  IN NUMBER
    -- Returns: VARCHAR2 ('OK' or rejection reason)
    -- Rules: R1, R2, R3, R4
    -- ========================================================

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    )
    RETURN VARCHAR2
    IS

        v_student_status students.status%TYPE;
        v_course_code    courses.course_code%TYPE;
        v_student_gpa    students.gpa%TYPE;
        v_seats_left     NUMBER;
        v_duplicate      NUMBER;

    BEGIN

        -- Check 1: Does the student exist?

        BEGIN

            SELECT status
            INTO v_student_status
            FROM students
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;


        -- Check 2: Is the student Active?

        IF v_student_status <> reg_constants_pkg.c_student_active
           OR v_student_status IS NULL THEN

            RETURN 'STUDENT NOT ACTIVE';

        END IF;


        -- Check 3: Does the course exist?

        BEGIN

            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;


        -- Check 4: Is the student already enrolled?

        SELECT COUNT(*)
        INTO v_duplicate
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id
          AND status = reg_constants_pkg.c_enrollment_active;

        IF v_duplicate > 0 THEN

            RETURN 'ALREADY ENROLLED';

        END IF;


        -- Check 5: Are there available seats?

        v_seats_left := reg_util_pkg.seats_left(p_course_id);

        IF v_seats_left <= 0 THEN

            RETURN 'COURSE FULL';

        END IF;


        -- Check 6: Does a 500-level course require a higher GPA?

        IF REGEXP_LIKE(v_course_code, '^[A-Za-z]+5') THEN

            SELECT gpa
            INTO v_student_gpa
            FROM students
            WHERE student_id = p_student_id;

            IF v_student_gpa IS NULL
               OR v_student_gpa < reg_constants_pkg.c_500_level_min_gpa THEN

                RETURN 'GPA TOO LOW';

            END IF;

        END IF;


        RETURN 'OK';

    END can_enroll;


    -- ========================================================
    -- PUBLIC PROCEDURE: enroll_student (COURSE ID VERSION)
    -- Purpose: Enroll a student using a course ID.
    -- Parameters:
    --   p_student_id IN NUMBER
    --   p_course_id  IN NUMBER
    --   p_message    OUT VARCHAR2
    -- Rules: R1, R2, R3, R4, R8, R9
    -- ========================================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS

        v_result       VARCHAR2(100);
        v_student_name VARCHAR2(150);
        v_course_code  courses.course_code%TYPE;
        v_log_course   courses.course_id%TYPE;

    BEGIN

        -- Check all enrollment rules.

        v_result := can_enroll(p_student_id, p_course_id);


        IF v_result <> 'OK' THEN

            g_enrollments_rejected := g_enrollments_rejected + 1;

            -- Do not log a nonexistent course ID.

            IF v_result = 'COURSE NOT FOUND' THEN
                v_log_course := NULL;
            ELSE
                v_log_course := p_course_id;
            END IF;

            log_action(
                'ENROLL_REJECTED',
                p_student_id,
                v_log_course,
                v_result
            );

            p_message := 'Rejected: ' || v_result;

            RETURN;

        END IF;


        -- Get the course code.

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;


        -- Get the student name using reg_util_pkg.

        v_student_name := reg_util_pkg.student_name(p_student_id);


        -- Insert the new enrollment.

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
            reg_constants_pkg.c_enrollment_active
        );


        -- Record the successful enrollment.

        log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled in course ' || v_course_code
        );


        -- Update the session counter.

        g_students_enrolled := g_students_enrolled + 1;


        p_message :=
            'Enrolled: ' || v_student_name ||
            ' in ' || v_course_code ||
            ' (' || NVL(g_current_semester, 'Unknown') || ')';

    END enroll_student;


    -- ========================================================
    -- PUBLIC PROCEDURE: enroll_student (COURSE CODE VERSION)
    -- Purpose: Enroll a student using a course code.
    -- Parameters:
    --   p_student_id IN NUMBER
    --   p_course_code IN VARCHAR2
    --   p_message OUT VARCHAR2
    -- Rules: R1, R2, R3, R4, R8, R9
    --
    -- This overloaded procedure finds the course ID and calls
    -- the course-ID version. Enrollment logic exists only once.
    -- ========================================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    )
    IS

        v_course_id courses.course_id%TYPE;

    BEGIN

        BEGIN

            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(course_code) = UPPER(p_course_code);

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                g_enrollments_rejected := g_enrollments_rejected + 1;

                log_action(
                    'ENROLL_REJECTED',
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND: ' || p_course_code
                );

                p_message := 'Rejected: COURSE NOT FOUND';

                RETURN;
        END;


        -- Call the course-ID version.

        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- ========================================================
    -- PUBLIC PROCEDURE: record_score
    -- Purpose: Save a student's score and letter grade.
    -- Parameters:
    --   p_enrollment_id IN NUMBER
    --   p_score         IN NUMBER
    --   p_message       OUT VARCHAR2
    -- Rules: R5, R6, R8, R9
    -- ========================================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    )
    IS

        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_score      enrollments.score%TYPE;
        v_grade      enrollments.grade%TYPE;

    BEGIN

        -- Check that the enrollment exists.

        BEGIN

            SELECT student_id, course_id
            INTO v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                g_scores_rejected := g_scores_rejected + 1;

                log_action(
                    'SCORE_REJECTED',
                    NULL,
                    NULL,
                    'Enrollment not found: ' || p_enrollment_id
                );

                p_message := 'Rejected: ENROLLMENT NOT FOUND';

                RETURN;
        END;


        -- Validate the score.

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN

            g_scores_rejected := g_scores_rejected + 1;

            log_action(
                'SCORE_REJECTED',
                v_student_id,
                v_course_id,
                'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL')
            );

            p_message := 'Rejected: SCORE MUST BE BETWEEN 0 AND 100';

            RETURN;

        END IF;


        -- Round the score to the nearest 0.5.

        v_score := reg_util_pkg.round_score(p_score);


        -- Calculate the letter grade.

        v_grade := reg_util_pkg.letter_grade(v_score);


        -- Save the score and grade.

        UPDATE enrollments
        SET score = v_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;


        -- Log the score change.

        log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            'Score saved: ' || v_score || ' (' || v_grade || ')'
        );


        -- Update the session counter.

        g_scores_saved := g_scores_saved + 1;


        p_message :=
            'Score saved: ' || v_score ||
            ' (' || v_grade || ')';

    END record_score;


    -- ========================================================
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- Purpose: Recalculate the student's GPA.
    -- Parameters:
    --   p_student_id IN NUMBER
    --   p_old_gpa OUT NUMBER
    --   p_new_gpa OUT NUMBER
    -- Rules: R7, R8, R9
    -- ========================================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    )
    IS

        v_average_score NUMBER;
        v_graded_count  NUMBER;

    BEGIN

        -- Get the student's current GPA.

        BEGIN

            SELECT gpa
            INTO p_old_gpa
            FROM students
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                p_old_gpa := NULL;
                p_new_gpa := NULL;

                DBMS_OUTPUT.PUT_LINE('Student not found.');

                RETURN;
        END;


        -- Calculate average score using graded enrollments.

        SELECT COUNT(score), AVG(score)
        INTO v_graded_count, v_average_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;


        -- Do not recalculate if there are no graded courses.

        IF v_graded_count = 0 THEN

            p_new_gpa := p_old_gpa;

            DBMS_OUTPUT.PUT_LINE(
                'GPA not changed: no graded courses.'
            );

            RETURN;

        END IF;


        -- Calculate the new GPA.

        p_new_gpa :=
            LEAST(
                ROUND(
                    v_average_score / reg_constants_pkg.c_gpa_divisor,
                    2
                ),
                reg_constants_pkg.c_gpa_max
            );


        -- Update GPA only if it has changed.

        IF NVL(p_old_gpa, -1) <> p_new_gpa THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;


            -- Log the GPA update.

            log_action(
                'GPA_UPDATE',
                p_student_id,
                NULL,
                'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ', New GPA: ' || TO_CHAR(p_new_gpa)
            );


            g_gpas_updated := g_gpas_updated + 1;

        END IF;


        DBMS_OUTPUT.PUT_LINE(
            'GPA recalculated: ' ||
            NVL(TO_CHAR(p_old_gpa), 'NULL') ||
            ' -> ' || TO_CHAR(p_new_gpa)
        );

    END recalculate_gpa;


    -- ========================================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- Purpose: Display the current session counters.
    -- Parameters: None
    -- Rules: R8, R9
    -- ========================================================

    PROCEDURE print_session_summary
    IS
    BEGIN

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('====================================');

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(g_session_started, 'DD-MON-YYYY HH24:MI:SS')
        );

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

        DBMS_OUTPUT.PUT_LINE('====================================');

    END print_session_summary;


    -- ========================================================
    -- PUBLIC PROCEDURE: reset_session
    -- Purpose: Reset all session counters to zero.
    -- Parameters: None
    -- Rules: R9
    -- ========================================================

    PROCEDURE reset_session
    IS
    BEGIN

        g_students_enrolled := 0;
        g_enrollments_rejected := 0;
        g_scores_saved := 0;
        g_scores_rejected := 0;
        g_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE(
            'Registrar session counters reset.'
        );

    END reset_session;


    -- ========================================================
    -- PACKAGE INITIALIZATION SECTION
    -- Runs automatically when the package is first referenced
    -- in a database session.
    -- ========================================================

BEGIN

    g_session_started := SYSTIMESTAMP;


    SELECT MAX(semester)
    INTO g_current_semester
    FROM courses;


    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' ||
        NVL(g_current_semester, 'Unknown')
    );

END registrar_pkg;
/