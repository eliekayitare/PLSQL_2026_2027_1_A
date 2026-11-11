--Phase 3: Batch Processing and Reports with Cursors

--================================================
--PROCEDURE: pr_recalculate_all_gpas
--Purpose  : Recalculates GPAs in batch for all active students with a minimum count of graded courses
--Params   : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER
--           p_unchanged  OUT NUMBER
--Rules    : R7, R8, R9
--Author   : Eric Kayihura  ID: 29719
--================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;

    -- Cursor over Active students having at least p_min_graded graded courses
    CURSOR c_students IS
        SELECT s.student_id
        FROM students s
        JOIN enrollments e ON s.student_id = e.student_id
        WHERE s.status = 'Active'
          AND e.score IS NOT NULL
        GROUP BY s.student_id
        HAVING COUNT(e.enrollment_id) >= p_min_graded;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR r_student IN c_students LOOP
        -- Recalculate individual student GPA
        pr_recalculate_gpa(
            p_student_id => r_student.student_id,
            p_old_gpa    => v_old_gpa,
            p_new_gpa    => v_new_gpa
        );

        -- Accumulate counts based on whether GPA value was modified
        IF v_old_gpa != v_new_gpa THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- Verification

SET SERVEROUTPUT ON;

DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- Call 1: Default parameter (p_min_graded = 1)
    pr_recalculate_all_gpas(
        p_changed   => v_changed,
        p_unchanged => v_unchanged
    );
    DBMS_OUTPUT.PUT_LINE('Default Call (>=1 graded course):');
    DBMS_OUTPUT.PUT_LINE('  Changed: ' || v_changed || ' | Unchanged: ' || v_unchanged);

    -- Call 2: Named notation with p_min_graded => 3
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed    => v_changed,
        p_unchanged  => v_unchanged
    );
    DBMS_OUTPUT.PUT_LINE('Named Call (>=3 graded courses):');
    DBMS_OUTPUT.PUT_LINE('  Changed: ' || v_changed || ' | Unchanged: ' || v_unchanged);
END;
/


/*
================================================
PROCEDURE: pr_course_report
Purpose  : Generates a detailed course enrollment and grade distribution report
Params   : p_department IN VARCHAR2 DEFAULT NULL
Rules    : R6, R9
Author   : Eric Kayihura  ID: 29719
================================================
*/
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Outer explicit cursor for courses (joined with departments table)
    CURSOR c_courses IS
        SELECT c.course_id,
               c.course_code,
               c.course_name,
               c.instructor,
               c.max_students,
               d.department_name AS department_name
        FROM courses c
        LEFT JOIN departments d ON c.department = d.department_name
        WHERE p_department IS NULL 
           OR UPPER(d.department_name) = UPPER(p_department)
        ORDER BY c.course_code;

    -- Inner parameterized cursor for enrollments of a specific course
    CURSOR c_enrollments (p_cid IN courses.course_id%TYPE) IS
        SELECT score,
               fn_letter_grade(score) AS letter_grade
        FROM enrollments
        WHERE course_id = p_cid;

    -- Record variable for fetching from the outer cursor
    v_course c_courses%ROWTYPE;

    -- Counters for individual course statistics
    v_seats_left   NUMBER;
    v_graded_count NUMBER;
    v_total_score  NUMBER;
    v_avg_score    NUMBER;
    v_count_a      NUMBER;
    v_count_b      NUMBER;
    v_count_c      NUMBER;
    v_count_d      NUMBER;
    v_count_f      NUMBER;

    -- Counters for department grand totals
    v_dept_courses NUMBER := 0;
    v_dept_graded  NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================================================================');
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || NVL(UPPER(p_department), 'ALL DEPARTMENTS'));
    DBMS_OUTPUT.PUT_LINE('================================================================================');

    -- Open outer cursor explicitly
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_dept_courses := v_dept_courses + 1;

        -- Calculate seats left using helper function
        v_seats_left := fn_seats_left(v_course.course_id);

        -- Reset inner course statistics
        v_graded_count := 0;
        v_total_score  := 0;
        v_count_a      := 0;
        v_count_b      := 0;
        v_count_c      := 0;
        v_count_d      := 0;
        v_count_f      := 0;

        -- Process inner cursor for course enrollments
        FOR r_enroll IN c_enrollments(v_course.course_id) LOOP
            IF r_enroll.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_total_score  := v_total_score + r_enroll.score;

                -- Grade distribution classification using CASE statement
                CASE r_enroll.letter_grade
                    WHEN 'A' THEN v_count_a := v_count_a + 1;
                    WHEN 'B' THEN v_count_b := v_count_b + 1;
                    WHEN 'C' THEN v_count_c := v_count_c + 1;
                    WHEN 'D' THEN v_count_d := v_count_d + 1;
                    WHEN 'F' THEN v_count_f := v_count_f + 1;
                    ELSE NULL;
                END CASE;
            END IF;
        END LOOP;

        v_dept_graded := v_dept_graded + v_graded_count;

        IF v_graded_count > 0 THEN
            v_avg_score := ROUND(v_total_score / v_graded_count, 1);
        ELSE
            v_avg_score := NULL;
        END IF;

        -- Output course details
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_code || ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('  Instructor  : ' || NVL(v_course.instructor, 'N/A'));
        DBMS_OUTPUT.PUT_LINE('  Seats Left  : ' || NVL(TO_CHAR(v_seats_left), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('  Graded      : ' || v_graded_count || ' | Avg Score: ' || NVL(TO_CHAR(v_avg_score, '990.0'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('  Grades      : A:' || v_count_a || ' | B:' || v_count_b || ' | C:' || v_count_c || ' | D:' || v_count_d || ' | F:' || v_count_f);
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
    END LOOP;

    -- Close outer cursor explicitly
    CLOSE c_courses;

    -- Output final department summary line
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT SUMMARY: Total Courses: ' || v_dept_courses || ' | Total Graded Enrollments: ' || v_dept_graded);
    DBMS_OUTPUT.PUT_LINE('================================================================================');
END pr_course_report;
/

--Verification

SET SERVEROUTPUT ON SIZE UNLIMITED;

BEGIN
    -- Call 1: Positional notation for 'Computer Science'
    DBMS_OUTPUT.PUT_LINE('>>> TEST 1: POSITIONAL NOTATION FOR COMPUTER SCIENCE <<<');
    pr_course_report('Computer Science');
    
    -- Call 2: Named notation for 'English'
    DBMS_OUTPUT.PUT_LINE('>>> TEST 2: NAMED NOTATION FOR ENGLISH <<<');
    pr_course_report(p_department => 'English');

    -- Call 3: Default parameter (all departments)
    DBMS_OUTPUT.PUT_LINE('>>> TEST 3: DEFAULT PARAMETER (ALL DEPARTMENTS) <<<');
    pr_course_report;
END;
/
