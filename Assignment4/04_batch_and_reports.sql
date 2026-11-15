-- phase 3: batch processing and reports with cursors
-- PROCEDURE: pr_recalculate_all_gpas
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (p_min_graded IN NUMBER DEFAULT 1,
p_changed    OUT NUMBER, p_unchanged  OUT NUMBER) IS
v_old students.gpa%TYPE;
v_new students.gpa%TYPE;
BEGIN
p_changed   := 0;
p_unchanged := 0;
 FOR r IN (SELECT s.student_id,(SELECT COUNT(*) FROM enrollments e WHERE e.student_id = s.student_id
AND e.score IS NOT NULL) AS graded FROM students s WHERE s.status = 'Active'
ORDER BY s.student_id)
LOOP
IF r.graded >= p_min_graded THEN
pr_recalculate_gpa(r.student_id, v_old, v_new);
IF NVL(v_old, -1) <> NVL(v_new, -1) THEN
 p_changed := p_changed + 1;
ELSE
p_unchanged := p_unchanged + 1;
END IF;
END IF;
END LOOP;
END;
/

SET SERVEROUTPUT ON
DECLARE
v_changed   NUMBER;
v_unchanged NUMBER;
BEGIN
-- default p_min_graded (1); named notation is needed to skip the first parameter
pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
DBMS_OUTPUT.PUT_LINE('Default (min 1 graded): changed=' || v_changed || ', unchanged=' || v_unchanged);
ROLLBACK;
-- named notation with p_min_graded => 3
pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
DBMS_OUTPUT.PUT_LINE('p_min_graded => 3: changed=' || v_changed || ', unchanged=' || v_unchanged);
ROLLBACK;
END;
/

SELECT COUNT(*) AS log_after FROM registrar_log;   

-- 3.2) pr_course_report
--purpose: prints, per course, instructor, seats left, number graded, average score and grade distribution, then a departmet total 
--rules: R3(n_seats_left), R6 (fn_letter_grade)
CREATE OR REPLACE PROCEDURE pr_course_report(p_department IN courses.department%TYPE DEFAULT NULL) IS
CURSOR c_courses IS
SELECT course_id, course_code, course_name, instructor FROM courses WHERE
p_department IS NULL OR department = p_department ORDER BY course_code;
CURSOR c_enrollments (p_course_id IN courses.course_id%TYPE) IS
SELECT score FROM enrollments WHERE course_id = p_course_id;
r_course c_courses%ROWTYPE;
v_graded NUMBER;  v_sum NUMBER;
v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
t_courses NUMBER := 0;  t_graded NUMBER := 0;  t_sum NUMBER := 0;
t_a NUMBER := 0; t_b NUMBER := 0; t_c NUMBER := 0; t_d NUMBER := 0; t_f NUMBER := 0;
BEGIN
DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' || NVL(p_department, 'All departments'));
DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));
OPEN c_courses;
LOOP
FETCH c_courses INTO r_course;
EXIT WHEN c_courses%NOTFOUND;
v_graded := 0; v_sum := 0;
v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
FOR r_enr IN c_enrollments(r_course.course_id) LOOP
IF r_enr.score IS NOT NULL THEN
v_graded := v_graded + 1;
v_sum    := v_sum + r_enr.score;
CASE fn_letter_grade(r_enr.score)
WHEN 'A' THEN v_a := v_a + 1;
WHEN 'B' THEN v_b := v_b + 1;
WHEN 'C' THEN v_c := v_c + 1;
WHEN 'D' THEN v_d := v_d + 1;
ELSE          v_f := v_f + 1;
END CASE;
END IF;
END LOOP;
DBMS_OUTPUT.PUT_LINE(r_course.course_code || ' - ' || r_course.course_name);
DBMS_OUTPUT.PUT_LINE('  Instructor: ' || NVL(r_course.instructor, 'n/a')
|| ' | Seats left: ' || NVL(TO_CHAR(fn_seats_left(r_course.course_id)), 'n/a')
|| ' | Graded: ' || v_graded
|| ' | Average: ' || CASE WHEN v_graded > 0
THEN TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00')
ELSE 'n/a' END);
DBMS_OUTPUT.PUT_LINE('  Grades = A:' || v_a || ' B:' || v_b || ' C:' || v_c || ' D:' || v_d || ' F:' || v_f);
t_courses := t_courses + 1;
t_graded  := t_graded + v_graded;
t_sum     := t_sum + v_sum;
t_a := t_a + v_a; t_b := t_b + v_b; t_c := t_c + v_c;
t_d := t_d + v_d; t_f := t_f + v_f;
END LOOP;
CLOSE c_courses;
DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));
DBMS_OUTPUT.PUT_LINE('TOTAL ' || NVL(p_department, 'All departments') || ': '
|| t_courses || ' courses | ' || t_graded || ' graded | Average: '
|| CASE WHEN t_graded > 0
THEN TO_CHAR(ROUND(t_sum / t_graded, 2), 'FM990.00')
ELSE 'n/a' END
|| ' | A:' || t_a || ' B:' || t_b || ' C:' || t_c || ' D:' || t_d || ' F:' || t_f);
END;

/



SET SERVEROUTPUT ON SIZE UNLIMITED
BEGIN
  pr_course_report('Computer Science');             
  pr_course_report(p_department => 'English');      
  pr_course_report;                                 
END;
/