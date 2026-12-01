
-- =====================================================
-- AUTHOR: GUSENGA arnold | ID: 29820
-- PHASE 4: REPORT PACKAGE
-- File: 05_report_pkg.sql
-- =====================================================

CREATE OR REPLACE PACKAGE report_pkg AS

    -- Calculate tuition for one student
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    -- Calculate tuition from total credits
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    -- Display the transcript of one student
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    -- Display course and enrollment information
    PROCEDURE course_report;

END report_pkg;
/

-- =====================================================
-- PACKAGE BODY
-- =====================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN p_credits *
               reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(150);

    BEGIN
        v_student_name :=
            reg_util_pkg.student_name(p_student_id);

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('====================================');

        FOR r IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade,
                   e.status
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' ||
                r.course_name || ' | Credits: ' ||
                r.credits || ' | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(r.grade, 'N/A') ||
                ' | Status: ' || r.status
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('====================================');

    END student_transcript;


    PROCEDURE course_report
    IS
        -- Explicit outer cursor
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   max_students
            FROM courses
            ORDER BY course_code;

        -- Parameterized inner cursor
        CURSOR c_enrollments(p_course_id NUMBER) IS
            SELECT COUNT(*) AS total_enrolled
            FROM enrollments
            WHERE course_id = p_course_id
              AND status =
                  reg_constants_pkg.c_enrollment_active;

        v_course c_courses%ROWTYPE;
        v_total_enrolled NUMBER;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('COURSE ENROLLMENT REPORT');
        DBMS_OUTPUT.PUT_LINE('====================================');

        OPEN c_courses;

        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            OPEN c_enrollments(v_course.course_id);
            FETCH c_enrollments INTO v_total_enrolled;
            CLOSE c_enrollments;

            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' | ' ||
                v_course.course_name ||
                ' | Enrolled: ' || v_total_enrolled ||
                ' | Maximum: ' || v_course.max_students
            );

        END LOOP;

        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE('====================================');

    END course_report;

END report_pkg;
/
