-- =====================================================
-- Project : Registrar Module 2.0 - Assignment 5
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Phase   : 3 - registrar_pkg
-- Author  : Alaa Balhusn
-- ID      : 28530
-- =====================================================
-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions),
--           record_score,
--           recalculate_gpa,
--           print_session_summary,
--           reset_session
-- Author  : Alaa Balhusn | ID: 28530
-- ===========================================

SET SERVEROUTPUT on;
CREATE OR REPLACE PACKAGE registrar_pkg AS

    -- -------------------------------------------
    -- Procedure : enroll_student (Version 1)
    -- Purpose   : Enroll a student using course ID.
    -- Parameters: p_student_id, p_course_id,
    --             p_message OUT.
    -- Rules     : R1, R2, R3, R4, R8, R9.
    -- -------------------------------------------
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    );


    -- -------------------------------------------
    -- Procedure : enroll_student (Version 2)
    -- Purpose   : Enroll a student using course code.
    -- Parameters: p_student_id, p_course_code,
    --             p_message OUT.
    -- Rules     : R1, R2, R3, R4, R8, R9.
    -- -------------------------------------------
    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    );


    -- -------------------------------------------
    -- Procedure : record_score
    -- Purpose   : Record or update an enrollment score.
    -- Parameters: p_enrollment_id, p_score,
    --             p_message OUT.
    -- Rules     : R5, R6, R7, R8, R9.
    -- -------------------------------------------
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    );


    -- -------------------------------------------
    -- Procedure : recalculate_gpa
    -- Purpose   : Recalculate a student's GPA.
    -- Parameters: p_student_id, p_old_gpa OUT,
    --             p_new_gpa OUT.
    -- Rules     : R7, R8, R9.
    -- -------------------------------------------
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );


    -- -------------------------------------------
    -- Procedure : print_session_summary
    -- Purpose   : Display current session counters.
    -- Parameters: None.
    -- Rules     : Session tracking requirements.
    -- -------------------------------------------
    PROCEDURE print_session_summary;


    -- -------------------------------------------
    -- Procedure : reset_session
    -- Purpose   : Reset all session counters to zero.
    -- Parameters: None.
    -- Rules     : Session tracking requirements.
    -- -------------------------------------------
    PROCEDURE reset_session;

END registrar_pkg;
/

-- =====================================================
-- PACKAGE BODY : registrar_pkg
-- Purpose : Implement private and public procedures
--           for enrollment, scores, GPA and sessions.
-- Author  : Alaa Balhusn | ID: 28530
-- =====================================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- ===========================================
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose : Check whether a student can enroll
    -- Parameters:
    --   p_student_id - Student identifier
    --   p_course_id  - Course identifier
    -- Returns : OK or the first failing rule
    -- Rules   : R1, R2, R3, R4
    -- ===========================================

    -- ===========================================
    -- PRIVATE SESSION VARIABLES
    -- Purpose : Track activities in the current session.
    -- ===========================================

    v_students_enrolled     NUMBER := 0;
    v_enrollments_rejected NUMBER := 0;
    v_scores_saved         NUMBER := 0;
    v_scores_rejected      NUMBER := 0;
    v_gpas_updated         NUMBER := 0;

    v_session_start TIMESTAMP;
    v_current_semester courses.semester%TYPE;

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_student_status students.status%TYPE;
        v_student_gpa    students.gpa%TYPE;
        v_course_code    courses.course_code%TYPE;
        v_existing       NUMBER;
        v_seats          NUMBER;
    BEGIN

        -- Check 1: Student must exist
        BEGIN
            SELECT status, gpa
            INTO v_student_status, v_student_gpa
            FROM students
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- Check 2: Student must be Active
        IF v_student_status IS NULL
   OR v_student_status <>
      reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Check 3: Course must exist
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- Check 4: Student cannot enroll twice
        SELECT COUNT(*)
        INTO v_existing
        FROM enrollments
        WHERE student_id = p_student_id
        AND course_id = p_course_id;

        IF v_existing > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- Check 5: Course must have available seats
        v_seats := reg_util_pkg.seats_left(p_course_id);

        IF v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Check 6: 500-level courses require GPA >= 3.0
        IF SUBSTR(v_course_code, 3, 1) = '5'
           AND NVL(v_student_gpa, 0) <
               reg_constants_pkg.c_min_gpa_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    -- ===========================================
    -- PRIVATE PROCEDURE: log_action
    -- Purpose : Record registrar actions in the log.
    -- Parameters:
    --   p_action     - Action name
    --   p_student_id - Student identifier
    --   p_course_id  - Course identifier
    --   p_details    - Additional information
    -- Rules   : R8, R9
    -- ===========================================

    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER DEFAULT NULL,
        p_details    IN VARCHAR2 DEFAULT NULL
    )
    IS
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

    -- ===========================================
    -- PROCEDURE: enroll_student (Version 1)
    -- Purpose : Enroll a student using course ID.
    -- Parameters: p_student_id, p_course_id,
    --             p_message OUT.
    -- Rules   : R1, R2, R3, R4, R8, R9.
    -- ===========================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_result       VARCHAR2(50);
        v_student_name VARCHAR2(200);
        v_course_code  courses.course_code%TYPE;
    BEGIN

        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result = 'OK' THEN

            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id,
                enrollment_date,
                status,
                score,
                grade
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

            v_student_name :=
                reg_util_pkg.student_name(p_student_id);

            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

            log_action(
                reg_constants_pkg.c_log_enroll,
                p_student_id,
                p_course_id,
                'Student successfully enrolled'
            );

            v_students_enrolled := v_students_enrolled + 1;

            p_message := 'Enrolled: ' || v_student_name ||
                         ' in ' || v_course_code ||
                         ' (' || v_current_semester || ')';

        ELSE

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_result
            );

            v_enrollments_rejected :=
                v_enrollments_rejected + 1;

            p_message := 'Rejected: ' || v_result;

        END IF;

    END enroll_student;


    -- ===========================================
    -- PROCEDURE: enroll_student (Version 2)
    -- Purpose : Enroll a student using course code.
    -- Parameters: p_student_id, p_course_code,
    --             p_message OUT.
    -- Rules   : R1, R2, R3, R4, R8, R9.
    -- ===========================================

    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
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

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND'
                );

                v_enrollments_rejected :=
                    v_enrollments_rejected + 1;

                p_message := 'Rejected: COURSE NOT FOUND';
                RETURN;
        END;

        -- Reuse Version 1 so enrollment logic exists only once
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;

    -- ===========================================
    -- PROCEDURE: record_score
    -- Purpose : Record and calculate a student's score.
    -- Parameters: p_enrollment_id, p_score,
    --             p_message OUT.
    -- Rules   : R5, R6, R8, R9.
    -- ===========================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    )
    IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_old_score  enrollments.score%TYPE;
        v_new_score  NUMBER;
        v_grade      enrollments.grade%TYPE;
    BEGIN

        -- Retrieve enrollment information
        BEGIN
            SELECT student_id, course_id, score
            INTO v_student_id, v_course_id, v_old_score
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

                v_scores_rejected := v_scores_rejected + 1;

                p_message := 'Rejected: Enrollment not found';
                RETURN;
        END;

        -- Validate score range (R5)
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL')
            );

            v_scores_rejected := v_scores_rejected + 1;

            p_message := 'Rejected: Score must be between ' ||
                         reg_constants_pkg.c_score_min ||
                         ' and ' ||
                         reg_constants_pkg.c_score_max;

            RETURN;
        END IF;

        -- Round score using utility function (R5)
        v_new_score := reg_util_pkg.round_score(p_score);

        -- Calculate letter grade using utility function (R6)
        v_grade := reg_util_pkg.letter_grade(v_new_score);

        -- Update enrollment
        UPDATE enrollments
        SET score = v_new_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        -- Record score change (R8)
        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            'Old score: ' ||
            NVL(TO_CHAR(v_old_score), 'NULL') ||
            ', New score: ' || TO_CHAR(v_new_score)
        );

        v_scores_saved := v_scores_saved + 1;

        p_message := 'Score saved: ' || TO_CHAR(v_new_score) ||
                     ' (' || v_grade || ')';

    END record_score;

    -- ===========================================
    -- PROCEDURE: recalculate_gpa
    -- Purpose : Recalculate and update student GPA.
    -- Parameters:
    --   p_student_id - Student identifier
    --   p_old_gpa    - Previous GPA (OUT)
    --   p_new_gpa    - Updated GPA (OUT)
    -- Rules   : R7, R8, R9.
    -- ===========================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    )
    IS
        v_average NUMBER;
    BEGIN

        -- Retrieve the student's current GPA
        BEGIN
            SELECT gpa
            INTO p_old_gpa
            FROM students
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_old_gpa := NULL;
                p_new_gpa := NULL;
                RETURN;
        END;

        -- Initially preserve the existing GPA
        p_new_gpa := p_old_gpa;

        -- Calculate average of graded scores only
        SELECT AVG(score)
        INTO v_average
        FROM enrollments
        WHERE student_id = p_student_id
        AND score IS NOT NULL;

        -- Recalculate only when graded courses exist (R7)
        IF v_average IS NOT NULL THEN

            p_new_gpa := LEAST(
                ROUND(
                    v_average /
                    reg_constants_pkg.c_gpa_divisor,
                    2
                ),
                reg_constants_pkg.c_gpa_max
            );

            -- Update only when GPA changes
            IF p_new_gpa <> p_old_gpa
               OR p_old_gpa IS NULL THEN

                UPDATE students
                SET gpa = p_new_gpa
                WHERE student_id = p_student_id;

                -- Record GPA change (R8)
                log_action(
                    reg_constants_pkg.c_log_gpa_update,
                    p_student_id,
                    NULL,
                    'Old GPA: ' ||
                    NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                    ', New GPA: ' || TO_CHAR(p_new_gpa)
                );

                v_gpas_updated := v_gpas_updated + 1;

            END IF;

        END IF;

    END recalculate_gpa;

    -- ===========================================
    -- PROCEDURE: print_session_summary
    -- Purpose : Display registrar session activities.
    -- Parameters: None.
    -- Rules   : Session tracking requirements.
    -- ===========================================

    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('================================');

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(v_session_start, 'DD-MON-YYYY HH24:MI:SS')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Students enrolled: ' || v_students_enrolled
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments rejected: ' || v_enrollments_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores saved: ' || v_scores_saved
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores rejected: ' || v_scores_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPAs updated: ' || v_gpas_updated
        );

        DBMS_OUTPUT.PUT_LINE('================================');

    END print_session_summary;

    -- ===========================================
    -- PROCEDURE: reset_session
    -- Purpose : Reset all session counters to zero.
    -- Parameters: None.
    -- Rules   : Session tracking requirements.
    -- ===========================================

    PROCEDURE reset_session
    IS
    BEGIN
        v_students_enrolled := 0;
        v_enrollments_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE(
            'Registrar session counters reset successfully.'
        );

    END reset_session;
-- Package initialization section
-- Runs automatically when the package is first loaded in a session.

BEGIN
    v_session_start := SYSTIMESTAMP;

    SELECT semester
    INTO v_current_semester
    FROM courses
    WHERE ROWNUM = 1;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || v_current_semester
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        v_current_semester := NULL;
        DBMS_OUTPUT.PUT_LINE(
            'registrar_pkg loaded (semester unavailable)'
        );

END registrar_pkg;
/
--==================================
--TESTING
--==================================

SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.print_session_summary;
END;
/

--=======================================================
--END OF PHASE 3
--=======================================================