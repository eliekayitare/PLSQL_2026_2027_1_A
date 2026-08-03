procedure1:

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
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
END;
/

2.CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/



CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN enrollments.student_id%TYPE,
    p_course_id  IN enrollments.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_result       VARCHAR2(50);
    v_student_name VARCHAR2(100);
    v_course_code  courses.course_code%TYPE;
BEGIN
    -- Check whether the student can enroll
    v_result := fn_can_enroll(p_student_id, p_course_id);

    -- Get student name
    v_student_name := fn_student_name(p_student_id);

    -- If enrollment is rejected
    IF v_result <> 'OK' THEN

        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_result
        );

        p_message := 'Rejected: ' || v_result;
        RETURN;
    END IF;

    -- Get course code
    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = p_course_id;

    -- Insert the enrollment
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
        'Active'
    );

    -- Log successful enrollment
    pr_log_action(
        'ENROLL',
        p_student_id,
        p_course_id,
        'Student enrolled successfully'
    );

    -- Return success message
    p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;

END;
/

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN enrollments.score%TYPE,
    p_message       OUT VARCHAR2
)
IS
    v_score      enrollments.score%TYPE;
    v_grade      enrollments.grade%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
BEGIN
    -- Find the enrollment
    BEGIN
        SELECT student_id, course_id
        INTO v_student_id, v_course_id
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment not found: ' || p_enrollment_id
            );

            p_message := 'Rejected: Enrollment not found';
            RETURN;
    END;

    -- Validate score
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Invalid score: ' || p_score
        );

        p_message := 'Rejected: Invalid score';
        RETURN;
    END IF;

    -- Round score
    v_score := p_score;
    pr_round_score(v_score);

    -- Calculate grade
    v_grade := fn_letter_grade(v_score);

    -- Update enrollment
    UPDATE enrollments
    SET score = v_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected: Enrollment not found';
        RETURN;
    END IF;

    -- Log successful score
    pr_log_action(
        'SCORE',
        v_student_id,
        v_course_id,
        'Score: ' || v_score || ', Grade: ' || v_grade
    );

    p_message := 'Score recorded: ' || v_score ||
                 ', Grade: ' || v_grade;

END;
/



CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN
    -- Get the student's current GPA
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    -- Initially keep the old GPA
    p_new_gpa := p_old_gpa;

    -- Calculate average of graded courses
    v_average := fn_student_average(p_student_id);

    -- Only recalculate if the student has graded courses
    IF v_average IS NOT NULL THEN

        -- Convert average score to GPA
        p_new_gpa := LEAST(4.00, ROUND(v_average / 25, 2));

        -- Update only if GPA has changed
        IF p_new_gpa <> p_old_gpa
           OR p_old_gpa IS NULL THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            -- Record GPA change
            pr_log_action(
                'GPA_UPDATE',
                p_student_id,
                NULL,
                'Old GPA: ' || p_old_gpa ||
                ', New GPA: ' || p_new_gpa
            );

        END IF;
    END IF;

END;
/