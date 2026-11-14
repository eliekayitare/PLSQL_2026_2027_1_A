-- INSY 8311 - Assignment 4: batch processing and course report
-- The examples at the bottom call each procedure so the output can be reviewed.
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculates qualifying Active students' GPAs.
-- Params  : p_min_graded IN NUMBER DEFAULT 1,
--           p_changed OUT NUMBER, p_unchanged OUT NUMBER
-- Returns : Counts through OUT parameters
-- Rules   : R7, R8, R9.
-- Author  : Cadeau Fabrice Kelly | ID: 20252SEN042
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
    v_graded PLS_INTEGER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;
    -- Process only Active students, one row at a time.
    FOR s IN (SELECT student_id FROM students WHERE status = 'Active' ORDER BY student_id) LOOP
        SELECT COUNT(*) INTO v_graded
        FROM enrollments
        WHERE student_id = s.student_id AND score IS NOT NULL;
        -- Students below the requested count are skipped, not counted as unchanged.
        IF v_graded >= p_min_graded THEN
            pr_recalculate_gpa(s.student_id, v_old_gpa, v_new_gpa);
            IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Prints course capacity, grading and department totals.
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Returns : Report through DBMS_OUTPUT
-- Rules   : R3 capacity uses fn_seats_left; R6 grade bins; no DML or transaction control (R9).
-- Author  : Cadeau Fabrice Kelly | ID: 20252SEN042
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, department
        FROM courses
        WHERE p_department IS NULL OR department = p_department
        ORDER BY department, course_code;

    -- This cursor is reopened for each course selected by c_courses.
    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id
        ORDER BY enrollment_id;

    v_course c_courses%ROWTYPE;
    v_graded PLS_INTEGER;
    v_sum NUMBER;
    v_a PLS_INTEGER;
    v_b PLS_INTEGER;
    v_c PLS_INTEGER;
    v_d PLS_INTEGER;
    v_f PLS_INTEGER;
    v_dept VARCHAR2(100);
    v_have_dept BOOLEAN := FALSE;
    v_dept_courses PLS_INTEGER := 0;
    v_dept_graded PLS_INTEGER := 0;
    v_dept_sum NUMBER := 0;
BEGIN
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        IF NOT v_have_dept OR NVL(v_dept, '<NULL>') <> NVL(v_course.department, '<NULL>') THEN
            IF v_have_dept THEN
                DBMS_OUTPUT.PUT_LINE('Department total: ' || v_dept
                    || ' | Courses: ' || v_dept_courses
                    || ' | Graded: ' || v_dept_graded
                    || ' | Average: ' || CASE WHEN v_dept_graded = 0 THEN 'N/A'
                         ELSE TO_CHAR(ROUND(v_dept_sum / v_dept_graded, 2), 'FM990.00') END);
            END IF;
            v_dept := v_course.department;
            v_have_dept := TRUE;
            v_dept_courses := 0;
            v_dept_graded := 0;
            v_dept_sum := 0;
        END IF;

        v_graded := 0; v_sum := 0; v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
        -- Count and classify only enrollments that have a score.
        FOR e IN c_enrollments(v_course.course_id) LOOP
            IF e.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum := v_sum + e.score;
                -- Use the shared grade function so the report follows R6.
                CASE fn_letter_grade(e.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('=== ' || v_course.course_code || ' - ' || v_course.course_name || ' ===');
        DBMS_OUTPUT.PUT_LINE('Department: ' || v_course.department || ' | Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || fn_seats_left(v_course.course_id)
            || ' | Graded: ' || v_graded
            || ' | Average score: ' || CASE WHEN v_graded = 0 THEN 'N/A'
                 ELSE TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00') END);
        DBMS_OUTPUT.PUT_LINE('Grade distribution: A=' || v_a || ', B=' || v_b
            || ', C=' || v_c || ', D=' || v_d || ', F=' || v_f);
        v_dept_courses := v_dept_courses + 1;
        v_dept_graded := v_dept_graded + v_graded;
        v_dept_sum := v_dept_sum + v_sum;
    END LOOP;
    CLOSE c_courses;

    IF v_have_dept THEN
        DBMS_OUTPUT.PUT_LINE('Department total: ' || v_dept
            || ' | Courses: ' || v_dept_courses
            || ' | Graded: ' || v_dept_graded
            || ' | Average: ' || CASE WHEN v_dept_graded = 0 THEN 'N/A'
                 ELSE TO_CHAR(ROUND(v_dept_sum / v_dept_graded, 2), 'FM990.00') END);
    ELSE
        DBMS_OUTPUT.PUT_LINE('No courses found for the requested department.');
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN CLOSE c_courses; END IF;
        RAISE;
END pr_course_report;
/

SHOW ERRORS PROCEDURE pr_recalculate_all_gpas
SHOW ERRORS PROCEDURE pr_course_report

PROMPT === Batch GPA run (default minimum) ===
DECLARE v_changed NUMBER; v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed || ' | Unchanged: ' || v_unchanged);
END;
/

PROMPT === Batch GPA run (named notation, minimum 3 graded courses) ===
DECLARE v_changed NUMBER; v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed || ' | Unchanged: ' || v_unchanged);
END;
/

-- Show positional, named, and default-argument calls as required.
PROMPT === Department report calls ===
BEGIN
    pr_course_report('Computer Science');
    pr_course_report(p_department => 'English');
    pr_course_report;
END;
/
