
## What I did, What I learned, and my challenges

### What I did
I successfully wrote and tested all the required SQL queries and PL/SQL anonymous blocks against our database schema. i used `DBMS_OUTPUT.PUT_LINE` 
to print clean, formatted results to ensure everything operates exactly as required by the assignment guidelines.

### What i learned
* **The Multi-Table Join Trap:i learned why joining multiple independent tables (like `EMPLOYEES` and `COURSES`) directly to the `DEPARTMENTS` table 
inside a single query returns completely wrong counts. it creates a duplicate multiplier effect. using a correlated subquery for counting elements like
courses keeps the rows accurate.

* **Variable Anchoring with %TYPE and %ROWTYPE:instead of guessing data types, anchoring variables to table columns using `%TYPE` or matching whole rows 
with `%ROWTYPE` makes code dynamic and prevents compilation runtime crashes.

* **Dynamic CASE & Conditional Logic:** i learned how to combine simple `CASE` structures to map text categories (like building codes) alongside searched 
`CASE` statements to perform logical range checks (like grading scales and budget sizes).

### My Challenges
* handling the division calculations inside Task C2 required extra care to prevent runtime database failures. i resolved this by adding custom exception handlers 
for `no_data_found` and `ZERO_DIVIDE`.

* Making sure all columns aligned properly with the table definition fields required careful spelling verification to avoid "invalid identifier" warnings in the
 code editor.


## SQL Codes & Expected Test Results

### SECTION A: Plain SQL Recap

#### A1: Department Overview Report
     sql
SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    COALESCE(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(COALESCE(AVG(e.salary), 0), 2) AS average_salary,
    (
        SELECT COUNT(*) 
        FROM COURSES c 
        WHERE c.department = d.department_name
    ) AS number_of_courses
FROM DEPARTMENTS d
LEFT JOIN EMPLOYEES e 
  ON d.department_name = e.department
GROUP BY d.department_name, d.location;

Result:Shows every department name, location, employee totals, salary metrics, and class offers. Departments with no employees or courses display a clean `0`.

#### A2: Over-Budget Departments Check
sql
SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    (SUM(e.salary) - d.budget) AS amount_over_budget
FROM DEPARTMENTS d
JOIN EMPLOYEES e 
  ON d.department_name = e.department
GROUP BY 
    d.department_name, 
    d.budget
HAVING 
    SUM(e.salary) > d.budget;

 Result:Filters out and lists only the specific department rows where the total salary bill exceeds the set budget limit.



### SECTION B: Variables, %TYPE, and %ROWTYPE

#### B1: Variables and DBMS_OUTPUT Formatting

      sql

SET SERVEROUTPUT ON;

DECLARE
    v_course_name VARCHAR2(100) := 'Database Systems';
    v_credits     NUMBER(1)     := 4;
    v_start_date  DATE          := DATE '2024-09-01';
    v_is_heavy    BOOLEAN;
BEGIN
    IF v_credits >= 3 THEN
        v_is_heavy := TRUE;
    ELSE
        v_is_heavy := FALSE;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course Name  : ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits      : ' || TO_CHAR(v_credits));
    DBMS_OUTPUT.PUT_LINE('Start Date   : ' || TO_CHAR(v_start_date, 'YYYY-MM-DD'));
    DBMS_OUTPUT.PUT_LINE('Credits >= 3 : ' || CASE WHEN v_is_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/

Result:Prints the initialized course data. the `BOOLEAN` variable converts cleanly into text output using a `CASE` expression.

#### B2: Fetching Course Details via %TYPE

          sql
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_students
    FROM courses
    WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/

Result:displays the details for course ID 110. if capacity is 25 or below, it prints the low seats warning string.

#### B3: Fetching Complete Rows via %ROWTYPE

          sql
DECLARE
    v_emp employees%ROWTYPE;
    v_years NUMBER;
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 22;

    v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years);
END;
/

Result: fetches and displays all column parameters for employee 22, including a calculated total for complete years worked.



### SECTION C: IF / ELSIF / ELSE Conditions

#### C1: Employee Commission Tier Checker

           sql
DECLARE
  v_emp_id       employees.employee_id%TYPE := 1;
  v_first_name   employees.first_name%TYPE;
  v_last_name    employees.last_name%TYPE;
  v_salary       employees.salary%TYPE;
  v_comm_pct     employees.commission_pct%TYPE;
  v_total_earn   NUMBER;
BEGIN
  SELECT first_name, last_name, salary, commission_pct
  INTO v_first_name, v_last_name, v_salary, v_comm_pct
  FROM employees
  WHERE employee_id = v_emp_id;

  IF v_comm_pct IS NOT NULL AND v_comm_pct > 0.20 THEN
    DBMS_OUTPUT.PUT_LINE(v_first_name || ' ' || v_last_name || ' has a high commission rate.');
  ELSIF v_comm_pct IS NOT NULL AND v_comm_pct <= 0.20 THEN
    DBMS_OUTPUT.PUT_LINE(v_first_name || ' ' || v_last_name || ' has a standard commission rate.');
  ELSE
    DBMS_OUTPUT.PUT_LINE(v_first_name || ' ' || v_last_name || ' receives no commission.');
  END IF;

  IF v_salary > 10000 THEN
    DBMS_OUTPUT.PUT_LINE('Salary threshold exceeded: High salary tier.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Salary is within standard tier.');
  END IF;

  v_total_earn := v_salary + (v_salary * NVL(v_comm_pct, 0));
  DBMS_OUTPUT.PUT_LINE('Total potential earnings for ' || v_first_name || ': ' || v_total_earn);
END;
/

 Result:checks commission levels and base salary ranges for employee 1, then computes their final estimated potential earnings.

#### C2: Course Seat Availability & Exception Guard

       sql

DECLARE
    v_course_id   NUMBER := 103;
    v_course_name VARCHAR2(100);
    v_capacity    NUMBER;
    v_enrolled    NUMBER;
    v_percentage  NUMBER;
    v_status      VARCHAR2(30);
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_capacity
    FROM courses
    WHERE course_id = v_course_id;

    SELECT COUNT(*) INTO v_enrolled
    FROM enrollments WHERE course_id = v_course_id;

    v_percentage := (v_enrolled / v_capacity) * 100;

    IF v_percentage >= 100 THEN
        v_status := 'Course is Full';
    ELSIF v_percentage >= 80 THEN
        v_status := 'Course is Nearly Full';
    ELSE
        v_status := 'Course is Available';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled || '/' || v_capacity);
    DBMS_OUTPUT.PUT_LINE('Percentage: ' || ROUND(v_percentage, 2) || '%');
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course ID ' || v_course_id || ' was not found.');
    WHEN ZERO_DIVIDE THEN
        DBMS_OUTPUT.PUT_LINE('Error: Maximum students cannot be zero.');
END;
/

Result:Pulls active registration rates for course 103 and labels the capacity status. safely avoids app crashes using exception blocks.

#### C3: Student Age Bracket & Cohort Identifier

      sql

DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_dob students.date_of_birth%TYPE;
    v_enroll_date students.enrollment_date%TYPE;
    v_age NUMBER;
    v_age_category VARCHAR2(50);
    v_cohort_year NUMBER;
    v_cohort_note VARCHAR2(100);
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_dob, v_enroll_date
    FROM students
    WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);

    IF v_age < 18 THEN
        v_age_category := 'Minor Student';
    ELSIF v_age BETWEEN 18 AND 24 THEN
        v_age_category := 'Traditional College Age';
    ELSE
        v_age_category := 'Adult Learner';
    END IF;

    v_cohort_year := EXTRACT(YEAR FROM v_enroll_date);
    
    IF v_cohort_year = 2023 THEN
        v_cohort_note := 'Tom is part of the 2023 cohort.';
    ELSE
        v_cohort_note := 'Tom enrolled in year ' || v_cohort_year;
    END IF;
    
    dbms_output.put_line(v_first_name || ' ' || v_last_name || ' is ' || v_age || ' years old (' || v_age_category || '). ' || v_cohort_note);
END;
/
    SECTION D: CASE Statements

D1: Grade Validation Converter

         sql
DECLARE
v_score          NUMBER;
v_stored_grade   VARCHAR2(10);
v_computed_grade VARCHAR2(20);
BEGIN
SELECT score, grade INTO v_score, v_stored_grade
FROM enrollments WHERE enrollment_id = 5;
v_computed_grade :=
CASE
WHEN v_score IS NULL THEN 'Not yet graded'
WHEN v_score >= 90 THEN 'A'
WHEN v_score >= 80 THEN 'B'
WHEN v_score >= 70 THEN 'C'
WHEN v_score >= 60 THEN 'D'
ELSE 'F'
END;
IF NVL(v_stored_grade, 'Not yet graded') = v_computed_grade THEN
dbms_output.put_line('Grade match: YES');
ELSE
dbms_output.put_line('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_computed_grade || ')');
END IF;
END;
/

• Result: evaluates numerical grades for enrollment row 5 against a target schema conversion matrix, verifying matches against stored table records.

D2: Department Location Mapping & Budget Categorization
            sql
DECLARE
v_department_name  departments.department_name%TYPE;
v_budget           departments.budget%TYPE;
v_building_code    VARCHAR2(50);
BEGIN
SELECT department_name, budget INTO v_department_name, v_budget
FROM departments WHERE department_name = 'Computer Science';
v_building_code :=
CASE v_department_name
WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
WHEN 'Mathematics'      THEN 'BLD-MT | Science Wing'
WHEN 'Business'         THEN 'BLD-BS | Commerce Wing'
WHEN 'Engineering'      THEN 'BLD-EN | Technical Wing'
WHEN 'Psychology'       THEN 'BLD-PS | Humanities Wing'
ELSE 'BLD-GN | General Wing'
END;
dbms_output.put_line('Department: ' || v_department_name);
dbms_output.put_line('Building Code: ' || v_building_code);
dbms_output.put_line('Budget: ' || v_budget);
dbms_output.put_line('Budget Status: ' ||
CASE
WHEN v_budget > 600000 THEN 'Well Funded'
WHEN v_budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
ELSE 'Underfunded'
END);
END;
/
• Result: Pulls data for the Computer Science department, sets the structural building code identifier, and classifies the funding status.


### SECTION E: Loops

#### E1: Basic LOOP Tuition Fee Calculator
       sql
DECLARE
    v_course_id   NUMBER := 101;
    v_cname       courses.course_name%TYPE;
    v_credits     courses.credits%TYPE;
    v_tot_credits NUMBER := 0;
    v_tot_tuition NUMBER := 0;
BEGIN
    LOOP
        SELECT course_name, credits 
        INTO v_cname, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_tot_credits := v_tot_credits + v_credits;
        v_tot_tuition := v_tot_tuition + (v_credits * 150000);

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_cname || ' (' || v_credits || ') | Total: ' || v_tot_credits || ' credits | RWF ' || TO_CHAR(v_credits * 150000, '999,999'));

        EXIT WHEN v_tot_credits >= 15;
        v_course_id := v_course_id + 1;
    END LOOP;
   dbms_output.put_line('Final Total Credits: ' || v_tot_credits);
    dbms_output.put_line('Final Total Tuition: RWF ' || TO_CHAR(v_tot_tuition, '999,999,999'));
    dbms_output.put_line('Average Cost per Credit: RWF ' || TO_CHAR(v_tot_tuition / v_tot_credits, '999,999.99'));
END;
/

*Results: The loop added courses one by one starting from ID 101. it stopped automatically as soon as the total credits reached 15. it printed the status for each step and calculated the average cost correctly.

#### E2: WHILE Loop - Computer Science Salary Report
     sql
DECLARE
    CURSOR c_cs_staff IS 
        SELECT first_name || ' ' || last_name AS fullname, salary 
        FROM employees 
        WHERE department = 'Computer Science';

    v_name         VARCHAR2(100);
    v_sal          employees.salary%TYPE;
    v_total_emps   NUMBER := 0;
    v_total_bill   NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners  NUMBER := 0;
    v_max_salary   NUMBER := 0;
    v_top_name     VARCHAR2(100) := 'None';
BEGIN
    OPEN c_cs_staff;
    FETCH c_cs_staff INTO v_name, v_sal;

    WHILE c_cs_staff%FOUND LOOP
        v_total_emps := v_total_emps + 1;
        v_total_bill := v_total_bill + v_sal;

        IF v_sal > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_sal < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_sal > v_max_salary THEN
            v_max_salary := v_sal;
            v_top_name := v_name;
        END IF;

        FETCH c_cs_staff INTO v_name, v_sal;
    END LOOP;
    CLOSE c_cs_staff;

    dbms_output.put_line('===== Computer Science Salary Report =====');
    dbms_output.put_line('Total Employees: ' || v_total_emps);
    dbms_output.put_line('Total Salary Bill: RWF ' || TO_CHAR(v_total_bill, '999,999,999'));
    dbms_output.put_line('Average Salary: RWF ' || TO_CHAR(v_total_bill / v_total_emps, '999,999.99'));
    dbms_output.put_line('High Earners (>75k): ' || v_high_earners);
    dbms_output.put_line('Low Earners (<65k): ' || v_low_earners);
    dbms_output.put_line('Highest Paid: ' || v_top_name || ' - RWF ' || TO_CHAR(v_max_salary, '999,999'));
    
END;
/

*Results:the block used a `WHILE` loop to scan all Computer Science workers. the printed totals match my Task A1(a) numbers perfectly, 
showing high earners, low earners, and the top-paid worker.

#### E3: FOR Loop - Academic Performance Table
  sql
DECLARE
    v_sname       students.first_name%TYPE;
    v_sgpa        students.gpa%TYPE;
    v_ecount      NUMBER;
    v_perf_label  VARCHAR2(30);
    v_load_label  VARCHAR2(30);
    v_printed     NUMBER := 0;
BEGIN
    FOR i IN 1001..1010 LOOP
        SELECT first_name || ' ' || last_name, gpa INTO v_sname, v_sgpa 
        FROM students WHERE student_id = i;

        SELECT COUNT(*) INTO v_ecount 
        FROM enrollments WHERE student_id = i;

        v_perf_label := CASE 
            WHEN v_sgpa >= 3.9 THEN 'Summa Cum Laude'
            WHEN v_sgpa BETWEEN 3.7 AND 3.89 THEN 'Magna Cum Laude'
            WHEN v_sgpa BETWEEN 3.5 AND 3.69 THEN 'Cum Laude'
            WHEN v_sgpa BETWEEN 3.0 AND 3.49 THEN 'Satisfactory'
            ELSE 'Probation'
        END;

        v_load_label := CASE 
            WHEN v_ecount <= 1 THEN 'Under-enrolled'
            WHEN v_ecount BETWEEN 2 AND 3 THEN 'Normal Load'
            ELSE 'Full Load'
        END;

        dbms_output.put_line('ID:' || i || ' | ' || v_sname || ' | GPA:' || v_sgpa || ' | ' || v_perf_label || ' | ' || v_load_label);
        v_printed := v_printed + 1;
    END LOOP;
   dbms_output.put_line('Total Students Printed: ' || v_printed);
END;
/
```
*Results:the numerical `FOR` loop checked IDs from 1001 to 1010. It built a clean status table using `CASE` rules for grades and class load definitions.

### SECTION F: Combined Challenge

#### F1: Single Block Employee Profile Report
   sql
DECLARE
    v_tom           employees%ROWTYPE;
    v_service_years NUMBER;
    v_srv_status    VARCHAR2(30);
    v_pay_grade     NUMBER;
    v_raise_status  VARCHAR2(30);
    v_proposed_sal  NUMBER;
    v_colleagues    NUMBER := 0;
    v_dept_max_sal  NUMBER := 0;
    v_earn_more     NUMBER := 0;
BEGIN
    SELECT * INTO v_tom FROM employees WHERE employee_id = 5;
    v_service_years := MONTHS_BETWEEN(SYSDATE, v_tom.hire_date) / 12;
    
    IF v_service_years < 2 THEN v_srv_status := 'Probationary';
    ELSIF v_service_years BETWEEN 2 AND 5 THEN v_srv_status := 'Confirmed';
    ELSE v_srv_status := 'Senior Staff';
    END IF;
    v_pay_grade := CASE 
        WHEN v_tom.salary < 50000 THEN 1
        WHEN v_tom.salary BETWEEN 50000 AND 64999 THEN 2
        WHEN v_tom.salary BETWEEN 65000 AND 79999 THEN 3
        WHEN v_tom.salary BETWEEN 80000 AND 94999 THEN 4
        ELSE 5
    END;

    IF v_service_years > 3 AND v_tom.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_sal := v_tom.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_sal := v_tom.salary;
    END IF;

    FOR r IN (SELECT employee_id, salary FROM employees WHERE department = v_tom.department) LOOP
        IF r.employee_id != v_tom.employee_id THEN
            v_colleagues := v_colleagues + 1;
            IF r.salary > v_tom.salary THEN v_earn_more := v_earn_more + 1; END IF;
        END IF;
        IF r.salary > v_dept_max_sal THEN v_dept_max_sal := r.salary; END IF;
    END LOOP;
    dbms_output.put_line(' EMPLOYEE PROFILE REPORT');
    dbms_output.put_line(' AUCA Staff Records System');
    dbms_output.put_line('Employee: ' || v_tom.first_name || ' ' || v_tom.last_name || ' (ID: 5)');
    dbms_output.put_line('Department: ' || v_tom.department);
    dbms_output.put_line('Job Title: ' || v_tom.job_title);
    dbms_output.put_line('Years of Service: ' || ROUND(v_service_years, 1));
    dbms_output.put_line('Service Status: ' || v_srv_status);
    dbms_output.put_line('Salary: RWF ' || TO_CHAR(v_tom.salary, '999,999'));
    dbms_output.put_line('Pay Grade: ' || v_pay_grade);
    dbms_output.put_line('Raise Status: ' || v_raise_status);
    dbms_output.put_line('Proposed Salary: RWF ' || TO_CHAR(v_proposed_sal, '999,999'));
   dbms_output.put_line('Dept. Colleagues: ' || v_colleagues);
    dbms_output.put_line('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max_sal, '999,999'));
   dbms_output.put_line('Colleagues Earning More: ' || v_earn_more);
    dbms_output.put_line('========================================');
END;
/

*Results:this giant block put all our skills together. it pulled Tom's row, calculated his work history, scanned his office peers, 
and printed a beautifully aligned text dashboard.

### SECTION G: SQL (Task G1 Query & Comparison)

#### G1: Plain SQL Parallel Statement
     sql
SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';


### Why Plain SQL is better in real life:
In practice, the Plain SQL approach (G1) is much better than using a PL/SQL loop (E2). 

Plain SQL computes data instantly as a single group. A PL/SQL loop slow-cooks the data row by row, jumping back and forth between the database storage and 
the code engine. Plain SQL keeps your database fast and clean!


