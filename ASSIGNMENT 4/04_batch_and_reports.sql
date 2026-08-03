NAMES:INEZA Hope
ID:20252SEN107

1. CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    -- Loop through all Active students
    FOR rec IN (
        SELECT s.student_id,
               (SELECT COUNT(*)
                FROM enrollments e
                WHERE e.student_id = s.student_id
                  AND e.score IS NOT NULL) AS graded_count
        FROM students s
        WHERE s.status = 'Active'
    )
    LOOP
        -- Process students meeting the minimum graded courses
        IF rec.graded_count >= p_min_graded THEN

            pr_recalculate_gpa(
                rec.student_id,
                v_old_gpa,
                v_new_gpa
            );

            -- Count changed and unchanged GPAs
            IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;

        END IF;
    END LOOP;
END;
/

2.CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Outer cursor: retrieves courses.
    CURSOR c_courses IS
        SELECT course_id,
               course_code,
               course_name,
               instructor,
               department
        FROM courses
        WHERE p_department IS NULL
           OR UPPER(department) = UPPER(p_department)
        ORDER BY department, course_code;

    CURSOR c_enrollments (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT grade, score
        FROM enrollments
        WHERE course_id = p_course_id
          AND score IS NOT NULL;

    v_course c_courses%ROWTYPE;

    v_seats_left NUMBER;
    v_graded NUMBER;
    v_score_total NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    v_total_courses NUMBER := 0;
    v_total_graded NUMBER := 0;
    v_total_score NUMBER := 0;

    v_total_a NUMBER := 0;
    v_total_b NUMBER := 0;
    v_total_c NUMBER := 0;
    v_total_d NUMBER := 0;
    v_total_f NUMBER := 0;

BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('          COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE('========================================');

    IF p_department IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('Department: ALL DEPARTMENTS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department: ' || p_department);
    END IF;

    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        -- Reset counters for each course.
        v_graded := 0;
        v_score_total := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        v_seats_left := fn_seats_left(v_course.course_id);

        -- Process graded enrollments for this course.
        FOR rec IN c_enrollments(v_course.course_id)
        LOOP
            v_graded := v_graded + 1;
            v_score_total := v_score_total + rec.score;

            -- Count each letter grade using CASE.
            CASE rec.grade
                WHEN 'A' THEN v_a := v_a + 1;
                WHEN 'B' THEN v_b := v_b + 1;
                WHEN 'C' THEN v_c := v_c + 1;
                WHEN 'D' THEN v_d := v_d + 1;
                WHEN 'F' THEN v_f := v_f + 1;
                ELSE NULL;
            END CASE;
        END LOOP;

        -- Display course information.
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );

        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || v_seats_left);
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);

        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'Average score: ' ||
                ROUND(v_score_total / v_graded, 2)
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('Average score: N/A');
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Grades: A=' || v_a ||
            ', B=' || v_b ||
            ', C=' || v_c ||
            ', D=' || v_d ||
            ', F=' || v_f
        );

        -- Add this course to the department totals.
        v_total_courses := v_total_courses + 1;
        v_total_graded := v_total_graded + v_graded;
        v_total_score := v_total_score + v_score_total;

        v_total_a := v_total_a + v_a;
        v_total_b := v_total_b + v_b;
        v_total_c := v_total_c + v_c;
        v_total_d := v_total_d + v_d;
        v_total_f := v_total_f + v_f;

    END LOOP;

    CLOSE c_courses;

    -- Display final department total.
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('          DEPARTMENT TOTAL');
    DBMS_OUTPUT.PUT_LINE('========================================');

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
        'Total grades: A=' || v_total_a ||
        ', B=' || v_total_b ||
        ', C=' || v_total_c ||
        ', D=' || v_total_d ||
        ', F=' || v_total_f
    );

    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/