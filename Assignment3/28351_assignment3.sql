-- =====================================================================
-- STUDENT NAME & ID: MUGISHA DAVID  28351
-- =====================================================================
SET SERVEROUTPUT ON

-- ---------------------------------------------------------------------
-- A1. Plain SQL: students with >= 1 graded enrollment and average >= 85
-- ---------------------------------------------------------------------
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.score)                     AS graded_courses,
       ROUND(AVG(e.score), 1)             AS avg_score,
       MAX(e.score)                       AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS avg_rank
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP  BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER  BY avg_rank;

-- ---------------------------------------------------------------------
-- A2. FOR loop 101..115, SELECT INTO, CASE + IF counters
-- ---------------------------------------------------------------------
DECLARE
  v_code     courses.course_code%TYPE;
  v_credits  courses.credits%TYPE;
  v_max      courses.max_students%TYPE;
  v_enrolled NUMBER;
  v_rate     NUMBER;
  v_label    VARCHAR2(20);
  v_low NUMBER := 0;  v_mod NUMBER := 0;  v_high NUMBER := 0;
BEGIN
  FOR v_id IN 101 .. 115 LOOP
    BEGIN
      
      SELECT c.course_code, c.credits, c.max_students,
             (SELECT COUNT(*) FROM enrollments e WHERE e.course_id = c.course_id)
      INTO   v_code, v_credits, v_max, v_enrolled
      FROM   courses c
      WHERE  c.course_id = v_id;

      v_rate  := v_enrolled / v_max * 100;
      v_label := CASE WHEN v_rate < 20 THEN 'Low Demand'
                      WHEN v_rate < 50 THEN 'Moderate Demand'
                      ELSE 'High Demand' END;

      
      IF    v_label = 'Low Demand'      THEN v_low  := v_low  + 1;
      ELSIF v_label = 'Moderate Demand' THEN v_mod  := v_mod  + 1;
      ELSE                                   v_high := v_high + 1;
      END IF;

      DBMS_OUTPUT.PUT_LINE(v_code || ' | credits ' || v_credits ||
        ' | enrolled ' || v_enrolled || ' | fill ' || ROUND(v_rate, 1) ||
        '% | ' || v_label);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course ' || v_id || ' does not exist');
    END;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Low Demand: '      || v_low);
  DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_mod);
  DBMS_OUTPUT.PUT_LINE('High Demand: '     || v_high);
END;
/

-- ---------------------------------------------------------------------
-- B1. SQL%FOUND / SQL%ROWCOUNT after one UPDATE
-- ---------------------------------------------------------------------
BEGIN
  UPDATE enrollments
  SET    status = 'Completed'
  WHERE  score IS NOT NULL                          -- graded only
  AND    course_id IN (SELECT course_id FROM courses
   WHERE department = 'Mathematics');  -- no typed IDs

  
  IF SQL%FOUND THEN
    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
  ELSE
    DBMS_OUTPUT.PUT_LINE('No enrollments updated');
  END IF;

  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ---------------------------------------------------------------------
-- B2. SQL%NOTFOUND (run 1: student 1050, course 999 -> nothing deleted)
-- ---------------------------------------------------------------------
DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id  enrollments.course_id%TYPE  := 999;
BEGIN
  DELETE FROM enrollments
  WHERE  student_id = v_student_id AND course_id = v_course_id;

  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
   ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;
  
  ROLLBACK;
END;
/


DECLARE
  v_student_id enrollments.student_id%TYPE := 1050;
  v_course_id  enrollments.course_id%TYPE  := 105;
BEGIN
  DELETE FROM enrollments
  WHERE  student_id = v_student_id AND course_id = v_course_id;

  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id ||
   ' in course ' || v_course_id);
  ELSE
    DBMS_OUTPUT.PUT_LINE('Enrollment removed');
  END IF;
  ROLLBACK;
END;
/

-- ---------------------------------------------------------------------
-- C1. Explicit cursor: OPEN / FETCH / CLOSE with %ROWTYPE
-- ---------------------------------------------------------------------
DECLARE
  CURSOR c_cohort IS
    SELECT student_id, first_name || ' ' || last_name AS full_name, email, gpa
    FROM   students
    WHERE  enrollment_date = DATE '2024-09-01'
    ORDER  BY gpa DESC;
  v_row     c_cohort%ROWTYPE;
  v_gpa_sum NUMBER := 0;
BEGIN
  OPEN c_cohort;
  LOOP
    FETCH c_cohort INTO v_row;
    EXIT WHEN c_cohort%NOTFOUND;
    v_gpa_sum := v_gpa_sum + v_row.gpa;
    DBMS_OUTPUT.PUT_LINE(c_cohort%ROWCOUNT || '. ' || v_row.full_name || ' (' ||
      v_row.student_id || ') | ' || v_row.email || ' | GPA ' ||
      TO_CHAR(v_row.gpa, 'FM0.0'));
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Total students: ' || c_cohort%ROWCOUNT);
  IF c_cohort%ROWCOUNT > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Average GPA: ' ||
      TO_CHAR(v_gpa_sum / c_cohort%ROWCOUNT, 'FM0.00'));
  END IF;
  CLOSE c_cohort;
EXCEPTION
  WHEN OTHERS THEN
    IF c_cohort%ISOPEN THEN CLOSE c_cohort; END IF;
    RAISE;
END;
/

-- ---------------------------------------------------------------------
-- C2. Cursor attributes: %ISOPEN and %ROWCOUNT, top 5 earners
-- ---------------------------------------------------------------------
DECLARE
  CURSOR c_emp IS
    SELECT employee_id, first_name || ' ' || last_name AS full_name, salary
    FROM   employees
    ORDER  BY salary DESC;
  v_row c_emp%ROWTYPE;

  PROCEDURE show_state(p_when VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Cursor ' || p_when || ': ' ||
      CASE WHEN c_emp%ISOPEN THEN 'OPEN' ELSE 'CLOSED' END);
  END;
BEGIN
  show_state('before open');
  OPEN c_emp;
  show_state('after open');
  LOOP
    FETCH c_emp INTO v_row;
    EXIT WHEN c_emp%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_row.full_name ||
                         ' - ' || v_row.salary);
    EXIT WHEN c_emp%ROWCOUNT = 5;                     
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('%ROWCOUNT after loop: ' || c_emp%ROWCOUNT);
  

  CLOSE c_emp;
  show_state('after close');
EXCEPTION
  WHEN OTHERS THEN
    IF c_emp%ISOPEN THEN CLOSE c_emp; END IF;
    RAISE;
END;
/

-- ---------------------------------------------------------------------
-- D1. Parameterised cursor + cursor FOR loop: course rosters
-- ---------------------------------------------------------------------
DECLARE
  CURSOR c_roster(p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name, e.score, e.grade
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY e.score DESC NULLS LAST;

  v_ids     SYS.ODCINUMBERLIST := SYS.ODCINUMBERLIST(101, 103, 110);
  v_name    courses.course_name%TYPE;
  v_total   NUMBER;
  v_graded  NUMBER;
  v_sum     NUMBER;
BEGIN
  FOR i IN 1 .. v_ids.COUNT LOOP
    SELECT course_name INTO v_name FROM courses WHERE course_id = v_ids(i);
    DBMS_OUTPUT.PUT_LINE('=== ' || v_name || ' ===');
    v_total := 0;  v_graded := 0;  v_sum := 0;

    FOR r IN c_roster(v_ids(i)) LOOP                 
      v_total := v_total + 1;
      IF r.score IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('  ' || r.full_name || ' - Not graded');
      ELSE
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;
        DBMS_OUTPUT.PUT_LINE('  ' || r.full_name || ' - ' || r.score ||
                             ' (' || r.grade || ')');
      END IF;
    END LOOP;

    IF v_total = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  No students enrolled');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Students: ' || v_total || ' | Graded: ' || v_graded ||
        ' | Average: ' ||
        CASE WHEN v_graded > 0 THEN TO_CHAR(v_sum / v_graded, 'FM990.0') ELSE 'n/a' END);
    END IF;
  END LOOP;
END;
/

-- ---------------------------------------------------------------------
-- D2. Nested cursors: staff above their department average
-- ---------------------------------------------------------------------
DECLARE
  CURSOR c_above(p_department employees.department_id%TYPE,
                 p_min_salary employees.salary%TYPE) IS
    SELECT first_name || ' ' || last_name AS full_name, salary
    FROM   employees
    WHERE  department_id = p_department AND salary > p_min_salary
    ORDER  BY salary DESC;

  v_avg    NUMBER;
  v_found  NUMBER;
  v_listed NUMBER := 0;
BEGIN
  FOR d IN (SELECT department_id, department_name FROM departments
            ORDER BY department_name) LOOP
    DBMS_OUTPUT.PUT_LINE('--- ' || d.department_name || ' ---');
    SELECT AVG(salary) INTO v_avg                      
    FROM   employees WHERE department_id = d.department_id;

    IF v_avg IS NULL THEN                             
      DBMS_OUTPUT.PUT_LINE('  No staff in this department');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Average salary: ' || ROUND(v_avg, 2));
      v_found := 0;
      FOR e IN c_above(d.department_id, v_avg) LOOP   
        v_found  := v_found + 1;
        v_listed := v_listed + 1;
        DBMS_OUTPUT.PUT_LINE('  ' || e.full_name || ' - ' || e.salary ||
       ' (+' || ROUND(e.salary - v_avg, 2) || ')');
      END LOOP;
      IF v_found = 0 THEN
        DBMS_OUTPUT.PUT_LINE('  Nobody earns above the average');
      END IF;
    END IF;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_listed);
END;
/

-- ---------------------------------------------------------------------
-- E1. SYS_REFCURSOR: one cursor variable, three reports
--     The block loops over all four cases so all four outputs print at once.
-- ---------------------------------------------------------------------
DECLARE
  TYPE t_rec IS RECORD (
    student_id      students.student_id%TYPE,
    full_name       VARCHAR2(100),
    gpa             students.gpa%TYPE,
    enrollment_date students.enrollment_date%TYPE);
  v_rec    t_rec;
  v_cur    SYS_REFCURSOR;
  v_report VARCHAR2(20);
  v_cases  SYS.ODCIVARCHAR2LIST :=
             SYS.ODCIVARCHAR2LIST('HONOURS', 'PROBATION', 'NEW_INTAKE', 'OTHER');
BEGIN
  FOR i IN 1 .. v_cases.COUNT LOOP
    v_report := v_cases(i);
    DBMS_OUTPUT.PUT_LINE('##### Report: ' || v_report);

    IF v_report = 'HONOURS' THEN
      OPEN v_cur FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
                     FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
      OPEN v_cur FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
                     FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
      OPEN v_cur FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
                     FROM students WHERE enrollment_date >= DATE '2024-09-01'
                     ORDER BY enrollment_date DESC;
    ELSE
      DBMS_OUTPUT.PUT_LINE('Unknown report type');    
    END IF;

    IF v_cur%ISOPEN THEN
      LOOP                                            
        FETCH v_cur INTO v_rec;
        EXIT WHEN v_cur%NOTFOUND;
        DBMS_OUTPUT.PUT_LINE('  ' || v_rec.student_id || ' | ' || v_rec.full_name ||
          ' | GPA ' || v_rec.gpa || ' | ' || TO_CHAR(v_rec.enrollment_date, 'YYYY-MM-DD'));
      END LOOP;
      DBMS_OUTPUT.PUT_LINE('Rows: ' || v_cur%ROWCOUNT);
      CLOSE v_cur;
    END IF;
  END LOOP;
EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN CLOSE v_cur; END IF;
    RAISE;
END;
/

-- ---------------------------------------------------------------------
-- F1. FOR UPDATE OF + WHERE CURRENT OF: score curve for course 101
-- ---------------------------------------------------------------------
DECLARE
  CURSOR c_curve IS
    SELECT student_id, score, grade
    FROM   enrollments
    WHERE  course_id = 101 AND score IS NOT NULL AND score < 80
    FOR UPDATE OF score, grade;                       

  v_new_score enrollments.score%TYPE;
  v_new_grade enrollments.grade%TYPE;
  v_count     NUMBER := 0;


  FUNCTION letter(p_score NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p_score >= 90 THEN 'A' WHEN p_score >= 80 THEN 'B'
                WHEN p_score >= 70 THEN 'C' WHEN p_score >= 60 THEN 'D'
                ELSE 'F' END;
  END;
BEGIN
  FOR r IN c_curve LOOP
    v_new_score := LEAST(r.score + 3, 100);           
    v_new_grade := letter(v_new_score);
    UPDATE enrollments
    SET    score = v_new_score, grade = v_new_grade
    WHERE  CURRENT OF c_curve;                        
    v_count := v_count + 1;
    DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' ||
      TO_CHAR(r.score, 'FM990.0') || ' (' || r.grade || ') -> ' ||
      TO_CHAR(v_new_score, 'FM990.0') || ' (' || v_new_grade || ')');
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_count);

  
  ROLLBACK;   
END;
/

-- ---------------------------------------------------------------------
-- G1. Combined challenge: Computer Science course performance report
-- ---------------------------------------------------------------------
DECLARE
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor, max_students
    FROM   courses
    WHERE  department = 'Computer Science'
    ORDER  BY course_code;
  v_course c_courses%ROWTYPE;

  CURSOR c_enr(p_course_id courses.course_id%TYPE) IS
    SELECT s.first_name || ' ' || s.last_name AS full_name, e.score
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    WHERE  e.course_id = p_course_id
    ORDER  BY s.last_name, s.first_name;

  v_enrolled NUMBER;  v_graded NUMBER;
  v_sum NUMBER;  v_min NUMBER;  v_max NUMBER;  v_avg NUMBER;
  v_label VARCHAR2(20);
  v_below NUMBER;                                     
  v_courses NUMBER := 0;
  v_total_below NUMBER := 0;
  v_best_avg NUMBER;  v_best_code courses.course_code%TYPE;
BEGIN
  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;
    v_courses := v_courses + 1;
    v_enrolled := 0; v_graded := 0; v_sum := 0; v_min := NULL; v_max := NULL;

  
    FOR r IN c_enr(v_course.course_id) LOOP
      v_enrolled := v_enrolled + 1;
      IF r.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;
        v_min    := CASE WHEN v_min IS NULL THEN r.score ELSE LEAST(v_min, r.score) END;
        v_max    := CASE WHEN v_max IS NULL THEN r.score ELSE GREATEST(v_max, r.score) END;
      END IF;
    END LOOP;

    IF v_graded > 0 THEN v_avg := v_sum / v_graded; ELSE v_avg := NULL; END IF;
    v_label := CASE WHEN v_avg IS NULL THEN 'No results yet'
     WHEN v_avg >= 85   THEN 'Strong'
    WHEN v_avg >= 75   THEN 'Satisfactory'
    ELSE 'Needs Attention' END;

    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
    DBMS_OUTPUT.PUT_LINE('  Instructor: ' || v_course.instructor);
    DBMS_OUTPUT.PUT_LINE('  Enrolled: ' || v_enrolled || '/' || v_course.max_students ||
                         ' | Graded: ' || v_graded);
    IF v_graded > 0 THEN
      DBMS_OUTPUT.PUT_LINE('  Min ' || v_min || ' | Max ' || v_max ||
                           ' | Avg ' || ROUND(v_avg, 2));
      IF v_best_avg IS NULL OR v_avg > v_best_avg THEN
        v_best_avg := v_avg;  v_best_code := v_course.course_code;
      END IF;
    END IF;
    DBMS_OUTPUT.PUT_LINE('  Label: ' || v_label);

  
    v_below := 0;
    FOR r IN c_enr(v_course.course_id) LOOP
      IF r.score IS NOT NULL AND r.score < v_avg THEN
        v_below := v_below + 1;
        DBMS_OUTPUT.PUT_LINE('    Below average: ' || r.full_name || ' (' || r.score || ')');
      END IF;
    END LOOP;
    v_total_below := v_total_below + v_below;
  END LOOP;
  CLOSE c_courses;

  DBMS_OUTPUT.PUT_LINE('===== Summary =====');
  DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses);
  DBMS_OUTPUT.PUT_LINE('Highest average: ' || NVL(v_best_code, 'n/a') ||
                       ' (' || ROUND(v_best_avg, 2) || ')');
  DBMS_OUTPUT.PUT_LINE('Below-average students: ' || v_total_below);
EXCEPTION
  WHEN OTHERS THEN
    IF c_courses%ISOPEN THEN CLOSE c_courses; END IF;
    RAISE;
END;
/
