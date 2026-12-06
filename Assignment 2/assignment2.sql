NAMES:MURISA FRANCINE
ID:20252SEN235

-- SECTION A: SQL RECAP


-- A1(a)
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id) AS number_of_employees,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS number_of_courses
FROM departments d
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- A1(b)
SELECT d.department_name,
       d.budget,
       SUM(e.salary) AS total_salary_bill,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
  ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;


-- SECTION B: VARIABLES, %TYPE, %ROWTYPE, DBMS_OUTPUT


-- B1
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits     NUMBER(1) := 4;
    v_semester    DATE := DATE '2024-09-01';
    v_heavy       BOOLEAN;
BEGIN
    v_heavy := (v_credits >= 3);
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester, 'DD-MON-RR'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' ||
        CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/

-- B2
DECLARE
    v_name         courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
      INTO v_name, v_instructor, v_credits, v_max_students
      FROM courses
     WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/

-- B3
DECLARE
    v_emp employees%ROWTYPE;
    v_years NUMBER;
BEGIN
    SELECT *
      INTO v_emp
      FROM employees
     WHERE employee_id = 22;

    v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
    DBMS_OUTPUT.PUT_LINE('Complete Years of Service: ' || v_years);
END;
/
-- SECTION C: IF / ELSIF / ELSE


-- C1
DECLARE
    v_emp employees%ROWTYPE;
    v_total NUMBER;
BEGIN
    SELECT *
      INTO v_emp
      FROM employees
     WHERE employee_id = 1;

    IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_total := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' ||
                         TO_CHAR(v_total, '999,999,990.00'));
END;
/

-- C2
DECLARE
    v_course courses%ROWTYPE;
    v_enrolled NUMBER;
    v_status VARCHAR2(60);
BEGIN
    SELECT *
      INTO v_course
      FROM courses
     WHERE course_id = 103;

    SELECT COUNT(*)
      INTO v_enrolled
      FROM enrollments
     WHERE course_id = 103;

    IF v_enrolled < v_course.max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled <= v_course.max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled < v_course.max_students THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_course.max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability: ' || v_status);
END;
/

-- C3
DECLARE
    v_dob students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_name students.first_name%TYPE;
    v_age NUMBER;
BEGIN
    SELECT first_name, date_of_birth, enrollment_date
      INTO v_name, v_dob, v_enrollment_date
      FROM students
     WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);
    DBMS_OUTPUT.PUT_LINE('Student: ' || v_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    IF v_enrollment_date >= DATE '2023-01-01'
       AND v_enrollment_date < DATE '2024-01-01' THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_enrollment_date));
    END IF;
END;
/


-- SECTION D: CASE


-- D1
DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade
      INTO v_score, v_stored_grade
      FROM enrollments
     WHERE enrollment_id = 5;

    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);
    IF NVL(v_stored_grade, '#') = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' ||
            NVL(v_stored_grade, 'NULL') || ', computed ' || v_computed_grade || ')');
    END IF;
END;
/

-- D2
DECLARE
    v_dept departments%ROWTYPE;
    v_building VARCHAR2(50);
    v_budget_status VARCHAR2(30);
BEGIN
    SELECT *
      INTO v_dept
      FROM departments
     WHERE department_name = 'Computer Science';

    v_building :=
        CASE v_dept.department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    v_budget_status :=
        CASE
            WHEN v_dept.budget > 600000 THEN 'Well Funded'
            WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building: ' || v_building);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

-- D3
DECLARE
    v_emp employees%ROWTYPE;
    v_rank NUMBER;
    v_rank_title VARCHAR2(30);
BEGIN
    SELECT *
      INTO v_emp
      FROM employees
     WHERE employee_id = 14;

    CASE
        WHEN v_emp.job_title = 'Full Professor' THEN
            v_rank := 1; v_rank_title := 'Senior Academic';
        WHEN v_emp.job_title = 'Associate Professor' THEN
            v_rank := 2; v_rank_title := 'Mid Academic';
        WHEN v_emp.job_title = 'Assistant Professor' THEN
            v_rank := 3; v_rank_title := 'Junior Academic';
        WHEN v_emp.job_title LIKE '%Developer%'
          OR v_emp.job_title LIKE '%Engineer%' THEN
            v_rank := 4; v_rank_title := 'Technical Staff';
        WHEN v_emp.job_title LIKE '%Admin%'
          OR v_emp.job_title LIKE '%Coordinator%' THEN
            v_rank := 5; v_rank_title := 'Administrative Staff';
        ELSE
            v_rank := 6; v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999,990'));

    IF v_rank <= 2 AND v_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/

-- SECTION E: LOOPS


-- E1
DECLARE
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;
    v_id NUMBER := 101;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    c_rate CONSTANT NUMBER := 150000;
BEGIN
    LOOP
        SELECT course_name, credits
          INTO v_course_name, v_credits
          FROM courses
         WHERE course_id = v_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * c_rate);

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits ||
            ') | Total: ' || v_total_credits || ' credits | RWF ' ||
            TO_CHAR(v_total_tuition, '999,999,990'));

        EXIT WHEN v_total_credits >= 15;
        v_id := v_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Final Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Tuition: RWF ' ||
                         TO_CHAR(v_total_tuition, '999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' ||
        TO_CHAR(v_total_tuition / v_total_credits, '999,999,990'));
END;
/

-- E2
DECLARE
    CURSOR c_emp IS
        SELECT employee_id, first_name, last_name, salary
          FROM employees
         WHERE department = 'Computer Science'
         ORDER BY employee_id;
    TYPE t_emp_tab IS TABLE OF c_emp%ROWTYPE;
    v_emps t_emp_tab;
    v_i PLS_INTEGER := 1;
    v_count NUMBER := 0;
    v_total NUMBER := 0;
    v_high NUMBER := 0;
    v_low NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_highest_name VARCHAR2(200);
BEGIN
    OPEN c_emp;
    FETCH c_emp BULK COLLECT INTO v_emps;
    CLOSE c_emp;

    WHILE v_i <= v_emps.COUNT LOOP
        v_count := v_count + 1;
        v_total := v_total + v_emps(v_i).salary;

        IF v_emps(v_i).salary > 75000 THEN
            v_high := v_high + 1;
        END IF;
        IF v_emps(v_i).salary < 65000 THEN
            v_low := v_low + 1;
        END IF;
        IF v_emps(v_i).salary > v_highest_salary THEN
            v_highest_salary := v_emps(v_i).salary;
            v_highest_name := v_emps(v_i).first_name || ' ' || v_emps(v_i).last_name;
        END IF;
        v_i := v_i + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total, '999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||
        TO_CHAR(CASE WHEN v_count = 0 THEN 0 ELSE v_total / v_count END,
                '999,999,990.00'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || NVL(v_highest_name, 'N/A') ||
        ' - RWF ' || TO_CHAR(v_highest_salary, '999,999,990'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- E3
DECLARE
    v_name students.first_name%TYPE;
    v_gpa students.gpa%TYPE;
    v_enrollments NUMBER;
    v_performance VARCHAR2(30);
    v_load VARCHAR2(20);
    v_printed NUMBER := 0;
    v_summa NUMBER := 0;
    v_magna NUMBER := 0;
    v_cum NUMBER := 0;
    v_satisfactory NUMBER := 0;
    v_probation NUMBER := 0;
BEGIN
    FOR i IN 1001..1010 LOOP
        SELECT first_name || ' ' || last_name, gpa
          INTO v_name, v_gpa
          FROM students
         WHERE student_id = i;

        SELECT COUNT(*)
          INTO v_enrollments
          FROM enrollments
         WHERE student_id = i;

        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

        v_load :=
            CASE
                WHEN v_enrollments <= 1 THEN 'Under-enrolled'
                WHEN v_enrollments <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

        DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || RPAD(v_name, 20) ||
            ' | GPA:' || TO_CHAR(v_gpa, '0.0') || ' | ' ||
            RPAD(v_performance, 20) || ' | ' || v_load);

        v_printed := v_printed + 1;
        CASE v_performance
            WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
            WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
            WHEN 'Cum Laude' THEN v_cum := v_cum + 1;
            WHEN 'Satisfactory' THEN v_satisfactory := v_satisfactory + 1;
            ELSE v_probation := v_probation + 1;
        END CASE;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
END;
/

-- SECTION F: COMBINED CHALLENGE

-- F1
DECLARE
    v_emp employees%ROWTYPE;
    v_years NUMBER;
    v_service_status VARCHAR2(20);
    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(30);
    v_proposed_salary NUMBER;
    v_colleagues NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_more_than_tom NUMBER := 0;
BEGIN
    SELECT *
      INTO v_emp
      FROM employees
     WHERE employee_id = 5;

    v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    -- Pay bands: 1 < 50,000; 2 = 50,000-69,999;
    -- 3 = 70,000-89,999; 4 = 90,000-109,999; 5 >= 110,000.
    v_pay_grade :=
        CASE
            WHEN v_emp.salary < 50000 THEN 1
            WHEN v_emp.salary < 70000 THEN 2
            WHEN v_emp.salary < 90000 THEN 3
            WHEN v_emp.salary < 110000 THEN 4
            ELSE 5
        END;

    IF v_years > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_emp.salary;
    END IF;

    FOR r IN (
        SELECT employee_id, salary
          FROM employees
         WHERE department = v_emp.department
    ) LOOP
        IF r.employee_id <> v_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;
            IF r.salary > v_emp.salary THEN
                v_more_than_tom := v_more_than_tom + 1;
            END IF;
        END IF;
        IF r.salary > v_highest_salary THEN
            v_highest_salary := r.salary;
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('       EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('       AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' ||
        v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-RR') ||
        ' | Years of Service: ' || TO_CHAR(v_years, '990.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999,990') ||
        ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, '999,999,990'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' ||
        TO_CHAR(v_highest_salary, '999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_more_than_tom);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- SECTION G: SQL


-- G1
SELECT COUNT(*) AS total_employees,
       NVL(SUM(salary), 0) AS total_salary_bill,
       NVL(ROUND(AVG(salary), 2), 0) AS average_salary,
       SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
       SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
       MAX(first_name || ' ' || last_name)
           KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid_employee,
       MAX(salary) AS highest_salary
FROM employees
WHERE department = 'Computer Science';


