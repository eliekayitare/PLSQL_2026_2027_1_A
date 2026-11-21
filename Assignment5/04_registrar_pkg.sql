-- ============================================
--Phase3: registrar_pkg, Private Routines, State and Initialization 
-- PACKAGE: registrar_pkg
-- Purpose: Manage enrollment, scores and GPA
-- Rules: R1-R9
-- Author: Gashemeza James  |20252SEN062

-- ============================================
---3.1
CREATE OR REPLACE PACKAGE registrar_pkg AS
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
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

--===============Package body-===============
--============================================
----- PACKAGE BODY: registrar_pkg
-- Purpose: Manage enrollment, scores and GPA
-- Rules: R1-R9
-- Author: Gashemeza James  |20252SEN062

-- ============================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- =========================================
    -- PRIVATE SESSION VARIABLES
    -- These are only accessible inside this package.
    -- =========================================

    v_enrolled_count       NUMBER := 0;
    v_rejected_count       NUMBER := 0;
    v_scores_saved         NUMBER := 0;
    v_scores_rejected      NUMBER := 0;
    v_gpas_updated         NUMBER := 0;

    v_session_start        TIMESTAMP;
    v_current_semester     courses.semester%TYPE;


    -- =========================================
    -- PRIVATE FUNCTION: can_enroll
    -- Checks whether a student is allowed to enroll.
    -- Applies rules R1, R2, R3 and R4.
    -- =========================================

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_status       students.status%TYPE;
        v_gpa          students.gpa%TYPE;
        v_course_code  courses.course_code%TYPE;
        v_seats        NUMBER;
        v_count        NUMBER;
    BEGIN
        -- Check whether the student exists.
        BEGIN
            SELECT status, gpa
            INTO v_status, v_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- R1: Only Active students can enroll.
        IF v_status IS NULL
           OR v_status <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Check whether the course exists.
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- R2: A student cannot enroll twice in the same course.
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- R3: The course must have available seats.
        v_seats := reg_util_pkg.seats_left(p_course_id);

        IF v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- R4: 500-level courses require the minimum GPA.
        IF REGEXP_LIKE(v_course_code, '5[0-9]{2}$')
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;


    -- =========================================
    -- PRIVATE PROCEDURE: log_action
    -- Saves an action in REGISTRAR_LOG.
    -- Applies rule R8.
    -- =========================================

    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
    )
    IS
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


    -- =========================================
    -- PUBLIC PROCEDURE: enroll_student
    -- Version 1: Uses the course ID.
    -- Applies rules R1, R2, R3, R4 and R8.
    -- =========================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_result       VARCHAR2(100);
        v_student_name VARCHAR2(200);
        v_course_code  courses.course_code%TYPE;
        v_enrollment_id enrollments.enrollment_id%TYPE;
    BEGIN
        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result <> 'OK' THEN
            v_rejected_count := v_rejected_count + 1;

            p_message := 'Rejected: ' || v_result;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                p_message
            );

            RETURN;
        END IF;

        -- Get the student's name.
        v_student_name := reg_util_pkg.student_name(p_student_id);

        -- Get the course code.
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- Create the enrollment.
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            reg_constants_pkg.c_enrollment_active
        )
        RETURNING enrollment_id INTO v_enrollment_id;

        v_enrolled_count := v_enrolled_count + 1;

        p_message := 'Enrolled: ' || v_student_name
                     || ' in ' || v_course_code
                     || ' (' || v_current_semester || ')';

        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id,
            p_course_id,
            p_message
        );

    END enroll_student;


    -- =========================================
    -- PUBLIC PROCEDURE: enroll_student
    -- Version 2: Uses the course code.
    -- Finds the course ID, then calls version 1.
    -- =========================================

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
            WHERE course_code = p_course_code;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_rejected_count := v_rejected_count + 1;

                p_message := 'Rejected: COURSE NOT FOUND';

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    p_message
                );

                RETURN;
        END;

        -- Reuse the ID version so the enrollment rules
        -- are written in only one place.
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- PUBLIC PROCEDURE: record_score
    -- Saves a valid score and calculates its grade.
    -- Applies rules R5, R6 and R8.

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_score      NUMBER;
        v_grade      enrollments.grade%TYPE;
    BEGIN
        -- Find the enrollment.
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
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    p_message
                );

                RETURN;
        END;

        -- R5: Check that the score is within the allowed range.
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score THEN

            v_scores_rejected := v_scores_rejected + 1;

            p_message := 'Rejected: SCORE MUST BE BETWEEN '
                         || reg_constants_pkg.c_min_score
                         || ' AND '
                         || reg_constants_pkg.c_max_score;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                p_message
            );

            RETURN;
        END IF;

        -- Round the score to the nearest 0.5.
        v_score := reg_util_pkg.round_score(p_score);

        -- R6: Get the letter grade.
        v_grade := reg_util_pkg.letter_grade(v_score);

        -- Save the score and grade.
        UPDATE enrollments
        SET score = v_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        v_scores_saved := v_scores_saved + 1;

        p_message := 'Score saved: ' || v_score
                     || ' (' || v_grade || ')';

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            p_message
        );

    END record_score;


    
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- Calculates GPA using graded enrollments.
    --  rules :R7 and R8.


    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    )
    IS
        v_average_score NUMBER;
        v_graded_count  NUMBER;
    BEGIN
        -- Get the student's current GPA.
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        p_new_gpa := p_old_gpa;

        -- Count enrollments that have a score.
        SELECT COUNT(*), AVG(score)
        INTO v_graded_count, v_average_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        -- R7: Do not recalculate if there are no graded courses.
        IF v_graded_count = 0 THEN
            RETURN;
        END IF;

        -- GPA = average score / 25, rounded to 2 decimals.
        -- GPA must not more tham maximum GPA
        p_new_gpa := LEAST(
            ROUND(
                v_average_score / reg_constants_pkg.c_gpa_divisor,
                2
            ),
            reg_constants_pkg.c_max_gpa
        );

        -- Update and log only when the GPA changes.
        IF NVL(p_old_gpa, -1) <> p_new_gpa THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            v_gpas_updated := v_gpas_updated + 1;

            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'GPA changed from ' || NVL(TO_CHAR(p_old_gpa), 'NULL')
                || ' to ' || TO_CHAR(p_new_gpa)
            );

        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;


    -- =========================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- Displays the work done in this session.
    -- =========================================

    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========== SESSION SUMMARY ==========');
        DBMS_OUTPUT.PUT_LINE('Session started: ' || TO_CHAR(v_session_start));

        DBMS_OUTPUT.PUT_LINE('Students enrolled: ' || v_enrolled_count);
        DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || v_rejected_count);
        DBMS_OUTPUT.PUT_LINE('Scores saved: ' || v_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || v_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPAs updated: ' || v_gpas_updated);

        DBMS_OUTPUT.PUT_LINE('=====================================');
    END print_session_summary;


    -- =========================================
    -- PUBLIC PROCEDURE: reset_session
    -- Resets all session counters to zero.
    -- =========================================

    PROCEDURE reset_session
    IS
    BEGIN
        v_enrolled_count  := 0;
        v_rejected_count  := 0;
        v_scores_saved    := 0;
        v_scores_rejected := 0;
        v_gpas_updated    := 0;

        DBMS_OUTPUT.PUT_LINE('Session counters have been reset.');
    END reset_session;


    
    -- PACKAGE INITIALIZATION SECTION--=


BEGIN
    v_session_start := SYSTIMESTAMP;

    -- Read the semester used by the courses.
    SELECT MAX(semester)
    INTO v_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || NVL(v_current_semester, 'Unknown semester')
    );

END registrar_pkg;
/

