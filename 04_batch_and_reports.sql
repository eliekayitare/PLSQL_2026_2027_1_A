-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates a student's GPA for all students
-- Params : p_min_graded IN NUMBER DEFAULT 1, p_changed OUT NUMBER, p_unchanged OUT NUMBER
-- Rules : R7
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;

    -- Cursor selects Active students with enough graded courses
    CURSOR active_students IS
        SELECT S.STUDENT_ID
        FROM STUDENTS S
        WHERE S.STATUS = 'Active'
          AND (
              SELECT COUNT(*)
              FROM ENROLLMENTS E
              WHERE E.STUDENT_ID = S.STUDENT_ID
                AND E.SCORE IS NOT NULL
          ) >= p_min_graded;

BEGIN
    -- Initialize counters
    p_changed := 0;
    p_unchanged := 0;

    -- Process each eligible student
    FOR student_record IN active_students
    LOOP

        -- Recalculate the student's GPA
        pr_recalculate_gpa(
            p_student_id => student_record.STUDENT_ID,
            p_old_gpa    => v_old_gpa,
            p_new_gpa    => v_new_gpa
        );

        -- Determine whether the GPA changed
        IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;

    END LOOP;

END;
/


-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : preparing the course report
-- Params : p_department IN VARCHAR2 DEFAULT NULL
-- Rules : _
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Variables for course information
    v_course_id       COURSES.COURSE_ID%TYPE;
    v_course_code     COURSES.COURSE_CODE%TYPE;
    v_course_name     COURSES.COURSE_NAME%TYPE;
    v_instructor COURSES.INSTRUCTOR%TYPE;
    v_seats_left      NUMBER;

    -- Course-level statistics
    v_graded_count    NUMBER;
    v_score_total     NUMBER;
    v_average_score   NUMBER;

    v_a_count         NUMBER;
    v_b_count         NUMBER;
    v_c_count         NUMBER;
    v_d_count         NUMBER;
    v_f_count         NUMBER;

    -- Department-level totals
    v_total_courses   NUMBER := 0;
    v_total_graded    NUMBER := 0;
    v_total_score     NUMBER := 0;

    v_total_a         NUMBER := 0;
    v_total_b         NUMBER := 0;
    v_total_c         NUMBER := 0;
    v_total_d         NUMBER := 0;
    v_total_f         NUMBER := 0;

    -- Explicit outer cursor
    CURSOR course_cursor IS
    SELECT
        C.COURSE_ID,
        C.COURSE_CODE,
        C.COURSE_NAME,
        C.INSTRUCTOR
    FROM COURSES C
    WHERE p_department IS NULL
       OR C.DEPARTMENT = p_department
    ORDER BY C.COURSE_CODE;

    -- Parameterized inner cursor
    CURSOR enrollment_cursor (
        p_course_id NUMBER
    )
    IS
        SELECT SCORE
        FROM ENROLLMENTS
        WHERE COURSE_ID = p_course_id;

BEGIN
    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('          COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE('======================================');

    IF p_department IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('Department: ALL DEPARTMENTS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department: ' || p_department);
    END IF;

    -- Open the outer cursor
    OPEN course_cursor;

    LOOP
        -- Fetch one course
        FETCH course_cursor INTO
            v_course_id,
            v_course_code,
            v_course_name,
            v_instructor;

        -- Stop when no more courses exist
        EXIT WHEN course_cursor%NOTFOUND;

        -- Initialize statistics for each course
        v_graded_count := 0;
        v_score_total := 0;

        v_a_count := 0;
        v_b_count := 0;
        v_c_count := 0;
        v_d_count := 0;
        v_f_count := 0;

        -- Get available seats
        v_seats_left := fn_seats_left(v_course_id);

        -- Open the inner cursor through a cursor FOR loop
        FOR enrollment_record IN enrollment_cursor(v_course_id)
        LOOP

            IF enrollment_record.SCORE IS NOT NULL THEN

                v_graded_count := v_graded_count + 1;

                v_score_total :=
                    v_score_total + enrollment_record.SCORE;

                -- Grade distribution using CASE
                CASE fn_letter_grade(enrollment_record.SCORE)

                    WHEN 'A' THEN
                        v_a_count := v_a_count + 1;

                    WHEN 'B' THEN
                        v_b_count := v_b_count + 1;

                    WHEN 'C' THEN
                        v_c_count := v_c_count + 1;

                    WHEN 'D' THEN
                        v_d_count := v_d_count + 1;

                    WHEN 'F' THEN
                        v_f_count := v_f_count + 1;

                END CASE;

            END IF;

        END LOOP;

        -- Calculate average score
        IF v_graded_count > 0 THEN
            v_average_score :=
                ROUND(v_score_total / v_graded_count, 2);
        ELSE
            v_average_score := NULL;
        END IF;

        -- Display course information
        DBMS_OUTPUT.PUT_LINE('--------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code || ' - ' || v_course_name
        );

        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || v_seats_left);
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded_count);

        DBMS_OUTPUT.PUT_LINE(
            'Average score: ' ||
            NVL(TO_CHAR(v_average_score), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Grades: A=' || v_a_count ||
            ', B=' || v_b_count ||
            ', C=' || v_c_count ||
            ', D=' || v_d_count ||
            ', F=' || v_f_count
        );

        -- Update department totals
        v_total_courses := v_total_courses + 1;
        v_total_graded := v_total_graded + v_graded_count;
        v_total_score := v_total_score + v_score_total;

        v_total_a := v_total_a + v_a_count;
        v_total_b := v_total_b + v_b_count;
        v_total_c := v_total_c + v_c_count;
        v_total_d := v_total_d + v_d_count;
        v_total_f := v_total_f + v_f_count;

    END LOOP;

    -- Close the outer cursor
    CLOSE course_cursor;

    -- Print department totals
    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('          DEPARTMENT TOTAL');
    DBMS_OUTPUT.PUT_LINE('======================================');

    DBMS_OUTPUT.PUT_LINE('Total courses: ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE('Total graded: ' || v_total_graded);

    IF v_total_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Overall average: ' ||
            ROUND(v_total_score / v_total_graded, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Overall average: N/A');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Grade distribution: A=' || v_total_a ||
        ', B=' || v_total_b ||
        ', C=' || v_total_c ||
        ', D=' || v_total_d ||
        ', F=' || v_total_f
    );

    DBMS_OUTPUT.PUT_LINE('======================================');

END;
/