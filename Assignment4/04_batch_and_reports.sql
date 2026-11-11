-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculate GPAs for eligible Active students
-- Params  : p_min_graded IN, p_changed OUT, p_unchanged OUT
-- Rules   : R7, R8, R9
-- Author  : MUTANGANA Joseph | ID: 29061
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas(
p_min_graded IN NUMBER DEFAULT 1,
p_changed OUT NUMBER,
p_unchanged OUT NUMBER
) AS

v_old_gpa NUMBER;
v_new_gpa NUMBER;
v_count_changed NUMBER := 0;
v_count_unchanged NUMBER := 0;

CURSOR active_students_cursor IS
SELECT student_id, COUNT(grade)
FROM enrollments
WHERE status = 'Active'
GROUP BY student_id
HAVING COUNT(grade) >= p_min_graded;

BEGIN

p_changed := 0;
p_unchanged := 0;

FOR std IN active_students_cursor LOOP

pr_recalculate_gpa(std.student_id, v_old_gpa, v_new_gpa);

IF v_old_gpa = v_new_gpa
OR (v_old_gpa IS NULL AND v_new_gpa IS NULL) THEN
v_count_unchanged := v_count_unchanged + 1;
ELSE
v_count_changed := v_count_changed + 1;
END IF;

END LOOP;

p_unchanged := v_count_unchanged;
p_changed := v_count_changed;

DBMS_OUTPUT.PUT_LINE('GPAs changed: ' || p_changed);
DBMS_OUTPUT.PUT_LINE('GPAs unchanged: ' || p_unchanged);

END;
/


-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Display course reports by department
-- Params  : p_department IN DEFAULT NULL
-- Rules   : R3, R5, R6, R9
-- Author  : MUTANGANA Joseph | ID: 29061
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_course_report(
p_department IN VARCHAR2 DEFAULT NULL
) AS

CURSOR department_cursor IS
SELECT course_id, course_code, course_name, instructor
FROM courses
WHERE p_department IS NULL OR department = p_department;

v_course department_cursor%ROWTYPE;

CURSOR course_cursor(p_course_id NUMBER) IS
SELECT grade, score
FROM enrollments
WHERE course_id = p_course_id;

v_seats_left NUMBER;
v_graded NUMBER := 0;
v_total_score NUMBER := 0;
v_average_score NUMBER;

v_a NUMBER := 0;
v_b NUMBER := 0;
v_c NUMBER := 0;
v_d NUMBER := 0;
v_f NUMBER := 0;

v_department_seats_left NUMBER := 0;
v_department_graded NUMBER := 0;
v_department_score NUMBER := 0;
v_department_average NUMBER;

v_department_a NUMBER := 0;
v_department_b NUMBER := 0;
v_department_c NUMBER := 0;
v_department_d NUMBER := 0;
v_department_f NUMBER := 0;

BEGIN

DBMS_OUTPUT.PUT_LINE('===========================================');
DBMS_OUTPUT.PUT_LINE('DEPARTMENT REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS'));
DBMS_OUTPUT.PUT_LINE('===========================================');

OPEN department_cursor;

LOOP

FETCH department_cursor INTO v_course;
EXIT WHEN department_cursor%NOTFOUND;

-- Reset course statistics
v_graded := 0;
v_total_score := 0;

v_a := 0;
v_b := 0;
v_c := 0;
v_d := 0;
v_f := 0;

-- Get seats left for current course
v_seats_left := fn_seats_left(v_course.course_id);

-- Process individual enrollments
FOR c_rc IN course_cursor(v_course.course_id) LOOP

IF c_rc.grade IS NOT NULL THEN
v_graded := v_graded + 1;
END IF;

IF c_rc.score IS NOT NULL THEN
v_total_score := v_total_score + c_rc.score;
END IF;

CASE c_rc.grade
WHEN 'A' THEN v_a := v_a + 1;
WHEN 'B' THEN v_b := v_b + 1;
WHEN 'C' THEN v_c := v_c + 1;
WHEN 'D' THEN v_d := v_d + 1;
WHEN 'F' THEN v_f := v_f + 1;
ELSE NULL;
END CASE;

END LOOP;

-- Calculate course average
IF v_graded > 0 THEN
v_average_score := v_total_score / v_graded;
ELSE
v_average_score := 0;
END IF;

-- Accumulate department statistics
v_department_seats_left := v_department_seats_left + NVL(v_seats_left, 0);
v_department_graded := v_department_graded + v_graded;
v_department_score := v_department_score + v_total_score;

v_department_a := v_department_a + v_a;
v_department_b := v_department_b + v_b;
v_department_c := v_department_c + v_c;
v_department_d := v_department_d + v_d;
v_department_f := v_department_f + v_f;

-- Display course report
DBMS_OUTPUT.PUT_LINE('-------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_code || ' - ' || v_course.course_name);
DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
DBMS_OUTPUT.PUT_LINE('Seats left: ' || v_seats_left);
DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);
DBMS_OUTPUT.PUT_LINE('Average score: ' || ROUND(v_average_score, 2));
DBMS_OUTPUT.PUT_LINE('Grade distribution:');
DBMS_OUTPUT.PUT_LINE('A: ' || v_a || ' B: ' || v_b ||
' C: ' || v_c || ' D: ' || v_d || ' F: ' || v_f);

END LOOP;

CLOSE department_cursor;

-- Calculate department average
IF v_department_graded > 0 THEN
v_department_average := v_department_score / v_department_graded;
ELSE
v_department_average := 0;
END IF;

-- Display department total
DBMS_OUTPUT.PUT_LINE('===========================================');
DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTAL');
DBMS_OUTPUT.PUT_LINE('Total seats left: ' || v_department_seats_left);
DBMS_OUTPUT.PUT_LINE('Total graded: ' || v_department_graded);
DBMS_OUTPUT.PUT_LINE('Average score: ' || ROUND(v_department_average, 2));
DBMS_OUTPUT.PUT_LINE('A: ' || v_department_a || ' B: ' || v_department_b ||
' C: ' || v_department_c || ' D: ' || v_department_d ||
' F: ' || v_department_f);
DBMS_OUTPUT.PUT_LINE('===========================================');

END;
/


