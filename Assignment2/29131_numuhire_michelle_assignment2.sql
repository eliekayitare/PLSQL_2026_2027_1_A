-- ===========================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 2: PL/SQL Fundamentals (Variables, Conditions, Loops)
-- Student: Numuhire Michelle | ID: 29131
-- Schema: lecturer @ XEPDB1 (STUDENTS, COURSES, ENROLLMENTS,
--         EMPLOYEES, DEPARTMENTS)
-- ===========================================================

-- Enable DBMS_OUTPUT so PUT_LINE results are displayed
SET SERVEROUTPUT ON

-- ===========================================
-- TASK A1(a): Department overview
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- Goal: one row per department with employee stats and course count.
-- Approach:
--  * LEFT JOIN to EMPLOYEES keeps departments that have no employees.
--  * The course count is a correlated subquery, so it is computed
--    separately and is NOT multiplied by the number of employees.
--  * NVL turns NULL results (no employees) into 0.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)               AS num_employees,      -- COUNT of a column ignores NULLs, so 0 if none
       NVL(SUM(e.salary), 0)              AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0)    AS avg_salary,         -- rounded to 2 decimals
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS num_courses  -- correlated subquery
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;                                  -- highest bill first

-- ===========================================
-- TASK A1(b): Departments over budget
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- GROUP BY builds one group per department; HAVING filters the
-- groups (WHERE cannot filter on aggregates like SUM).
SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS over_budget          -- how far above budget
FROM   departments d
JOIN   employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- Declares four variables of different types and prints them.
DECLARE
  v_course  VARCHAR2(100);                  -- will hold a course name from COURSES
  v_credits NUMBER(1) := 4;                 -- credits between 1 and 5
  v_start   DATE := DATE '2024-09-01';      -- semester start date
  v_heavy   BOOLEAN;                        -- TRUE if credits >= 3
BEGIN
  -- Take the name of any one course (first row returned)
  SELECT course_name INTO v_course FROM courses WHERE ROWNUM = 1;
  -- A comparison returns a boolean, so assign it directly
  v_heavy := (v_credits >= 3);
  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start, 'DD-MON-YY'));
  -- DBMS_OUTPUT cannot print a BOOLEAN, so convert it to text with CASE
  DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- %TYPE makes each variable take the data type of the matching column,
-- so the code keeps working if the column definition changes.
DECLARE
  v_name  courses.course_name%TYPE;
  v_instr courses.instructor%TYPE;
  v_cred  courses.credits%TYPE;
  v_max   courses.max_students%TYPE;
BEGIN
  -- SELECT INTO must return exactly one row (course_id is the primary key)
  SELECT course_name, instructor, credits, max_students
  INTO   v_name, v_instr, v_cred, v_max
  FROM   courses
  WHERE  course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instr);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_cred);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max);
  -- Extra warning when the class is small
  IF v_max <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- employees%ROWTYPE is a record that holds a whole row of EMPLOYEES;
-- fields are accessed as v_emp.column_name.
DECLARE
  v_emp employees%ROWTYPE;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 22;   -- Amy, Full Professor
  DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
  -- Complete years: months between hire date and today, divided by 12,
  -- then TRUNC drops the fractional part.
  DBMS_OUTPUT.PUT_LINE('Complete years of service: '
    || TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12));
END;
/

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- IF/ELSIF/ELSE: only the FIRST true branch runs, so exactly one
-- message is printed.
DECLARE
  v_emp employees%ROWTYPE;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 1;     -- John Manager
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);

  IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;

  -- NVL replaces a NULL commission with 0 so the arithmetic does not return NULL
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: RWF '
    || TO_CHAR(v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0)), 'FM999,999,990.00'));
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- Compares the number of enrolled students with the course capacity.
DECLARE
  v_name     courses.course_name%TYPE;
  v_max      courses.max_students%TYPE;
  v_enrolled NUMBER;                 -- result of COUNT(*)
  v_status   VARCHAR2(60);
BEGIN
  SELECT course_name, max_students INTO v_name, v_max
  FROM   courses WHERE course_id = 103;                         -- PL/SQL Programming

  -- Count current enrollments for this course
  SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = 103;

  -- FULL is tested first so that a full course is never labelled "Almost full"
  IF v_enrolled >= v_max THEN
    v_status := 'FULL, enrollment closed';
  ELSIF v_enrolled < v_max * 0.5 THEN
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled <= v_max * 0.8 THEN
    v_status := 'Filling up, limited seats';
  ELSE
    v_status := 'Almost full, enroll soon';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_name);
  DBMS_OUTPUT.PUT_LINE('Maximum capacity: ' || v_max);
  DBMS_OUTPUT.PUT_LINE('Current enrollment: ' || v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
DECLARE
  v_stu students%ROWTYPE;
  v_age NUMBER;
BEGIN
  SELECT * INTO v_stu FROM students WHERE student_id = 1020;    -- Tom Clark
  -- Age in whole years from date of birth
  v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_stu.date_of_birth) / 12);
  DBMS_OUTPUT.PUT_LINE(v_stu.first_name || ' ' || v_stu.last_name || ', age ' || v_age);

  -- First IF: age category
  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;

  -- Separate IF: cohort note based on the enrollment year
  IF EXTRACT(YEAR FROM v_stu.enrollment_date) = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_stu.enrollment_date));
  END IF;
END;
/

-- ===========================================
-- TASK D1: Score to Grade (searched CASE)
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- A searched CASE evaluates boolean conditions from top to bottom.
DECLARE
  v_score    enrollments.score%TYPE;
  v_stored   enrollments.grade%TYPE;
  v_computed VARCHAR2(20);
BEGIN
  SELECT score, grade INTO v_score, v_stored
  FROM   enrollments WHERE enrollment_id = 5;

  v_computed := CASE
                  WHEN v_score IS NULL THEN 'Not yet graded'   -- NULL first, otherwise comparisons are unknown
                  WHEN v_score >= 90   THEN 'A'
                  WHEN v_score >= 80   THEN 'B'                -- 80 to 89.99
                  WHEN v_score >= 70   THEN 'C'                -- 70 to 79.99
                  WHEN v_score >= 60   THEN 'D'                -- 60 to 69.99
                  ELSE 'F'
                END;

  DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
  -- Compare computed grade with the grade stored in the table
  IF v_computed = v_stored THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored, 'NULL')
                         || ', computed ' || v_computed || ')');
  END IF;
END;
/

-- ===========================================
-- TASK D2: Department Building Codes (simple CASE)
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
DECLARE
  v_dept departments%ROWTYPE;
  v_code VARCHAR2(40);
BEGIN
  SELECT * INTO v_dept FROM departments WHERE department_name = 'Computer Science';

  -- Simple CASE: compares ONE expression (department_name) against fixed values
  v_code := CASE v_dept.department_name
              WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
              WHEN 'Mathematics'      THEN 'BLD-MT | Science Wing'
              WHEN 'Business'         THEN 'BLD-BS | Commerce Wing'
              WHEN 'Engineering'      THEN 'BLD-EN | Technical Wing'
              WHEN 'Psychology'       THEN 'BLD-PS | Humanities Wing'
              ELSE 'BLD-GN | General Wing'
            END;

  DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
  DBMS_OUTPUT.PUT_LINE('Building: ' || v_code);
  -- CASE expression used directly inside PUT_LINE for the budget status
  DBMS_OUTPUT.PUT_LINE('Budget status: ' ||
    CASE WHEN v_dept.budget > 600000  THEN 'Well Funded'
         WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'   -- 400,000 to 600,000
         ELSE 'Underfunded' END);
END;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- Searched CASE statement; LIKE '%word%' checks whether a title contains a word.
DECLARE
  v_emp   employees%ROWTYPE;
  v_rank  NUMBER;
  v_title VARCHAR2(30);
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 14;    -- Nina

  CASE
    WHEN v_emp.job_title = 'Full Professor'      THEN v_rank := 1; v_title := 'Senior Academic';
    WHEN v_emp.job_title = 'Associate Professor' THEN v_rank := 2; v_title := 'Mid Academic';
    WHEN v_emp.job_title = 'Assistant Professor' THEN v_rank := 3; v_title := 'Junior Academic';
    WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%'
                                                 THEN v_rank := 4; v_title := 'Technical Staff';
    WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%'
                                                 THEN v_rank := 5; v_title := 'Administrative Staff';
    ELSE v_rank := 6; v_title := 'General Staff';   -- a CASE statement needs an ELSE or it raises an error
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank || ' - ' || v_title);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));

  -- Rank 2 or better means rank 1 or 2
  IF v_rank <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/

-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- Adds courses one by one (101, 102, ...) until 15 credits are reached.
DECLARE
  c_fee           CONSTANT NUMBER := 150000;           -- tuition per credit (RWF)
  v_id            courses.course_id%TYPE := 101;       -- loop counter, starts at course 101
  v_max_id        courses.course_id%TYPE;              -- safety limit
  v_name          courses.course_name%TYPE;
  v_credits       courses.credits%TYPE;
  v_total_credits NUMBER := 0;                         -- running total of credits
  v_total_fee     NUMBER := 0;                         -- running total of tuition
BEGIN
  -- Highest course id, so the loop can never run forever
  SELECT MAX(course_id) INTO v_max_id FROM courses;

  LOOP
    -- Exit when the target is reached (or there are no more courses)
    EXIT WHEN v_total_credits >= 15 OR v_id > v_max_id;

    BEGIN
      SELECT course_name, credits INTO v_name, v_credits
      FROM   courses WHERE course_id = v_id;

      v_total_credits := v_total_credits + v_credits;
      v_total_fee     := v_total_credits * c_fee;
      DBMS_OUTPUT.PUT_LINE('Added: ' || v_name || ' (' || v_credits || ') | Total: '
        || v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_fee, 'FM999,999,999'));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN NULL;   -- if an id is missing, just skip it
    END;

    v_id := v_id + 1;                 -- move to the next course
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Final total: ' || v_total_credits || ' credits | RWF '
    || TO_CHAR(v_total_fee, 'FM999,999,999'));
  -- Guard against division by zero
  IF v_total_credits > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF '
      || TO_CHAR(v_total_fee / v_total_credits, 'FM999,999,999'));
  END IF;
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- Explicit cursor + WHILE loop that runs as long as a row was fetched.
DECLARE
  CURSOR c_emp IS
    SELECT first_name, last_name, salary
    FROM   employees
    WHERE  department = 'Computer Science';
  v_rec       c_emp%ROWTYPE;      -- record matching the cursor's columns
  v_count     NUMBER := 0;        -- number of employees
  v_total     NUMBER := 0;        -- total salary bill
  v_high      NUMBER := 0;        -- salary > 75,000
  v_low       NUMBER := 0;        -- salary < 65,000
  v_top_sal   NUMBER := -1;       -- highest salary seen so far
  v_top_name  VARCHAR2(100);      -- name of the highest paid employee
BEGIN
  OPEN c_emp;
  FETCH c_emp INTO v_rec;                 -- first fetch before the loop
  WHILE c_emp%FOUND LOOP                  -- repeat while the last fetch found a row
    v_count := v_count + 1;
    v_total := v_total + v_rec.salary;
    IF v_rec.salary > 75000 THEN v_high := v_high + 1; END IF;
    IF v_rec.salary < 65000 THEN v_low  := v_low  + 1; END IF;
    -- Keep the largest salary and its owner
    IF v_rec.salary > v_top_sal THEN
      v_top_sal  := v_rec.salary;
      v_top_name := v_rec.first_name || ' ' || v_rec.last_name;
    END IF;
    FETCH c_emp INTO v_rec;               -- fetch next row at the end of each pass
  END LOOP;
  CLOSE c_emp;

  DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total, 'FM999,999,999'));
  IF v_count > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total / v_count, 2), 'FM999,999,999.00'));
  END IF;
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_name || ' - RWF ' || TO_CHAR(v_top_sal, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- Numeric FOR loop: i takes each value from 1001 to 1010 automatically.
DECLARE
  v_name    VARCHAR2(100);
  v_gpa     students.gpa%TYPE;
  v_enr     NUMBER;               -- number of enrollments of the student
  v_label   VARCHAR2(30);         -- performance label from GPA
  v_load    VARCHAR2(30);         -- course load label from enrollments
  v_printed NUMBER := 0;          -- how many students were printed
  -- one counter per performance label
  v_summa NUMBER := 0; v_magna NUMBER := 0; v_cum NUMBER := 0;
  v_sat   NUMBER := 0; v_prob  NUMBER := 0;
BEGIN
  FOR i IN 1001..1010 LOOP
    BEGIN
      SELECT first_name || ' ' || last_name, gpa INTO v_name, v_gpa
      FROM   students WHERE student_id = i;
      SELECT COUNT(*) INTO v_enr FROM enrollments WHERE student_id = i;

      -- First CASE: performance label from GPA
      v_label := CASE WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                      WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                      WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                      WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                      ELSE 'Probation' END;
      -- Second CASE: course load from number of enrollments
      v_load  := CASE WHEN v_enr <= 1 THEN 'Under-enrolled'
                      WHEN v_enr <= 3 THEN 'Normal Load'
                      ELSE 'Full Load' END;

      -- Count students per label
      CASE v_label
        WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
        WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
        WHEN 'Cum Laude'       THEN v_cum   := v_cum   + 1;
        WHEN 'Satisfactory'    THEN v_sat   := v_sat   + 1;
        ELSE v_prob := v_prob + 1;
      END CASE;

      v_printed := v_printed + 1;
      DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_name || ' | GPA:' || v_gpa
                           || ' | ' || v_label || ' | ' || v_load);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN NULL;   -- student id does not exist: skip it
    END;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
  DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
  DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
  DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_sat);
  DBMS_OUTPUT.PUT_LINE('Probation: ' || v_prob);
END;
/

-- ===========================================
-- TASK F1: Employee Profile Report (combined)
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- Combines %ROWTYPE, IF/ELSIF, CASE, FOR loop and formatted output.
DECLARE
  v_emp        employees%ROWTYPE;
  v_years      NUMBER;            -- years of service (with decimals)
  v_service    VARCHAR2(20);      -- Probationary / Confirmed / Senior Staff
  v_grade      NUMBER;            -- pay grade 1 to 5
  v_raise      VARCHAR2(30);
  v_proposed   VARCHAR2(20);
  v_colleagues NUMBER := 0;       -- colleagues in the department (excluding Tom)
  v_max_sal    NUMBER := 0;       -- highest salary in the department
  v_earn_more  NUMBER := 0;       -- colleagues earning more than Tom
BEGIN
  -- ---------- Step 1: Profile ----------
  SELECT * INTO v_emp FROM employees WHERE employee_id = 5;    -- Tom Engineer
  v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;
  IF v_years < 2 THEN
    v_service := 'Probationary';
  ELSIF v_years <= 5 THEN
    v_service := 'Confirmed';
  ELSE
    v_service := 'Senior Staff';
  END IF;

  -- ---------- Step 2: Salary analysis ----------
  -- Pay grade ranges (my own design):
  --   Grade 1: salary below 50,000
  --   Grade 2: 50,000 to 64,999
  --   Grade 3: 65,000 to 79,999
  --   Grade 4: 80,000 to 94,999
  --   Grade 5: 95,000 and above
  v_grade := CASE WHEN v_emp.salary < 50000 THEN 1
                  WHEN v_emp.salary < 65000 THEN 2
                  WHEN v_emp.salary < 80000 THEN 3
                  WHEN v_emp.salary < 95000 THEN 4
                  ELSE 5 END;
  -- Raise rule: more than 3 years of service AND salary below 85,000
  IF v_years > 3 AND v_emp.salary < 85000 THEN
    v_raise    := 'Raise recommended';
    v_proposed := TO_CHAR(v_emp.salary * 1.10, 'FM999,999,999');   -- current salary + 10%
  ELSE
    v_raise    := 'No raise due';
    v_proposed := 'N/A';
  END IF;

  -- ---------- Step 3: Department summary (FOR loop) ----------
  FOR r IN (SELECT employee_id, salary
            FROM   employees
            WHERE  department = v_emp.department) LOOP
    -- Highest salary in the department (Tom included)
    IF r.salary > v_max_sal THEN
      v_max_sal := r.salary;
    END IF;
    -- Colleagues = everyone except Tom
    IF r.employee_id <> v_emp.employee_id THEN
      v_colleagues := v_colleagues + 1;
      IF r.salary > v_emp.salary THEN
        v_earn_more := v_earn_more + 1;
      END IF;
    END IF;
  END LOOP;

  -- ---------- Step 4: Report ----------
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name
                       || ' (ID: ' || v_emp.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY')
                       || ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999')
                       || ' | Pay Grade: ' || v_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || v_proposed);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_max_sal, 'FM999,999'));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
  DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ===========================================
-- TASK G1: Plain SQL version of the E2 report
-- Student: Numuhire Michelle | ID: 29131
-- ===========================================
-- One set-based query returns the same figures as the E2 PL/SQL loop.
-- COUNT(CASE ...) counts only rows where the condition is true.
-- KEEP (DENSE_RANK FIRST ORDER BY salary DESC) picks the name of the
-- employee with the highest salary.
SELECT COUNT(*)                                   AS total_employees,
       SUM(salary)                                AS total_salary_bill,
       ROUND(AVG(salary), 2)                      AS avg_salary,
       COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
       COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
       MAX(first_name || ' ' || last_name)
         KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid_name,
       MAX(salary)                                AS highest_salary
FROM   employees
WHERE  department = 'Computer Science';
