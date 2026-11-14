SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student that has enough graded courses
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER
--           p_unchanged  OUT NUMBER
-- Returns : nothing; the OUT parameters count changed and unchanged GPAs
-- Rules   : R7, R9 (no COMMIT or ROLLBACK; pr_recalculate_gpa logs under R8)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- A cursor FOR loop walks the Active students; a scalar subquery in the cursor gives each
-- student's graded count, so no extra query runs per student. pr_recalculate_gpa does the
-- real work and its old/new OUT values decide which counter goes up.
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR stu IN (SELECT s.student_id,
                       (SELECT COUNT(*)
                        FROM   enrollments e
                        WHERE  e.student_id = s.student_id
                        AND    e.score IS NOT NULL) AS graded_count
                FROM   students s
                WHERE  s.status = 'Active'
                ORDER BY s.student_id) LOOP

        IF stu.graded_count >= p_min_graded THEN
            pr_recalculate_gpa(stu.student_id, v_old, v_new);

            IF v_new <> v_old THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- Test 1: default value of p_min_graded (OUT parameters passed by name to skip it).
-- ROLLBACK undoes the GPA changes and the log rows, so the data stays as in the lab.
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default (min 1 graded): changed = ' || v_changed || ', unchanged = ' || v_unchanged);
    ROLLBACK;
END;
/

-- Test 2: named notation with p_min_graded => 3, again followed by ROLLBACK.
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named (min 3 graded)  : changed = ' || v_changed || ', unchanged = ' || v_unchanged);
    ROLLBACK;
END;
/


-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a performance report for each course of a department (or all courses)
-- Params  : p_department IN courses.department%TYPE DEFAULT NULL (NULL = all departments)
-- Returns : nothing (prints with DBMS_OUTPUT)
-- Rules   : R3 (seats left), R6 (grade distribution), R9
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- Outer explicit cursor (OPEN/FETCH/CLOSE) over the courses; inner cursor with the
-- parameter p_course_id over each course's enrollments, read with a cursor FOR loop.
-- Counts, average and the A-F distribution are all built inside the inner loop; the
-- letter comes from fn_letter_grade and a CASE counts it. The outer cursor is closed
-- in the exception handler too if an error happens while it is open.
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN courses.department%TYPE DEFAULT NULL
) IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
        FROM   courses
        WHERE  p_department IS NULL
           OR  department = p_department
        ORDER BY course_code;
 
    CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
        SELECT score
        FROM   enrollments
        WHERE  course_id = p_course_id;
 
    v_course     c_courses%ROWTYPE;
 
    v_enrolled   NUMBER;
    v_graded     NUMBER;
    v_sum        NUMBER;
    v_a          NUMBER;
    v_b          NUMBER;
    v_c          NUMBER;
    v_d          NUMBER;
    v_f          NUMBER;
 
    v_courses    NUMBER := 0;
    v_all_enr    NUMBER := 0;
    v_all_graded NUMBER := 0;
    v_all_sum    NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS') || ' =====');
 
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;
 
        v_enrolled := 0;
        v_graded   := 0;
        v_sum      := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
 
        FOR enr IN c_enr(v_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;
 
            IF enr.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_sum    := v_sum + enr.score;
 
                CASE fn_letter_grade(enr.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                    ELSE NULL;
                END CASE;
            END IF;
        END LOOP;
 
        DBMS_OUTPUT.PUT_LINE('--- ' || v_course.course_code || ' - ' || v_course.course_name || ' ---');
        DBMS_OUTPUT.PUT_LINE('Instructor : ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrolled   : ' || v_enrolled || ' | Seats left: ' || fn_seats_left(v_course.course_id));
        IF v_graded = 0 THEN
            DBMS_OUTPUT.PUT_LINE('Graded     : 0 | Average: no scores yet');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Graded     : ' || v_graded || ' | Average: ' || ROUND(v_sum / v_graded, 1));
        END IF;
        DBMS_OUTPUT.PUT_LINE('Grades     : A=' || v_a || ' B=' || v_b || ' C=' || v_c || ' D=' || v_d || ' F=' || v_f);
 
        v_courses    := v_courses + 1;
        v_all_enr    := v_all_enr + v_enrolled;
        v_all_graded := v_all_graded + v_graded;
        v_all_sum    := v_all_sum + v_sum;
    END LOOP;
    CLOSE c_courses;
 
    IF v_courses = 0 THEN
        DBMS_OUTPUT.PUT_LINE('No courses found');
    ELSE
        DBMS_OUTPUT.PUT_LINE('TOTAL ' || NVL(p_department, 'ALL') || ': ' || v_courses || ' courses | '
            || v_all_enr || ' enrollments | ' || v_all_graded || ' graded | average '
            || CASE WHEN v_all_graded = 0 THEN 'n/a' ELSE TO_CHAR(ROUND(v_all_sum / v_all_graded, 1)) END);
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;
        DBMS_OUTPUT.PUT_LINE('Report error: ' || SQLERRM);
END pr_course_report;
/
 
-- Three calls: positional notation, named notation, and no argument (all departments)
BEGIN
    pr_course_report('Computer Science');
END;
/
 
BEGIN
    pr_course_report(p_department => 'English');
END;
/
 
BEGIN
    pr_course_report;
END;
/
 