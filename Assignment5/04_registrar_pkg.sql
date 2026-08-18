NAMES:INEZA Hope
ID:20252SEN107

 PHASE 3: REGISTRAR_PKG

-- PACKAGE SPECIFICATION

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

-- PACKAGE BODY



CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

  
    v_session_start TIMESTAMP;
    v_current_semester COURSES.SEMESTER%TYPE;

    v_enrolled_count NUMBER := 0;
    v_enroll_rejected_count NUMBER := 0;
    v_scores_saved_count NUMBER := 0;
    v_scores_rejected_count NUMBER := 0;
    v_gpas_updated_count NUMBER := 0;


    PROCEDURE log_action(
        p_action IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_details IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO registrar_log (
            log_id, action, student_id, course_id,
            details, logged_by, logged_at
        )
        VALUES (
            registrar_log_seq.NEXTVAL, p_action,
            p_student_id, p_course_id, p_details,
            USER, SYSDATE
        );
    END log_action;


    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_status students.status%TYPE;
        v_gpa students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_count NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa
            INTO v_status, v_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF v_status <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        IF REGEXP_LIKE(v_course_code, '^[A-Za-z]+5')
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500
        THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;



    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_reason VARCHAR2(100);
        v_name VARCHAR2(150);
        v_code courses.course_code%TYPE;
    BEGIN
        v_reason := can_enroll(p_student_id, p_course_id);

        IF v_reason <> 'OK' THEN
            p_message := 'Rejected: ' || v_reason;
            v_enroll_rejected_count := v_enroll_rejected_count + 1;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id, p_course_id, v_reason
            );
            RETURN;
        END IF;

        INSERT INTO enrollments (
            enrollment_id, student_id, course_id,
            enrollment_date, grade, score, status
        )
        VALUES (
            enrollment_seq.NEXTVAL, p_student_id, p_course_id,
            SYSDATE, NULL, NULL,
            reg_constants_pkg.c_enrollment_active
        );

        v_name := reg_util_pkg.student_name(p_student_id);

        SELECT course_code
        INTO v_code
        FROM courses
        WHERE course_id = p_course_id;

        p_message := 'Enrolled: ' || v_name || ' in ' ||
                     v_code || ' (' || v_current_semester || ')';

        v_enrolled_count := v_enrolled_count + 1;

        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id, p_course_id, p_message
        );
    END enroll_student;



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
                p_message := 'Rejected: COURSE NOT FOUND';
                v_enroll_rejected_count := v_enroll_rejected_count + 1;

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id, NULL, 'COURSE NOT FOUND'
                );
                RETURN;
        END;

        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;


    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id enrollments.course_id%TYPE;
        v_old_score enrollments.score%TYPE;
        v_rounded_score NUMBER;
        v_grade VARCHAR2(2);
    BEGIN
        IF p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max
           OR p_score IS NULL
        THEN
            p_message := 'Rejected: INVALID SCORE';
            v_scores_rejected_count := v_scores_rejected_count + 1;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                NULL, NULL, 'Invalid score'
            );
            RETURN;
        END IF;

        BEGIN
            SELECT student_id, course_id, score
            INTO v_student_id, v_course_id, v_old_score
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: ENROLLMENT NOT FOUND';
                v_scores_rejected_count := v_scores_rejected_count + 1;

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL, NULL, 'Enrollment not found'
                );
                RETURN;
        END;

        v_rounded_score := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_rounded_score);

        UPDATE enrollments
        SET score = v_rounded_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        p_message := 'Score saved: ' || v_rounded_score ||
                     ' (' || v_grade || ')';

        v_scores_saved_count := v_scores_saved_count + 1;

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id, v_course_id,
            'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
            '; New score: ' || TO_CHAR(v_rounded_score)
        );
    END record_score;


    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    )
    IS
        v_average NUMBER;
    BEGIN
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        p_new_gpa := p_old_gpa;

        SELECT AVG(score)
        INTO v_average
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        IF v_average IS NOT NULL THEN
            p_new_gpa := LEAST(
                ROUND(v_average / reg_constants_pkg.c_gpa_divisor, 2),
                reg_constants_pkg.c_gpa_max
            );

            IF p_new_gpa <> NVL(p_old_gpa, 0) THEN
                UPDATE students
                SET gpa = p_new_gpa
                WHERE student_id = p_student_id;

                v_gpas_updated_count := v_gpas_updated_count + 1;

                log_action(
                    reg_constants_pkg.c_log_gpa_update,
                    p_student_id, NULL,
                    'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                    '; New GPA: ' || TO_CHAR(p_new_gpa)
                );
            END IF;
        END IF;
    END recalculate_gpa;



    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Session started: ' || v_session_start);
        DBMS_OUTPUT.PUT_LINE('Students enrolled: ' || v_enrolled_count);
        DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || v_enroll_rejected_count);
        DBMS_OUTPUT.PUT_LINE('Scores saved: ' || v_scores_saved_count);
        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || v_scores_rejected_count);
        DBMS_OUTPUT.PUT_LINE('GPAs updated: ' || v_gpas_updated_count);
    END print_session_summary;



    PROCEDURE reset_session IS
    BEGIN
        v_enrolled_count := 0;
        v_enroll_rejected_count := 0;
        v_scores_saved_count := 0;
        v_scores_rejected_count := 0;
        v_gpas_updated_count := 0;
    END reset_session;



BEGIN
    v_session_start := SYSTIMESTAMP;

    SELECT MIN(semester)
    INTO v_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || v_current_semester
    );
END registrar_pkg;
/




