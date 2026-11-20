CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    ----------------------------------------------------------------
    -- PRIVATE SESSION VARIABLES (PHASE 3.4)
    ----------------------------------------------------------------
    g_enrolled_count        PLS_INTEGER := 0;
    g_rejected_count        PLS_INTEGER := 0;
    g_scores_saved_count    PLS_INTEGER := 0;
    g_scores_rejected_count PLS_INTEGER := 0;
    g_gpas_updated_count    PLS_INTEGER := 0;

    g_session_start     TIMESTAMP WITH TIME ZONE;
    g_current_semester  courses.semester%TYPE;


    ----------------------------------------------------------------
    -- PHASE 3.2: PRIVATE FUNCTION can_enroll
    -- Checks the six enrollment rules in the required order.
    ----------------------------------------------------------------
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_status      students.status%TYPE;
        v_gpa         students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_count       NUMBER;
    BEGIN
        -- Rule 1: Student must exist.
        BEGIN
            SELECT status, gpa
            INTO v_status, v_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- Rule 2: Student must be Active.
        IF NVL(v_status, 'INACTIVE') <>
           reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Rule 3: Course must exist.
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- Rule 4: Student cannot already be enrolled.
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- Rule 5: Course must have available seats.
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Rule 6: A 500-level course requires GPA of at least 3.0.
        IF SUBSTR(REGEXP_SUBSTR(v_course_code, '[0-9]+'), 1, 1) = '5'
           AND NVL(v_gpa, 0) <
               reg_constants_pkg.c_min_gpa_500_level
        THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;


    ----------------------------------------------------------------
    -- PHASE 3.2: PRIVATE PROCEDURE log_action
    -- Inserts one activity into REGISTRAR_LOG.
    ----------------------------------------------------------------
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


    ----------------------------------------------------------------
    -- PHASE 3.3: PUBLIC enroll_student (COURSE ID VERSION)
    ----------------------------------------------------------------
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_result      VARCHAR2(50);
        v_student_name VARCHAR2(200);
        v_course_code courses.course_code%TYPE;
    BEGIN
        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result = 'OK' THEN

            v_student_name :=
                reg_util_pkg.student_name(p_student_id);

            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id,
                enrollment_date,
                status,
                grade,
                score
            )
            VALUES (
                enrollment_seq.NEXTVAL,
                p_student_id,
                p_course_id,
                SYSDATE,
                reg_constants_pkg.c_enrollment_active,
                NULL,
                NULL
            );

            log_action(
                reg_constants_pkg.c_log_enroll,
                p_student_id,
                p_course_id,
                'Student enrolled successfully'
            );

            g_enrolled_count := g_enrolled_count + 1;

            p_message :=
                'Enrolled: ' || v_student_name ||
                ' in ' || v_course_code ||
                ' (' || g_current_semester || ')';

        ELSE

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_result
            );

            g_rejected_count := g_rejected_count + 1;

            p_message := 'Rejected: ' || v_result;

        END IF;
    END enroll_student;


    ----------------------------------------------------------------
    -- PHASE 3.3: PUBLIC enroll_student (COURSE CODE VERSION)
    -- Finds the ID, then delegates to the ID version.
    ----------------------------------------------------------------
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

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND'
                );

                g_rejected_count := g_rejected_count + 1;

                p_message := 'Rejected: COURSE NOT FOUND';
                RETURN;
        END;

        -- Reuse the ID version: enrollment logic exists only once.
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );
    END enroll_student;


    ----------------------------------------------------------------
    -- PHASE 3.3: PUBLIC record_score
    ----------------------------------------------------------------
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    )
    IS
        v_new_score  NUMBER;
        v_old_score  enrollments.score%TYPE;
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_grade      VARCHAR2(2);
    BEGIN
        -- Reject NULL scores and scores outside the permitted range.
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score
        THEN

            BEGIN
                SELECT student_id, course_id
                INTO v_student_id, v_course_id
                FROM enrollments
                WHERE enrollment_id = p_enrollment_id;

            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_student_id := NULL;
                    v_course_id := NULL;
            END;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL')
            );

            g_scores_rejected_count :=
                g_scores_rejected_count + 1;

            p_message := 'Rejected: score must be between 0 and 100';
            RETURN;
        END IF;

        -- Retrieve the existing enrollment.
        BEGIN
            SELECT score, student_id, course_id
            INTO v_old_score, v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'Enrollment not found: ' || p_enrollment_id
                );

                g_scores_rejected_count :=
                    g_scores_rejected_count + 1;

                p_message := 'Rejected: enrollment not found';
                RETURN;
        END;

        -- Round the score and calculate its letter grade.
        v_new_score := reg_util_pkg.round_score(p_score);

        v_grade := reg_util_pkg.letter_grade(v_new_score);

        -- Save the new score and grade.
        UPDATE enrollments
        SET score = v_new_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        IF SQL%ROWCOUNT > 0 THEN

            log_action(
                reg_constants_pkg.c_log_score,
                v_student_id,
                v_course_id,
                'Old score: ' ||
                NVL(TO_CHAR(v_old_score), 'NULL') ||
                ', New score: ' || TO_CHAR(v_new_score)
            );

            g_scores_saved_count :=
                g_scores_saved_count + 1;

            p_message :=
                'Score saved: ' || TO_CHAR(v_new_score) ||
                ' (' || v_grade || ')';

        ELSE

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'Enrollment not found'
            );

            g_scores_rejected_count :=
                g_scores_rejected_count + 1;

            p_message := 'Rejected: enrollment not found';

        END IF;
    END record_score;


    ----------------------------------------------------------------
    -- PHASE 3.3: PUBLIC recalculate_gpa
    ----------------------------------------------------------------
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    )
    IS
        v_average     NUMBER;
        v_current_gpa students.gpa%TYPE;
    BEGIN
        -- Get the student's current GPA.
        SELECT gpa
        INTO v_current_gpa
        FROM students
        WHERE student_id = p_student_id;

        p_old_gpa := v_current_gpa;

        -- Calculate the average of graded courses.
        SELECT ROUND(AVG(score), 2)
        INTO v_average
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        -- Do not update GPA if there are no graded courses.
        IF v_average IS NULL THEN
            p_new_gpa := v_current_gpa;
            RETURN;
        END IF;

        -- Calculate the new GPA using package constants.
        p_new_gpa := LEAST(
            reg_constants_pkg.c_max_gpa,
            ROUND(
                v_average / reg_constants_pkg.c_gpa_divisor,
                2
            )
        );

        -- Update and log only when the GPA changes.
        IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'Old GPA: ' ||
                NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ', New GPA: ' || TO_CHAR(p_new_gpa)
            );

            g_gpas_updated_count :=
                g_gpas_updated_count + 1;

        END IF;
    END recalculate_gpa;


    ----------------------------------------------------------------
    -- PHASE 3.4: PUBLIC print_session_summary
    ----------------------------------------------------------------
    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('       REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('====================================');

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(
                g_session_start,
                'YYYY-MM-DD HH24:MI:SS'
            )
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments accepted: ' || g_enrolled_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments rejected: ' || g_rejected_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores saved: ' || g_scores_saved_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores rejected: ' || g_scores_rejected_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPAs updated: ' || g_gpas_updated_count
        );

        DBMS_OUTPUT.PUT_LINE('====================================');
    END print_session_summary;


    ----------------------------------------------------------------
    -- PHASE 3.4: PUBLIC reset_session
    ----------------------------------------------------------------
    PROCEDURE reset_session
    IS
    BEGIN
        g_enrolled_count        := 0;
        g_rejected_count        := 0;
        g_scores_saved_count    := 0;
        g_scores_rejected_count := 0;
        g_gpas_updated_count    := 0;

        DBMS_OUTPUT.PUT_LINE('Session counters reset to zero.');
    END reset_session;


----------------------------------------------------------------
-- PHASE 3.4: PACKAGE INITIALIZATION SECTION
----------------------------------------------------------------
BEGIN
    g_session_start := SYSTIMESTAMP;

    SELECT MAX(semester)
    INTO g_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || g_current_semester
    );

END registrar_pkg;
/
--the testing of Successful enrollment
SELECT student_id, course_id, status
FROM enrollments
WHERE student_id = 1021
  AND course_id = 101;

SELECT action, student_id, course_id, details
FROM registrar_log
WHERE student_id = 1021
ORDER BY log_id DESC;

EXEC registrar_pkg.print_session_summary;
/
the test to test the rejectec enrollment
SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1021,
        p_course_id  => 101,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/
then 
EXEC registrar_pkg.print_session_summary;
--Test 3: GPA requirement
SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa,
    c.course_id,
    c.course_code,
    c.course_name,
    reg_util_pkg.seats_left(c.course_id) AS seats_left
FROM students s
CROSS JOIN courses c
WHERE s.status = 'Active'
  AND s.gpa < 3.0
  AND SUBSTR(REGEXP_SUBSTR(c.course_code, '[0-9]+'), 1, 1) = '5'
  AND NOT EXISTS (
      SELECT 1
      FROM enrollments e
      WHERE e.student_id = s.student_id
        AND e.course_id = c.course_id
  )
  AND reg_util_pkg.seats_left(c.course_id) > 0
FETCH FIRST 5 ROWS ONLY;

