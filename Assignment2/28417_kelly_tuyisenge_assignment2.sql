-- ===========================================
-- TASK A1: SQL Recap
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

-- A1(a): For every department, show name, location, employee count,
-- total salary, average salary (2 dp) and course count. A LEFT JOIN
-- to employees keeps departments with no employees (COUNT/SUM/AVG
-- naturally give 0/NULL for those, NVL forces 0). The course count
-- uses a correlated subquery instead of a second join, because
-- joining both employees and courses directly would multiply rows
-- (e.g. 3 employees x 2 courses = 6 rows for one department),
-- corrupting both counts. Sorted by total salary, highest first.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id) AS employee_count,
       NVL(SUM(e.salary), 0) AS total_salary,
       NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
       (SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name) AS course_count
FROM departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, d.location
ORDER BY total_salary DESC;

-- A1(b): List departments whose total salary bill exceeds their
-- budget, showing the department name, budget, total salary and the
-- amount over budget. Uses a plain JOIN (not LEFT JOIN) since a
-- department with no employees can never be over budget. HAVING
-- filters after the SUM is calculated per group, since WHERE cannot
-- test an aggregate.
SELECT d.department_name,
       d.budget,
       SUM(e.salary) AS total_salary,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_course_name  VARCHAR2(100) := 'Database Management Systems';
  v_credits      NUMBER(1)     := 4;
  v_sem_start    DATE          := DATE '2024-09-01';
  v_heavy_course BOOLEAN;
  v_heavy_text   VARCHAR2(5);
BEGIN
  v_heavy_course := (v_credits >= 3);

  IF v_heavy_course THEN
    v_heavy_text := 'TRUE';
  ELSE
    v_heavy_text := 'FALSE';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_sem_start, 'DD-MON-YY'));
  DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_course_name   courses.course_name%TYPE;
  v_instructor    courses.instructor%TYPE;
  v_credits       courses.credits%TYPE;
  v_max_students  courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
  INTO   v_course_name, v_instructor, v_credits, v_max_students
  FROM   courses
  WHERE  course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

  IF v_max_students <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_employee     employees%ROWTYPE;
  v_hire_year    NUMBER;
  v_years_worked NUMBER;
BEGIN
  SELECT * INTO v_employee
  FROM employees
  WHERE employee_id = 22;

  v_hire_year    := EXTRACT(YEAR FROM v_employee.hire_date);
  v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

  DBMS_OUTPUT.PUT_LINE('Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);
  DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
  DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked);
END;
/

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_employee        employees%ROWTYPE;
  v_total_potential NUMBER;
BEGIN
  SELECT * INTO v_employee
  FROM employees
  WHERE employee_id = 1;

  v_total_potential := v_employee.salary + (v_employee.salary * NVL(v_employee.commission_pct, 0));

  IF v_employee.commission_pct IS NOT NULL AND v_employee.salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_employee.commission_pct IS NOT NULL AND v_employee.salary <= 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_employee.commission_pct IS NULL AND v_employee.salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;

  DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: ' || v_total_potential);
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_course_name    courses.course_name%TYPE;
  v_max_students   courses.max_students%TYPE;
  v_enrolled_count NUMBER;
  v_status         VARCHAR2(50);
BEGIN
  SELECT course_name, max_students
  INTO   v_course_name, v_max_students
  FROM   courses
  WHERE  course_id = 103;

  SELECT COUNT(*)
  INTO   v_enrolled_count
  FROM   enrollments
  WHERE  course_id = 103;

  IF v_enrolled_count < v_max_students * 0.5 THEN
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled_count >= v_max_students * 0.5 AND v_enrolled_count <= v_max_students * 0.8 THEN
    v_status := 'Filling up, limited seats';
  ELSIF v_enrolled_count > v_max_students * 0.8 AND v_enrolled_count < v_max_students THEN
    v_status := 'Almost full, enroll soon';
  ELSE
    v_status := 'FULL, enrollment closed';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max_students);
  DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled_count);
  DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_student        students%ROWTYPE;
  v_age            NUMBER;
  v_enrollment_yr  NUMBER;
BEGIN
  SELECT * INTO v_student
  FROM students
  WHERE student_id = 1020;

  v_age           := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);
  v_enrollment_yr := EXTRACT(YEAR FROM v_student.enrollment_date);

  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;

  IF v_enrollment_yr = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || v_enrollment_yr);
  END IF;
END;
/

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_score          enrollments.score%TYPE;
  v_stored_grade   enrollments.grade%TYPE;
  v_computed_grade VARCHAR2(20);
BEGIN
  SELECT score, grade
  INTO   v_score, v_stored_grade
  FROM   enrollments
  WHERE  enrollment_id = 5;

  CASE
    WHEN v_score IS NULL THEN
      v_computed_grade := 'Not yet graded';
    WHEN v_score >= 90 THEN
      v_computed_grade := 'A';
    WHEN v_score >= 80 THEN
      v_computed_grade := 'B';
    WHEN v_score >= 70 THEN
      v_computed_grade := 'C';
    WHEN v_score >= 60 THEN
      v_computed_grade := 'D';
    ELSE
      v_computed_grade := 'F';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Score: ' || v_score);
  DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade);
  DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

  IF v_stored_grade = v_computed_grade THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored_grade || ', computed ' || v_computed_grade || ')');
  END IF;
END;
/

-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_department    departments%ROWTYPE;
  v_building_code VARCHAR2(50);
  v_budget_status VARCHAR2(30);
BEGIN
  SELECT * INTO v_department
  FROM departments
  WHERE department_name = 'Computer Science';

  CASE v_department.department_name
    WHEN 'Computer Science' THEN v_building_code := 'BLD-CS | ICT Wing';
    WHEN 'Mathematics'      THEN v_building_code := 'BLD-MT | Science Wing';
    WHEN 'Business'         THEN v_building_code := 'BLD-BS | Commerce Wing';
    WHEN 'Engineering'      THEN v_building_code := 'BLD-EN | Technical Wing';
    WHEN 'Psychology'       THEN v_building_code := 'BLD-PS | Humanities Wing';
    ELSE v_building_code := 'BLD-GN | General Wing';
  END CASE;

  v_budget_status := CASE
                        WHEN v_department.budget > 600000 THEN 'Well Funded'
                        WHEN v_department.budget >= 400000 THEN 'Adequately Funded'
                        ELSE 'Underfunded'
                      END;

  DBMS_OUTPUT.PUT_LINE('Department: ' || v_department.department_name);
  DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
  DBMS_OUTPUT.PUT_LINE('Budget: ' || v_department.budget);
  DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_employee    employees%ROWTYPE;
  v_rank_number NUMBER;
  v_rank_title  VARCHAR2(30);
BEGIN
  SELECT * INTO v_employee
  FROM employees
  WHERE employee_id = 14;

  CASE
    WHEN v_employee.job_title = 'Full Professor' THEN
      v_rank_number := 1; v_rank_title := 'Senior Academic';
    WHEN v_employee.job_title = 'Associate Professor' THEN
      v_rank_number := 2; v_rank_title := 'Mid Academic';
    WHEN v_employee.job_title = 'Assistant Professor' THEN
      v_rank_number := 3; v_rank_title := 'Junior Academic';
    WHEN v_employee.job_title LIKE '%Developer%' OR v_employee.job_title LIKE '%Engineer%' THEN
      v_rank_number := 4; v_rank_title := 'Technical Staff';
    WHEN v_employee.job_title LIKE '%Admin%' OR v_employee.job_title LIKE '%Coordinator%' THEN
      v_rank_number := 5; v_rank_title := 'Administrative Staff';
    ELSE
      v_rank_number := 6; v_rank_title := 'General Staff';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_number);
  DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);

  IF v_rank_number <= 2 AND v_employee.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/

-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_course_id      NUMBER := 101;
  v_course_name    courses.course_name%TYPE;
  v_credits        courses.credits%TYPE;
  v_total_credits  NUMBER := 0;
  v_total_tuition  NUMBER := 0;
  c_rate_per_credit CONSTANT NUMBER := 150000;
BEGIN
  LOOP
    SELECT course_name, credits
    INTO   v_course_name, v_credits
    FROM   courses
    WHERE  course_id = v_course_id;

    v_total_credits := v_total_credits + v_credits;
    v_total_tuition  := v_total_tuition + (v_credits * c_rate_per_credit);

    DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' ||
                          v_total_credits || ' credits | RWF ' || v_total_tuition);

    EXIT WHEN v_total_credits >= 15;

    v_course_id := v_course_id + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Final Total: ' || v_total_credits || ' credits, RWF ' || v_total_tuition);
  DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || ROUND(v_total_tuition / v_total_credits, 2));
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  CURSOR c_cs_employees IS
    SELECT * FROM employees WHERE department = 'Computer Science';

  v_employee        employees%ROWTYPE;
  v_total_employees NUMBER := 0;
  v_total_salary     NUMBER := 0;
  v_high_earners      NUMBER := 0;
  v_low_earners       NUMBER := 0;
  v_highest_salary    NUMBER := 0;
  v_highest_paid_name VARCHAR2(100);
BEGIN
  OPEN c_cs_employees;
  FETCH c_cs_employees INTO v_employee;

  WHILE c_cs_employees%FOUND LOOP
    v_total_employees := v_total_employees + 1;
    v_total_salary     := v_total_salary + v_employee.salary;

    IF v_employee.salary > 75000 THEN
      v_high_earners := v_high_earners + 1;
    END IF;

    IF v_employee.salary < 65000 THEN
      v_low_earners := v_low_earners + 1;
    END IF;

    IF v_employee.salary > v_highest_salary THEN
      v_highest_salary    := v_employee.salary;
      v_highest_paid_name := v_employee.first_name || ' ' || v_employee.last_name;
    END IF;

    FETCH c_cs_employees INTO v_employee;
  END LOOP;

  CLOSE c_cs_employees;

  DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || v_total_salary);
  DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || ROUND(v_total_salary / v_total_employees, 2));
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_paid_name || ' - RWF ' || v_highest_salary);
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_name              students.first_name%TYPE;
  v_full_name         VARCHAR2(100);
  v_gpa               students.gpa%TYPE;
  v_enrollment_count  NUMBER;
  v_performance_label VARCHAR2(30);
  v_load_label        VARCHAR2(20);
  v_students_printed  NUMBER := 0;

  v_summa_count   NUMBER := 0;
  v_magna_count   NUMBER := 0;
  v_cum_count     NUMBER := 0;
  v_satis_count   NUMBER := 0;
  v_probation_cnt NUMBER := 0;
BEGIN
  FOR v_student_id IN 1001..1010 LOOP
    SELECT first_name || ' ' || last_name, gpa
    INTO   v_full_name, v_gpa
    FROM   students
    WHERE  student_id = v_student_id;

    SELECT COUNT(*)
    INTO   v_enrollment_count
    FROM   enrollments
    WHERE  student_id = v_student_id;

    CASE
      WHEN v_gpa >= 3.9 THEN v_performance_label := 'Summa Cum Laude'; v_summa_count := v_summa_count + 1;
      WHEN v_gpa >= 3.7 THEN v_performance_label := 'Magna Cum Laude'; v_magna_count := v_magna_count + 1;
      WHEN v_gpa >= 3.5 THEN v_performance_label := 'Cum Laude'; v_cum_count := v_cum_count + 1;
      WHEN v_gpa >= 3.0 THEN v_performance_label := 'Satisfactory'; v_satis_count := v_satis_count + 1;
      ELSE v_performance_label := 'Probation'; v_probation_cnt := v_probation_cnt + 1;
    END CASE;

    CASE
      WHEN v_enrollment_count <= 1 THEN v_load_label := 'Under-enrolled';
      WHEN v_enrollment_count <= 3 THEN v_load_label := 'Normal Load';
      ELSE v_load_label := 'Full Load';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('ID:' || v_student_id || ' | ' || v_full_name || ' | GPA:' ||
                          v_gpa || ' | ' || v_performance_label || ' | ' || v_load_label);

    v_students_printed := v_students_printed + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_students_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa_count);
  DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna_count);
  DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_count);
  DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satis_count);
  DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation_cnt);
END;
/-- ===========================================
-- TASK A1: SQL Recap
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

-- A1(a): For every department, show name, location, employee count,
-- total salary, average salary (2 dp) and course count. A LEFT JOIN
-- to employees keeps departments with no employees (COUNT/SUM/AVG
-- naturally give 0/NULL for those, NVL forces 0). The course count
-- uses a correlated subquery instead of a second join, because
-- joining both employees and courses directly would multiply rows
-- (e.g. 3 employees x 2 courses = 6 rows for one department),
-- corrupting both counts. Sorted by total salary, highest first.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id) AS employee_count,
       NVL(SUM(e.salary), 0) AS total_salary,
       NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
       (SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name) AS course_count
FROM departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, d.location
ORDER BY total_salary DESC;

-- A1(b): List departments whose total salary bill exceeds their
-- budget, showing the department name, budget, total salary and the
-- amount over budget. Uses a plain JOIN (not LEFT JOIN) since a
-- department with no employees can never be over budget. HAVING
-- filters after the SUM is calculated per group, since WHERE cannot
-- test an aggregate.
SELECT d.department_name,
       d.budget,
       SUM(e.salary) AS total_salary,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_course_name  VARCHAR2(100) := 'Database Management Systems';
  v_credits      NUMBER(1)     := 4;
  v_sem_start    DATE          := DATE '2024-09-01';
  v_heavy_course BOOLEAN;
  v_heavy_text   VARCHAR2(5);
BEGIN
  v_heavy_course := (v_credits >= 3);

  IF v_heavy_course THEN
    v_heavy_text := 'TRUE';
  ELSE
    v_heavy_text := 'FALSE';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_sem_start, 'DD-MON-YY'));
  DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_course_name   courses.course_name%TYPE;
  v_instructor    courses.instructor%TYPE;
  v_credits       courses.credits%TYPE;
  v_max_students  courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
  INTO   v_course_name, v_instructor, v_credits, v_max_students
  FROM   courses
  WHERE  course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

  IF v_max_students <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_employee     employees%ROWTYPE;
  v_hire_year    NUMBER;
  v_years_worked NUMBER;
BEGIN
  SELECT * INTO v_employee
  FROM employees
  WHERE employee_id = 22;

  v_hire_year    := EXTRACT(YEAR FROM v_employee.hire_date);
  v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

  DBMS_OUTPUT.PUT_LINE('Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);
  DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
  DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked);
END;
/

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_employee        employees%ROWTYPE;
  v_total_potential NUMBER;
BEGIN
  SELECT * INTO v_employee
  FROM employees
  WHERE employee_id = 1;

  v_total_potential := v_employee.salary + (v_employee.salary * NVL(v_employee.commission_pct, 0));

  IF v_employee.commission_pct IS NOT NULL AND v_employee.salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_employee.commission_pct IS NOT NULL AND v_employee.salary <= 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_employee.commission_pct IS NULL AND v_employee.salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;

  DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: ' || v_total_potential);
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_course_name    courses.course_name%TYPE;
  v_max_students   courses.max_students%TYPE;
  v_enrolled_count NUMBER;
  v_status         VARCHAR2(50);
BEGIN
  SELECT course_name, max_students
  INTO   v_course_name, v_max_students
  FROM   courses
  WHERE  course_id = 103;

  SELECT COUNT(*)
  INTO   v_enrolled_count
  FROM   enrollments
  WHERE  course_id = 103;

  IF v_enrolled_count < v_max_students * 0.5 THEN
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled_count >= v_max_students * 0.5 AND v_enrolled_count <= v_max_students * 0.8 THEN
    v_status := 'Filling up, limited seats';
  ELSIF v_enrolled_count > v_max_students * 0.8 AND v_enrolled_count < v_max_students THEN
    v_status := 'Almost full, enroll soon';
  ELSE
    v_status := 'FULL, enrollment closed';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max_students);
  DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled_count);
  DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_student        students%ROWTYPE;
  v_age            NUMBER;
  v_enrollment_yr  NUMBER;
BEGIN
  SELECT * INTO v_student
  FROM students
  WHERE student_id = 1020;

  v_age           := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);
  v_enrollment_yr := EXTRACT(YEAR FROM v_student.enrollment_date);

  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;

  IF v_enrollment_yr = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || v_enrollment_yr);
  END IF;
END;
/

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_score          enrollments.score%TYPE;
  v_stored_grade   enrollments.grade%TYPE;
  v_computed_grade VARCHAR2(20);
BEGIN
  SELECT score, grade
  INTO   v_score, v_stored_grade
  FROM   enrollments
  WHERE  enrollment_id = 5;

  CASE
    WHEN v_score IS NULL THEN
      v_computed_grade := 'Not yet graded';
    WHEN v_score >= 90 THEN
      v_computed_grade := 'A';
    WHEN v_score >= 80 THEN
      v_computed_grade := 'B';
    WHEN v_score >= 70 THEN
      v_computed_grade := 'C';
    WHEN v_score >= 60 THEN
      v_computed_grade := 'D';
    ELSE
      v_computed_grade := 'F';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Score: ' || v_score);
  DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade);
  DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

  IF v_stored_grade = v_computed_grade THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored_grade || ', computed ' || v_computed_grade || ')');
  END IF;
END;
/

-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_department    departments%ROWTYPE;
  v_building_code VARCHAR2(50);
  v_budget_status VARCHAR2(30);
BEGIN
  SELECT * INTO v_department
  FROM departments
  WHERE department_name = 'Computer Science';

  CASE v_department.department_name
    WHEN 'Computer Science' THEN v_building_code := 'BLD-CS | ICT Wing';
    WHEN 'Mathematics'      THEN v_building_code := 'BLD-MT | Science Wing';
    WHEN 'Business'         THEN v_building_code := 'BLD-BS | Commerce Wing';
    WHEN 'Engineering'      THEN v_building_code := 'BLD-EN | Technical Wing';
    WHEN 'Psychology'       THEN v_building_code := 'BLD-PS | Humanities Wing';
    ELSE v_building_code := 'BLD-GN | General Wing';
  END CASE;

  v_budget_status := CASE
                        WHEN v_department.budget > 600000 THEN 'Well Funded'
                        WHEN v_department.budget >= 400000 THEN 'Adequately Funded'
                        ELSE 'Underfunded'
                      END;

  DBMS_OUTPUT.PUT_LINE('Department: ' || v_department.department_name);
  DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
  DBMS_OUTPUT.PUT_LINE('Budget: ' || v_department.budget);
  DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_employee    employees%ROWTYPE;
  v_rank_number NUMBER;
  v_rank_title  VARCHAR2(30);
BEGIN
  SELECT * INTO v_employee
  FROM employees
  WHERE employee_id = 14;

  CASE
    WHEN v_employee.job_title = 'Full Professor' THEN
      v_rank_number := 1; v_rank_title := 'Senior Academic';
    WHEN v_employee.job_title = 'Associate Professor' THEN
      v_rank_number := 2; v_rank_title := 'Mid Academic';
    WHEN v_employee.job_title = 'Assistant Professor' THEN
      v_rank_number := 3; v_rank_title := 'Junior Academic';
    WHEN v_employee.job_title LIKE '%Developer%' OR v_employee.job_title LIKE '%Engineer%' THEN
      v_rank_number := 4; v_rank_title := 'Technical Staff';
    WHEN v_employee.job_title LIKE '%Admin%' OR v_employee.job_title LIKE '%Coordinator%' THEN
      v_rank_number := 5; v_rank_title := 'Administrative Staff';
    ELSE
      v_rank_number := 6; v_rank_title := 'General Staff';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_number);
  DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);

  IF v_rank_number <= 2 AND v_employee.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/

-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_course_id      NUMBER := 101;
  v_course_name    courses.course_name%TYPE;
  v_credits        courses.credits%TYPE;
  v_total_credits  NUMBER := 0;
  v_total_tuition  NUMBER := 0;
  c_rate_per_credit CONSTANT NUMBER := 150000;
BEGIN
  LOOP
    SELECT course_name, credits
    INTO   v_course_name, v_credits
    FROM   courses
    WHERE  course_id = v_course_id;

    v_total_credits := v_total_credits + v_credits;
    v_total_tuition  := v_total_tuition + (v_credits * c_rate_per_credit);

    DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' ||
                          v_total_credits || ' credits | RWF ' || v_total_tuition);

    EXIT WHEN v_total_credits >= 15;

    v_course_id := v_course_id + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Final Total: ' || v_total_credits || ' credits, RWF ' || v_total_tuition);
  DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || ROUND(v_total_tuition / v_total_credits, 2));
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  CURSOR c_cs_employees IS
    SELECT * FROM employees WHERE department = 'Computer Science';

  v_employee        employees%ROWTYPE;
  v_total_employees NUMBER := 0;
  v_total_salary     NUMBER := 0;
  v_high_earners      NUMBER := 0;
  v_low_earners       NUMBER := 0;
  v_highest_salary    NUMBER := 0;
  v_highest_paid_name VARCHAR2(100);
BEGIN
  OPEN c_cs_employees;
  FETCH c_cs_employees INTO v_employee;

  WHILE c_cs_employees%FOUND LOOP
    v_total_employees := v_total_employees + 1;
    v_total_salary     := v_total_salary + v_employee.salary;

    IF v_employee.salary > 75000 THEN
      v_high_earners := v_high_earners + 1;
    END IF;

    IF v_employee.salary < 65000 THEN
      v_low_earners := v_low_earners + 1;
    END IF;

    IF v_employee.salary > v_highest_salary THEN
      v_highest_salary    := v_employee.salary;
      v_highest_paid_name := v_employee.first_name || ' ' || v_employee.last_name;
    END IF;

    FETCH c_cs_employees INTO v_employee;
  END LOOP;

  CLOSE c_cs_employees;

  DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || v_total_salary);
  DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || ROUND(v_total_salary / v_total_employees, 2));
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_paid_name || ' - RWF ' || v_highest_salary);
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  v_name              students.first_name%TYPE;
  v_full_name         VARCHAR2(100);
  v_gpa               students.gpa%TYPE;
  v_enrollment_count  NUMBER;
  v_performance_label VARCHAR2(30);
  v_load_label        VARCHAR2(20);
  v_students_printed  NUMBER := 0;

  v_summa_count   NUMBER := 0;
  v_magna_count   NUMBER := 0;
  v_cum_count     NUMBER := 0;
  v_satis_count   NUMBER := 0;
  v_probation_cnt NUMBER := 0;
BEGIN
  FOR v_student_id IN 1001..1010 LOOP
    SELECT first_name || ' ' || last_name, gpa
    INTO   v_full_name, v_gpa
    FROM   students
    WHERE  student_id = v_student_id;

    SELECT COUNT(*)
    INTO   v_enrollment_count
    FROM   enrollments
    WHERE  student_id = v_student_id;

    CASE
      WHEN v_gpa >= 3.9 THEN v_performance_label := 'Summa Cum Laude'; v_summa_count := v_summa_count + 1;
      WHEN v_gpa >= 3.7 THEN v_performance_label := 'Magna Cum Laude'; v_magna_count := v_magna_count + 1;
      WHEN v_gpa >= 3.5 THEN v_performance_label := 'Cum Laude'; v_cum_count := v_cum_count + 1;
      WHEN v_gpa >= 3.0 THEN v_performance_label := 'Satisfactory'; v_satis_count := v_satis_count + 1;
      ELSE v_performance_label := 'Probation'; v_probation_cnt := v_probation_cnt + 1;
    END CASE;

    CASE
      WHEN v_enrollment_count <= 1 THEN v_load_label := 'Under-enrolled';
      WHEN v_enrollment_count <= 3 THEN v_load_label := 'Normal Load';
      ELSE v_load_label := 'Full Load';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('ID:' || v_student_id || ' | ' || v_full_name || ' | GPA:' ||
                          v_gpa || ' | ' || v_performance_label || ' | ' || v_load_label);

    v_students_printed := v_students_printed + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_students_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa_count);
  DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna_count);
  DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_count);
  DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satis_count);
  DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation_cnt);
END;
/

-- ===========================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

SET SERVEROUTPUT ON

DECLARE
  -- Step 1: Profile
  v_employee       employees%ROWTYPE;
  v_years_service  NUMBER;
  v_service_status VARCHAR2(20);

  -- Step 2: Salary Analysis
  -- Pay grade bands I designed (none given in the brief):
  -- Grade 1: < 55,000 | Grade 2: 55,000-69,999 | Grade 3: 70,000-84,999
  -- Grade 4: 85,000-99,999 | Grade 5: >= 100,000
  v_pay_grade       NUMBER;
  v_raise_status    VARCHAR2(30);
  v_proposed_salary NUMBER;

  -- Step 3: Department Summary
  CURSOR c_dept_colleagues IS
    SELECT * FROM employees WHERE department = v_employee.department;
  v_colleague          employees%ROWTYPE;
  v_colleague_count    NUMBER := 0;
  v_dept_highest_salary NUMBER := 0;
  v_earning_more_count NUMBER := 0;
BEGIN
  -- Step 1: Profile
  SELECT * INTO v_employee
  FROM employees
  WHERE employee_id = 5;

  v_years_service := MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12;

  IF v_years_service < 2 THEN
    v_service_status := 'Probationary';
  ELSIF v_years_service <= 5 THEN
    v_service_status := 'Confirmed';
  ELSE
    v_service_status := 'Senior Staff';
  END IF;

  -- Step 2: Salary Analysis
  CASE
    WHEN v_employee.salary < 55000 THEN v_pay_grade := 1;
    WHEN v_employee.salary < 70000 THEN v_pay_grade := 2;
    WHEN v_employee.salary < 85000 THEN v_pay_grade := 3;
    WHEN v_employee.salary < 100000 THEN v_pay_grade := 4;
    ELSE v_pay_grade := 5;
  END CASE;

  IF v_years_service > 3 AND v_employee.salary < 85000 THEN
    v_raise_status    := 'Raise recommended';
    v_proposed_salary := v_employee.salary * 1.10;
  ELSE
    v_raise_status    := 'No raise due';
    v_proposed_salary := v_employee.salary;
  END IF;

  -- Step 3: Department Summary
  FOR v_colleague IN c_dept_colleagues LOOP
    IF v_colleague.employee_id != v_employee.employee_id THEN
      v_colleague_count := v_colleague_count + 1;
    END IF;

    IF v_colleague.salary > v_dept_highest_salary THEN
      v_dept_highest_salary := v_colleague.salary;
    END IF;

    IF v_colleague.employee_id != v_employee.employee_id AND v_colleague.salary > v_employee.salary THEN
      v_earning_more_count := v_earning_more_count + 1;
    END IF;
  END LOOP;

  -- Step 4: Report
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_employee.first_name || ' ' || v_employee.last_name || ' (ID: ' || v_employee.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_employee.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || ROUND(v_years_service, 1));
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_employee.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, '999,999'));
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleague_count);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_highest_salary, '999,999'));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earning_more_count);
  DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ===========================================
-- TASK G1: SQL Equivalent of E2 Report
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

-- One plain SQL query returning the same figures as the E2 PL/SQL
-- WHILE loop report. A WITH clause first finds the department's max
-- salary once, then the main query uses aggregates (COUNT, SUM, AVG)
-- for the totals, SUM(CASE...) for conditional counts, and a join
-- back to the max-salary row to get the highest earner's name.
WITH dept_max AS (
    SELECT MAX(salary) AS max_salary
    FROM employees
    WHERE department = 'Computer Science'
)
SELECT COUNT(*) AS total_employees,
       SUM(e.salary) AS total_salary_bill,
       ROUND(AVG(e.salary), 2) AS average_salary,
       SUM(CASE WHEN e.salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
       SUM(CASE WHEN e.salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
       MAX(CASE WHEN e.salary = dm.max_salary THEN e.first_name || ' ' || e.last_name END) AS highest_paid_name,
       dm.max_salary AS highest_paid_salary
FROM employees e
CROSS JOIN dept_max dm
WHERE e.department = 'Computer Science'
GROUP BY dm.max_salary;