
 Course: INSY 8311 - Database Development with PL/SQL[cite: 2]
Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)[cite: 2]
NAMES :INEMA MARIE MERVEILLE
ID:29137


SECTION A: 

TASK A1(a): Department Summary SQL
Explanation: Uses LEFT JOIN for employees and a correlated subquery for courses to prevent Cartesian product duplication.
SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS num_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS average_salary,
    (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

TASK A1(b):
Explanation: Aggregates salaries per department and filters using HAVING where total salary exceeds the budget.
SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    (SUM(e.salary) - d.budget) AS amount_over_budget
FROM departments d
JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;


 SECTION B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT


 TASK B1:
 Explanation: Declares variables with explicit types, converts BOOLEAN to text for DBMS_OUTPUT.
DECLARE
    v_course_name    VARCHAR2(100) := 'Database Management Systems';
    v_credits        NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course   BOOLEAN := (v_credits >= 3);
    v_heavy_text     VARCHAR2(5);
BEGIN
    IF v_heavy_course THEN
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

TASK B2: 
 Explanation: Uses %TYPE attribute to safely fetch course attributes and checks seat capacity.
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor  courses.instructor%TYPE;
    v_credits     courses.credits%TYPE;
    v_max_stud    courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_stud
    FROM courses
    WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_stud);

    IF v_max_stud <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course ID 110 not found.');
END;
/

TASK B3: 
 Explanation: Fetches a complete record using %ROWTYPE and calculates service duration.
DECLARE
    v_emp          employees%ROWTYPE;
    v_hire_year    NUMBER;
    v_years_worked NUMBER;
BEGIN
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 22;

    v_hire_year    := EXTRACT(YEAR FROM v_emp.hire_date);
    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee ID 22 not found.');
END;
/

SECTION C: IF/ELSIF/ELSE ConditionAL

TASK C1: Explanation: Evaluates commission and salary tiers using IF/ELSIF/ELSE logic.
DECLARE
    v_salary employees.salary%TYPE;
    v_comm   employees.commission_pct%TYPE;
    v_total  NUMBER;
BEGIN
    SELECT salary, commission_pct
    INTO v_salary, v_comm
    FROM employees
    WHERE employee_id = 1;

    IF v_comm IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_comm IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_comm IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_total := v_salary + (v_salary * NVL(v_comm, 0));
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || TO_CHAR(v_total, '999,999'));
END;
/

 TASK C2:
 Explanation: Counts enrollments dynamically and categorizes course availability status.
DECLARE
    v_cname    courses.course_name%TYPE;
    v_max_stud courses.max_students%TYPE;
    v_enrolled NUMBER;
BEGIN
    SELECT c.course_name, c.max_students, COUNT(e.student_id)
    INTO v_cname, v_max_stud, v_enrolled
    FROM courses c
    LEFT JOIN enrollments e ON c.course_id = e.course_id
    WHERE c.course_id = 103
    GROUP BY c.course_name, c.max_students;

    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_cname);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_stud);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);

    IF v_enrolled < v_max_stud * 0.5 THEN
        DBMS_OUTPUT.PUT_LINE('Availability Status: Open, plenty of seats available');
    ELSIF v_enrolled BETWEEN v_max_stud * 0.5 AND v_max_stud * 0.8 THEN
        DBMS_OUTPUT.PUT_LINE('Availability Status: Filling up, limited seats');
    ELSIF v_enrolled > v_max_stud * 0.8 AND v_enrolled < v_max_stud THEN
        DBMS_OUTPUT.PUT_LINE('Availability Status: Almost full, enroll soon');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Availability Status: FULL, enrollment closed');
    END IF;
END;
/

 TASK C3:
 Explanation: Calculates exact age via MONTHS_BETWEEN and checks cohort enrollment year.
DECLARE
    v_dob         students.date_of_birth%TYPE;
    v_enroll_date students.enrollment_date%TYPE;
    v_age         NUMBER;
    v_enroll_year NUMBER;
BEGIN
    SELECT date_of_birth, enrollment_date
    INTO v_dob, v_enroll_date
    FROM students
    WHERE student_id = 1020;

    v_age         := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);
    v_enroll_year := EXTRACT(YEAR FROM v_enroll_date);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age BETWEEN 18 AND 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    IF v_enroll_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || v_enroll_year);
    END IF;
END;
/

 SECTION D: CASE Statements and Expressions

TASK D1:
Explanation: Uses a searched CASE statement to convert numeric scores to letter grades.
DECLARE
    v_score        enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_comp_grade   VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    v_comp_grade := CASE
        WHEN v_score >= 90 THEN 'A'
        WHEN v_score >= 80 THEN 'B'
        WHEN v_score >= 70 THEN 'C'
        WHEN v_score >= 60 THEN 'D'
        WHEN v_score < 60 THEN 'F'
        ELSE 'Not yet graded'
    END;

    IF NVL(v_stored_grade, 'X') = NVL(v_comp_grade, 'Y') THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_comp_grade || ')');
    END IF;
END;
/

 TASK D2:
Explanation: Assigns building codes via simple CASE and budget statuses via CASE expression.
DECLARE
    v_dname  departments.department_name%TYPE;
    v_budget departments.budget%TYPE;
    v_bld    VARCHAR2(100);
    v_status VARCHAR2(50);
BEGIN
    SELECT department_name, budget
    INTO v_dname, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

    v_bld := CASE v_dname
        WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
        WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
        WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
        WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
        WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
        ELSE 'BLD-GN | General Wing'
    END;

    v_status := CASE
        WHEN v_budget > 600000 THEN 'Well Funded'
        WHEN v_budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
        ELSE 'Underfunded'
    END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dname);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_bld);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_status);
END;
/

TASK D3:
Explanation: Evaluates job titles with searched CASE conditions and evaluates promotion criteria.
DECLARE
    v_name   VARCHAR2(100);
    v_title  employees.job_title%TYPE;
    v_salary employees.salary%TYPE;
    v_rank   NUMBER;
    v_rtitle VARCHAR2(50);
BEGIN
    SELECT first_name || ' ' || last_name, job_title, salary
    INTO v_name, v_title, v_salary
    FROM employees
    WHERE employee_id = 14;

    IF v_title = 'Full Professor' THEN
        v_rank := 1; v_rtitle := 'Senior Academic';
    ELSIF v_title = 'Associate Professor' THEN
        v_rank := 2; v_rtitle := 'Mid Academic';
    ELSIF v_title = 'Assistant Professor' THEN
        v_rank := 3; v_rtitle := 'Junior Academic';
    ELSIF INSTR(v_title, 'Developer') > 0 OR INSTR(v_title, 'Engineer') > 0 THEN
        v_rank := 4; v_rtitle := 'Technical Staff';
    ELSIF INSTR(v_title, 'Admin') > 0 OR INSTR(v_title, 'Coordinator') > 0 THEN
        v_rank := 5; v_rtitle := 'Administrative Staff';
    ELSE
        v_rank := 6; v_rtitle := 'General Staff';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Employee Name: ' || v_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rtitle);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_salary, '999,999'));

    IF v_rank <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/


 SECTION E: Loops

TASK E1:
Explanation: Uses a basic LOOP to add credits incrementally until reaching 15 credits.
DECLARE
    v_cid         courses.course_id%TYPE := 101;
    v_cname       courses.course_name%TYPE;
    v_credits     courses.credits%TYPE;
    v_tot_cred    NUMBER := 0;
    v_tot_tuition NUMBER := 0;
    CONSTANT NUMBER v_tuition_per_cred := 150000;
    v_count       NUMBER := 0;
BEGIN
    LOOP
        BEGIN
            SELECT course_name, credits
            INTO v_cname, v_credits
            FROM courses
            WHERE course_id = v_cid;

            v_tot_cred    := v_tot_cred + v_credits;
            v_tot_tuition := v_tot_cred * v_tuition_per_cred;

            DBMS_OUTPUT.PUT_LINE('Added: ' || v_cname || ' (' || v_credits || ')  Total: ' || v_tot_cred || ' credits | RWF ' || TO_CHAR(v_tot_tuition, '999,999'));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;

        EXIT WHEN v_tot_cred >= 15;
        v_cid   := v_cid + 1;
        v_count := v_count + 1;
        EXIT WHEN v_count > 30;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-----------------------------');
    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_tot_cred);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_tot_tuition, '999,999'));
    IF v_tot_cred > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Cost Per Credit: RWF ' || TO_CHAR(v_tot_tuition / v_tot_cred, '999,999'));
    END IF;
END;
/

 TASK E2:  Explanation: Uses an explicit cursor with a WHILE loop to process Computer Science employee salaries.
DECLARE
    CURSOR c_emp IS 
        SELECT first_name || ' ' || last_name AS full_name, salary 
        FROM employees 
        WHERE department = 'Computer Science';
    
    v_emp_rec   c_emp%ROWTYPE;
    v_count     NUMBER := 0;
    v_tot_sal   NUMBER := 0;
    v_high_earn NUMBER := 0;
    v_low_earn  NUMBER := 0;
    v_max_sal   NUMBER := -1;
    v_max_name  VARCHAR2(100) := '';
    v_avg_sal   NUMBER := 0;
BEGIN
    OPEN c_emp;
    LOOP
        FETCH c_emp INTO v_emp_rec;
        EXIT WHEN c_emp%NOTFOUND;

        v_count   := v_count + 1;
        v_tot_sal := v_tot_sal + v_emp_rec.salary;

        IF v_emp_rec.salary > 75000 THEN
            v_high_earn := v_high_earn + 1;
        END IF;

        IF v_emp_rec.salary < 65000 THEN
            v_low_earn := v_low_earn + 1;
        END IF;

        IF v_emp_rec.salary > v_max_sal THEN
            v_max_sal  := v_emp_rec.salary;
            v_max_name := v_emp_rec.full_name;
        END IF;
    END LOOP;
    CLOSE c_emp;

    IF v_count > 0 THEN
        v_avg_sal := v_tot_sal / v_count;
    END IF;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_tot_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_avg_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earn);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earn);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_max_name || ' RWF ' || TO_CHAR(v_max_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

TASK E3: 
Explanation: Iterates student IDs 1001-1010 using a numeric FOR loop and tallies performance ratings.
DECLARE
    v_name          VARCHAR2(100);
    v_gpa           students.gpa%TYPE;
    v_enroll_count  NUMBER;
    v_perf_label    VARCHAR2(30);
    v_load_label    VARCHAR2(30);
    v_total_printed NUMBER := 0;
    
    TYPE t_perf_counts IS TABLE OF NUMBER INDEX BY VARCHAR2(50);
    v_counts        t_perf_counts;
    idx             VARCHAR2(50);
BEGIN
    FOR id IN 1001..1010 LOOP
        BEGIN
            SELECT first_name || ' ' || last_name, gpa
            INTO v_name, v_gpa
            FROM students
            WHERE student_id = id;

            SELECT COUNT(*)
            INTO v_enroll_count
            FROM enrollments
            WHERE student_id = id;

            v_perf_label := CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

            v_load_label := CASE
                WHEN v_enroll_count <= 1 THEN 'Under-enrolled'
                WHEN v_enroll_count <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

            IF v_counts.EXISTS(v_perf_label) THEN
                v_counts(v_perf_label) := v_counts(v_perf_label) + 1;
            ELSE
                v_counts(v_perf_label) := 1;
            END;

            v_total_printed := v_total_printed + 1;

            DBMS_OUTPUT.PUT_LINE('ID:' || id || ' | ' || v_name || ' | GPA:' || v_gpa || ' | ' || v_perf_label || ' | ' || v_load_label);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students Printed: ' || v_total_printed);
    DBMS_OUTPUT.PUT_LINE('Counts per Performance Label:');
    
    idx := v_counts.FIRST;
    WHILE idx IS NOT NULL LOOP
        DBMS_OUTPUT.PUT_LINE(' - ' || idx || ': ' || v_counts(idx));
        idx := v_counts.NEXT(idx);
    END LOOP;
END;
/


SECTION F: 

TASK F1: Explanation: Combines row fetching (%ROWTYPE), service checks, pay grades, and department analysis.
DECLARE
    v_emp            employees%ROWTYPE;
    v_years_service  NUMBER;
    v_service_status VARCHAR2(30);
    v_pay_grade      NUMBER;
    v_raise_status   VARCHAR2(50);
    v_prop_salary    NUMBER;
    
    v_colleagues     NUMBER := 0;
    v_dept_max_sal   NUMBER := 0;
    v_higher_count   NUMBER := 0;
BEGIN
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 5;

    v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service BETWEEN 2 AND 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    Pay Grades: 1:<50k, 2:50k-70k, 3:70k-90k, 4:90k-110k, 5:>110k
    v_pay_grade := CASE
        WHEN v_emp.salary < 50000 THEN 1
        WHEN v_emp.salary BETWEEN 50000 AND 69999 THEN 2
        WHEN v_emp.salary BETWEEN 70000 AND 89999 THEN 3
        WHEN v_emp.salary BETWEEN 90000 AND 109999 THEN 4
        ELSE 5
    END;

    IF v_years_service > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_prop_salary  := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_prop_salary  := v_emp.salary;
    END IF;

    FOR col_rec IN (SELECT employee_id, salary FROM employees WHERE department = v_emp.department) LOOP
        IF col_rec.employee_id <> v_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;
            IF col_rec.salary > v_emp.salary THEN
                v_higher_count := v_higher_count + 1;
            END IF;
        END IF;
        
        IF col_rec.salary > v_dept_max_sal THEN
            v_dept_max_sal := col_rec.salary;
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' Years of Service: ' || ROUND(v_years_service, 1));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_prop_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_higher_count);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/



 SECTION G: SQL


 TASK G1:
 Explanation: Aggregates statistics using pure SQL functions (SUM, AVG, CASE aggregations, KEEP DENSE_RANK).
SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid_name,
    MAX(salary) AS highest_salary
FROM employees
WHERE department = 'Computer Science';

