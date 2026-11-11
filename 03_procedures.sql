
-- =========================================================
-- INSY 8311 - ASSIGNMENT 4
-- THE AUCA REGISTRAR MODULE
-- FILE: 03_procedures.sql
-- Author: Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

SET SERVEROUTPUT ON;

-- =========================================================
-- PROCEDURE: PR_LOG_ACTION
-- Purpose: Records registrar activities in REGISTRAR_LOG.
-- Parameters:
-- p_action IN, p_student_id IN,
-- p_course_id IN DEFAULT NULL, p_details IN DEFAULT NULL.
-- Rules: R8, R9.
-- Author: Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id, action, student_id, course_id,
        details, logged_by, logged_at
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
END;
/

-- =========================================================
-- PROCEDURE: PR_ROUND_SCORE
-- Purpose: Rounds a score to the nearest 0.5.
-- Parameter: p_score IN OUT NUMBER.
-- Rules: R5, R9.
-- Author: Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END;
/

-- =========================================================
-- PROCEDURE: PR_ENROLL_STUDENT
-- Purpose: Enrolls a student after checking eligibility.
-- Parameters: p_student_id IN, p_course_id IN,
-- p_message OUT.
-- Rules: R1, R2, R3, R4, R8, R9.
-- Author: Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_result VARCHAR2(100);
    v_student_name VARCHAR2(200);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN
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

        v_student_name := fn_student_name(p_student_id);

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code;

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            p_message
        );
    ELSE
        p_message := 'Rejected: ' || v_result;

        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            p_message
        );
    END IF;
END;
/

-- =========================================================
-- PROCEDURE: PR_RECORD_SCORE
-- Purpose: Validates, rounds and records an enrollment score.
-- Parameters: p_enrollment_id IN, p_score IN,
-- p_message OUT.
-- Rules: R5, R6, R8, R9.
-- Author: Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
    v_score NUMBER := p_score;
    v_grade enrollments.grade%TYPE;
BEGIN
    BEGIN
        SELECT student_id, course_id
        INTO v_student_id, v_course_id
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected: Enrollment not found';

            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment ' || p_enrollment_id ||
                ': ' || p_message
            );

            RETURN;
    END;

    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        p_message := 'Rejected: Score must be between 0 and 100';

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            p_message
        );

        RETURN;
    END IF;

    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
    SET score = v_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT > 0 THEN
        p_message := 'Score saved: ' || TO_CHAR(v_score) ||
                     ' (' || v_grade || ')';

        pr_log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            p_message
        );
    END IF;
END;
/

-- =========================================================
-- PROCEDURE: PR_RECALCULATE_GPA
-- Purpose: Recalculates a student's GPA from graded scores.
-- Parameters: p_student_id IN, p_old_gpa OUT,
-- p_new_gpa OUT.
-- Rules: R7, R8, R9.
-- Author: Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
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

    v_average := fn_student_average(p_student_id);

    IF v_average IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    p_new_gpa := ROUND(LEAST(v_average / 25, 4), 2);

    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN
        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'GPA changed from ' ||
            NVL(TO_CHAR(p_old_gpa), 'NULL') ||
            ' to ' || TO_CHAR(p_new_gpa)
        );
    END IF;
END;
/

-- =========================================================
-- PROCEDURE: PR_RECALCULATE_ALL_GPAS
-- Purpose: Recalculates GPAs for active students who meet
-- the minimum number of graded courses.
-- Parameters: p_min_graded IN DEFAULT 1,
-- p_changed OUT, p_unchanged OUT.
-- Rules: R7, R8, R9.
-- Author: Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    CURSOR c_students IS
        SELECT student_id
        FROM students
        WHERE status = 'Active'
        ORDER BY student_id;

    v_graded_count NUMBER;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR student_rec IN c_students LOOP
        SELECT COUNT(*)
        INTO v_graded_count
        FROM enrollments
        WHERE student_id = student_rec.student_id
          AND score IS NOT NULL;

        IF v_graded_count >= p_min_graded THEN
            pr_recalculate_gpa(
                student_rec.student_id,
                v_old_gpa,
                v_new_gpa
            );

            IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END;
/

-- =========================================================
-- PROCEDURE: PR_COURSE_REPORT
-- Purpose: Displays course enrollment statistics, remaining
-- seats, average scores and grade distribution.
-- Parameter: p_department IN DEFAULT NULL.
-- Rules: R3, R6, R9.
-- Author: Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id,
               course_code,
               course_name,
               instructor,
               department,
               max_students
        FROM courses
        WHERE p_department IS NULL
           OR UPPER(department) = UPPER(p_department)
        ORDER BY course_code;

    CURSOR c_enrollments (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = 'Active';

    v_course c_courses%ROWTYPE;

    v_seats_left NUMBER;
    v_total NUMBER;
    v_graded NUMBER;
    v_average NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    v_department_courses NUMBER := 0;
    v_department_enrollments NUMBER := 0;
    v_department_graded NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('          AUCA COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || NVL(p_department, 'ALL DEPARTMENTS')
    );
    DBMS_OUTPUT.PUT_LINE('==========================================');

    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_total := 0;
        v_graded := 0;
        v_average := NULL;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        v_seats_left := fn_seats_left(v_course.course_id);

        FOR e_rec IN c_enrollments(v_course.course_id) LOOP
            v_total := v_total + 1;

            IF e_rec.score IS NOT NULL THEN
                v_graded := v_graded + 1;

                CASE e_rec.grade
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                    ELSE NULL;
                END CASE;
            END IF;
        END LOOP;

        SELECT ROUND(AVG(score), 2)
        INTO v_average
        FROM enrollments
        WHERE course_id = v_course.course_id
          AND status = 'Active'
          AND score IS NOT NULL;

        v_department_courses := v_department_courses + 1;
        v_department_enrollments :=
            v_department_enrollments + v_total;
        v_department_graded :=
            v_department_graded + v_graded;

        DBMS_OUTPUT.PUT_LINE('------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_total);
        DBMS_OUTPUT.PUT_LINE('Maximum Students: ' ||
                             v_course.max_students);
        DBMS_OUTPUT.PUT_LINE('Seats Left: ' || v_seats_left);
        DBMS_OUTPUT.PUT_LINE('Graded Enrollments: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE(
            'Average Score: ' || NVL(TO_CHAR(v_average), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Grades: A=' || v_a ||
            ', B=' || v_b ||
            ', C=' || v_c ||
            ', D=' || v_d ||
            ', F=' || v_f
        );
    END LOOP;

    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTALS');
    DBMS_OUTPUT.PUT_LINE('Courses: ' || v_department_courses);
    DBMS_OUTPUT.PUT_LINE(
        'Active Enrollments: ' || v_department_enrollments
    );
    DBMS_OUTPUT.PUT_LINE(
        'Graded Enrollments: ' || v_department_graded
    );
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- =========================================================
-- END OF FILE 03_PROCEDURES.SQL
-- =========================================================
