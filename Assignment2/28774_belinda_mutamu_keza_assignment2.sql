SET SERVEROUTPUT ON

--=======================================
-- TASK A1(a): Department summary
-- Student: MUTAMU KEZA Belinda | ID: 28774
--==========================================

-- LEFT JOIN keeps departments that have no employees.
-- The course count is a correlated subquery, so it doesn't
-- get multiplied by the employee rows from the join.
-- NVL turns NULL totals into 0 for empty departments.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)                AS num_employees,
       NVL(SUM(e.salary), 0)               AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0)     AS avg_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

--==========================================
-- TASK A1(b): Departments over budget
-- Student: MUTAMU KEZA Belinda | ID: 28774
--==========================================

-- GROUP BY collapses the employees of each department into one row.
-- HAVING filters on the aggregate (total salary bill > budget),
-- which WHERE cannot do because it runs before grouping.
SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS over_budget
FROM departments d
JOIN employees e
  ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

--==========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: MUTAMU KEZA Belinda | ID: 28774
-===========================================

-- Declares four variables of different types, then prints them.
-- DBMS_OUTPUT cannot print a BOOLEAN, so a CASE expression
-- converts it to the text 'TRUE' or 'FALSE' first.
DECLARE
  v_course_name  VARCHAR2(100) := 'Database Management Systems'; -- exists in COURSES (id 102)
  v_credits      NUMBER(1)     := 4;                             -- between 1 and 5
  v_semester     DATE          := DATE '2024-09-01';
  v_heavy        BOOLEAN;
BEGIN
  -- A course is "heavy" when it has 3 or more credits
  v_heavy := (v_credits >= 3);

  DBMS_OUTPUT.PUT_LINE('Course: '         || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: '        || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester, 'DD-MON-YY'));
  DBMS_OUTPUT.PUT_LINE('Heavy Course: '   ||
                       CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/


-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: MUTAMU KEZA Belinda | ID: 28774
--============================================

-- Each variable uses %TYPE so it always matches the column's data type.
-- SELECT INTO copies one row's columns into the variables
-- (it raises an error if zero rows or more than one row come back).
DECLARE
  v_course_name  courses.course_name%TYPE;
  v_instructor   courses.instructor%TYPE;
  v_credits      courses.credits%TYPE;
  v_max_students courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_students
    FROM courses
   WHERE course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course: '       || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: '   || v_instructor);
  DBMS_OUTPUT.PUT_LINE('Credits: '      || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

  -- Warn when the course has 25 or fewer seats
  IF v_max_students <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/

--==========================================
-- TASK B3: %ROWTYPE
-- Student: MUTAMU KEZA Belinda | ID: 28774
--==========================================

-- v_emp holds a whole row of EMPLOYEES, so one SELECT INTO fills
-- every column. Fields are read as v_emp.column_name.
DECLARE
  v_emp         employees%ROWTYPE;
  v_hire_year   NUMBER(4);
  v_years_work  NUMBER(3);
BEGIN
  SELECT *
    INTO v_emp
    FROM employees
   WHERE employee_id = 22;

  -- Hire year pulled out of the DATE column
  v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);

  -- Complete years worked: whole years between hire date and today
  v_years_work := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

  DBMS_OUTPUT.PUT_LINE('Name: '        || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: '  || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF '  || TO_CHAR(v_emp.salary, '999,999'));
  DBMS_OUTPUT.PUT_LINE('Hire Year: '   || v_hire_year);
  DBMS_OUTPUT.PUT_LINE('Years of Service: ' || v_years_work || ' complete years');
END;
/

--==========================================
-- TASK C1: Employee Commission Checker
-- Student: MUTAMU KEZA Belinda | ID: 28774
--==========================================

-- Fetches employee 1 into a %ROWTYPE variable, then uses
-- IF/ELSIF/ELSE so that exactly one message is printed.
-- NULL needs IS NULL / IS NOT NULL, because = NULL is never true.
DECLARE
  v_emp       employees%ROWTYPE;
  v_potential NUMBER;
BEGIN
  SELECT *
    INTO v_emp
    FROM employees
   WHERE employee_id = 1;

  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));

  IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;

  -- NVL treats a missing commission as 0 so the sum is never NULL
  v_potential := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: RWF ' || TO_CHAR(v_potential, '999,999'));
END;
/

--==========================================
-- TASK C2: Course Availability Check
-- Student: MUTAMU KEZA Belinda | ID: 28774
--==========================================

-- Fetches course 103, counts its enrollments with a second SELECT INTO,
-- then classifies availability with IF/ELSIF.
-- Branches run from lowest to highest fill level, so each ELSIF
-- only needs its upper limit.
DECLARE
  v_course_name  courses.course_name%TYPE;
  v_max_students courses.max_students%TYPE;
  v_enrolled     NUMBER;
  v_status       VARCHAR2(60);
BEGIN
  SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
   WHERE course_id = 103;

  -- Count the enrollment rows for this course
  SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
   WHERE course_id = 103;

  IF v_enrolled < v_max_students * 0.5 THEN
    v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled <= v_max_students * 0.8 THEN
    v_status := 'Filling up, limited seats';
  ELSIF v_enrolled < v_max_students THEN
    v_status := 'Almost full, enroll soon';
  ELSE
    v_status := 'FULL, enrollment closed';
  END IF;

  DBMS_OUTPUT.PUT_LINE('Course: '             || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Maximum Capacity: '   || v_max_students);
  DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Availability: '       || v_status);
END;
/

--==========================================
-- TASK C3: Student Age Check
-- Student: MUTAMU KEZA Belinda | ID: 28774
--==========================================

-- Fetches student 1020 into a %ROWTYPE variable and computes his age
-- in whole years. One IF/ELSIF/ELSE classifies the age group;
-- a separate IF classifies the enrollment year.
DECLARE
  v_student    students%ROWTYPE;
  v_age        NUMBER(3);
  v_enroll_yr  NUMBER(4);
BEGIN
  SELECT *
    INTO v_student
    FROM students
   WHERE student_id = 1020;

  -- TRUNC drops the fraction, so only complete years are counted
  v_age       := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);
  v_enroll_yr := EXTRACT(YEAR FROM v_student.enrollment_date);

  DBMS_OUTPUT.PUT_LINE('Student: ' || v_student.first_name || ' ' || v_student.last_name);
  DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

  -- Age group: under 18, 18 to 25, over 25
  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;

  -- Separate IF: cohort note based on the enrollment year
  IF v_enroll_yr = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || v_enroll_yr);
  END IF;
END;
/

--==========================================
-- TASK D1: Score to Grade Conversion
-- Student: MUTAMU KEZA Belinda | ID: 28774
--==========================================

-- Fetches score and stored grade of enrollment 5, then a searched
-- CASE statement computes the letter grade from the score.
-- The NULL test comes first: comparisons with NULL are never true,
-- so a missing score would otherwise end up as 'F'.
DECLARE
  v_score    enrollments.score%TYPE;
  v_grade    enrollments.grade%TYPE;
  v_computed VARCHAR2(20);
BEGIN
  SELECT score, grade
    INTO v_score, v_grade
    FROM enrollments
   WHERE enrollment_id = 5;

  CASE
    WHEN v_score IS NULL THEN v_computed := 'Not yet graded';
    WHEN v_score >= 90   THEN v_computed := 'A';
    WHEN v_score >= 80   THEN v_computed := 'B';  -- 80 to 89.99
    WHEN v_score >= 70   THEN v_computed := 'C';  -- 70 to 79.99
    WHEN v_score >= 60   THEN v_computed := 'D';  -- 60 to 69.99
    ELSE                      v_computed := 'F';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Score: '          || NVL(TO_CHAR(v_score), 'NULL'));
  DBMS_OUTPUT.PUT_LINE('Stored grade: '   || NVL(v_grade, 'NULL'));
  DBMS_OUTPUT.PUT_LINE('Computed grade: ' || v_computed);

  -- If the stored grade is NULL the comparison is not true, so the ELSE branch prints NO
  IF v_computed = v_grade THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_grade || ', computed ' || v_computed || ')');
  END IF;
END;
/

--==========================================
-- TASK D2: Department Building Codes
-- Student: MUTAMU KEZA Belinda | ID: 28774
--==========================================

-- Fetches the Computer Science row into a %ROWTYPE variable.
-- A simple CASE statement compares department_name with fixed values
-- to assign the building code; a CASE expression inside an assignment
-- then derives the budget status.
DECLARE
  v_dept          departments%ROWTYPE;
  v_building      VARCHAR2(40);
  v_budget_status VARCHAR2(30);
BEGIN
  SELECT *
    INTO v_dept
    FROM departments
   WHERE department_name = 'Computer Science';

  -- Simple CASE: one expression compared against several values
  CASE v_dept.department_name
    WHEN 'Computer Science' THEN v_building := 'BLD-CS | ICT Wing';
    WHEN 'Mathematics'      THEN v_building := 'BLD-MT | Science Wing';
    WHEN 'Business'         THEN v_building := 'BLD-BS | Commerce Wing';
    WHEN 'Engineering'      THEN v_building := 'BLD-EN | Technical Wing';
    WHEN 'Psychology'       THEN v_building := 'BLD-PS | Humanities Wing';
    ELSE                         v_building := 'BLD-GN | General Wing';
  END CASE;

  -- CASE expression: returns a value, so it can sit inside an assignment
  v_budget_status := CASE
                       WHEN v_dept.budget > 600000  THEN 'Well Funded'
                       WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
                       ELSE 'Underfunded'
                     END;

  DBMS_OUTPUT.PUT_LINE('Department: '    || v_dept.department_name);
  DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building);
  DBMS_OUTPUT.PUT_LINE('Budget: RWF '    || TO_CHAR(v_dept.budget, '9,999,999'));
  DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

--==========================================
-- TASK D3: Job Title Rank
-- Student: MUTAMU KEZA Belinda | ID: 28774
--==========================================

-- Fetches employee 14 and uses a searched CASE on job_title to set
-- a rank number and rank title. LIKE handles titles that only
-- contain a keyword (Developer, Engineer, Admin, Coordinator).
DECLARE
  v_emp        employees%ROWTYPE;
  v_rank       NUMBER(1);
  v_rank_title VARCHAR2(30);
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 14;

  CASE
    WHEN v_emp.job_title = 'Full Professor' THEN
      v_rank := 1; v_rank_title := 'Senior Academic';
    WHEN v_emp.job_title = 'Associate Professor' THEN
      v_rank := 2; v_rank_title := 'Mid Academic';
    WHEN v_emp.job_title = 'Assistant Professor' THEN
      v_rank := 3; v_rank_title := 'Junior Academic';
    WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN
      v_rank := 4; v_rank_title := 'Technical Staff';
    WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN
      v_rank := 5; v_rank_title := 'Administrative Staff';
    ELSE
      v_rank := 6; v_rank_title := 'General Staff';
  END CASE;

  DBMS_OUTPUT.PUT_LINE('Employee: '   || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title: '  || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank: '       || v_rank);
  DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));

  -- Separate IF: rank 2 or better (1 or 2) and salary below 100,000
  IF v_rank <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/

--==============================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: MUTAMU KEZA Belinda | ID: 28774
--==============================================

-- Adds courses one by one from course_id 101 with a basic LOOP.
-- EXIT WHEN stops the loop once the running total reaches 15 credits.
DECLARE
  c_rate          CONSTANT NUMBER := 150000;  -- RWF per credit
  v_id            courses.course_id%TYPE := 101;
  v_name          courses.course_name%TYPE;
  v_credits       courses.credits%TYPE;
  v_total_credits NUMBER := 0;
  v_total_fee     NUMBER := 0;
BEGIN
  LOOP
    SELECT course_name, credits
      INTO v_name, v_credits
      FROM courses
     WHERE course_id = v_id;

    v_total_credits := v_total_credits + v_credits;
    v_total_fee     := v_total_credits * c_rate;

    DBMS_OUTPUT.PUT_LINE('Added: ' || v_name || ' (' || v_credits || ')'
      || ' | Total: ' || v_total_credits || ' credits'
      || ' | RWF ' || TO_CHAR(v_total_fee, 'FM999,999,999'));

    EXIT WHEN v_total_credits >= 15;
    v_id := v_id + 1;   -- move to the next course
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Final total: ' || v_total_credits || ' credits | RWF '
    || TO_CHAR(v_total_fee, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF '
    || TO_CHAR(v_total_fee / v_total_credits, 'FM999,999,999'));
END;
/

--=================================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: MUTAMU KEZA Belinda | ID: 28774
--=================================================

-- Explicit cursor over the Computer Science employees.
-- The first FETCH happens before the loop; the WHILE loop runs
-- as long as the cursor %FOUND a row, fetching the next row at the end.
DECLARE
  CURSOR c_emp IS
    SELECT first_name, last_name, salary
      FROM employees
     WHERE department = 'Computer Science';

  v_rec        c_emp%ROWTYPE;
  v_count      NUMBER := 0;
  v_total      NUMBER := 0;
  v_high       NUMBER := 0;   -- salary above 75,000
  v_low        NUMBER := 0;   -- salary below 65,000
  v_top_name   VARCHAR2(101);
  v_top_salary employees.salary%TYPE := 0;
BEGIN
  OPEN c_emp;
  FETCH c_emp INTO v_rec;

  WHILE c_emp%FOUND LOOP
    v_count := v_count + 1;
    v_total := v_total + v_rec.salary;

    IF v_rec.salary > 75000 THEN v_high := v_high + 1; END IF;
    IF v_rec.salary < 65000 THEN v_low  := v_low  + 1; END IF;

    -- Track the highest-paid employee
    IF v_rec.salary > v_top_salary THEN
      v_top_salary := v_rec.salary;
      v_top_name   := v_rec.first_name || ' ' || v_rec.last_name;
    END IF;

    FETCH c_emp INTO v_rec;   -- next row, otherwise the loop never ends
  END LOOP;
  CLOSE c_emp;

  DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total / v_count, 2), 'FM999,999,999.99'));
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_name || ' - RWF ' || TO_CHAR(v_top_salary, 'FM999,999,999'));
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

--================================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: MUTAMU KEZA Belinda | ID: 28774
--================================================

-- Numeric FOR loop over student IDs 1001..1010. Two CASE expressions
-- give the performance label and the course load. Counters keep
-- the number of students per label.
DECLARE
  v_first   students.first_name%TYPE;
  v_last    students.last_name%TYPE;
  v_gpa     students.gpa%TYPE;
  v_enrolls NUMBER;
  v_label   VARCHAR2(20);
  v_load    VARCHAR2(20);
  v_printed NUMBER := 0;
  v_summa NUMBER := 0; v_magna NUMBER := 0; v_cum NUMBER := 0;
  v_satis NUMBER := 0; v_prob  NUMBER := 0;
BEGIN
  FOR i IN 1001 .. 1010 LOOP
    BEGIN
      SELECT first_name, last_name, gpa
        INTO v_first, v_last, v_gpa
        FROM students
       WHERE student_id = i;

      SELECT COUNT(*) INTO v_enrolls
        FROM enrollments
       WHERE student_id = i;

      v_label := CASE
                   WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                   WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                   WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                   WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                   ELSE 'Probation'
                 END;

      v_load := CASE
                  WHEN v_enrolls <= 1 THEN 'Under-enrolled'
                  WHEN v_enrolls <= 3 THEN 'Normal Load'
                  ELSE 'Full Load'
                END;

      -- Count students per label
      CASE v_label
        WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
        WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
        WHEN 'Cum Laude'       THEN v_cum   := v_cum   + 1;
        WHEN 'Satisfactory'    THEN v_satis := v_satis + 1;
        ELSE                        v_prob  := v_prob  + 1;
      END CASE;

      v_printed := v_printed + 1;
      DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_first || ' ' || v_last
        || ' | GPA:' || TO_CHAR(v_gpa)
        || ' | ' || v_label || ' | ' || v_load);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | not found');
    END;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
  DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
  DBMS_OUTPUT.PUT_LINE('Cum Laude: '       || v_cum);
  DBMS_OUTPUT.PUT_LINE('Satisfactory: '    || v_satis);
  DBMS_OUTPUT.PUT_LINE('Probation: '       || v_prob);
END;
/

--===========================================
-- TASK F1: Combined Employee Profile Report
-- Student: MUTAMU KEZA Belinda | ID: 28774
--===========================================

-- Step 1: %ROWTYPE + years of service + IF/ELSIF/ELSE
-- Step 2: CASE pay grade + raise rule
-- Step 3: FOR loop over the department
-- Step 4: formatted report
--
-- Pay grade ranges (my own design):
--   Grade 1: salary < 50,000
--   Grade 2: 50,000 - 64,999
--   Grade 3: 65,000 - 79,999
--   Grade 4: 80,000 - 94,999
--   Grade 5: 95,000 and above
DECLARE
  v_emp         employees%ROWTYPE;
  v_years       NUMBER;
  v_status      VARCHAR2(20);
  v_grade       NUMBER(1);
  v_raise       VARCHAR2(30);
  v_proposed    VARCHAR2(20);
  v_colleagues  NUMBER := 0;
  v_max_sal     NUMBER := 0;
  v_earn_more   NUMBER := 0;
BEGIN
  -- Step 1: profile
  SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
  v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

  IF v_years < 2 THEN
    v_status := 'Probationary';
  ELSIF v_years <= 5 THEN
    v_status := 'Confirmed';
  ELSE
    v_status := 'Senior Staff';
  END IF;

  -- Step 2: salary analysis
  v_grade := CASE
               WHEN v_emp.salary < 50000 THEN 1
               WHEN v_emp.salary < 65000 THEN 2
               WHEN v_emp.salary < 80000 THEN 3
               WHEN v_emp.salary < 95000 THEN 4
               ELSE 5
             END;

  IF v_years > 3 AND v_emp.salary < 85000 THEN
    v_raise    := 'Raise recommended';
    v_proposed := TO_CHAR(v_emp.salary * 1.10, 'FM999,999');
  ELSE
    v_raise    := 'No raise due';
    v_proposed := 'N/A';
  END IF;

  -- Step 3: department summary with a FOR loop
  FOR r IN (SELECT employee_id, salary
              FROM employees
             WHERE department = v_emp.department) LOOP
    IF r.salary > v_max_sal THEN v_max_sal := r.salary; END IF;
    IF r.employee_id <> v_emp.employee_id THEN
      v_colleagues := v_colleagues + 1;
      IF r.salary > v_emp.salary THEN v_earn_more := v_earn_more + 1; END IF;
    END IF;
  END LOOP;

  -- Step 4: report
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
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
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

--==========================================
-- TASK G1: SQL equivalent of the E2 report
-- Student: MUTAMU KEZA Belinda | ID: 28774
--==========================================

-- Conditional COUNTs give high/low earners; KEEP (DENSE_RANK LAST)
-- picks the name belonging to the highest salary in one pass.
SELECT COUNT(*)                                   AS total_employees,
       SUM(salary)                                AS total_salary_bill,
       ROUND(AVG(salary), 2)                      AS avg_salary,
       COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
       COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
       MAX(first_name || ' ' || last_name)
         KEEP (DENSE_RANK LAST ORDER BY salary)   AS highest_paid,
       MAX(salary)                                AS highest_salary
FROM employees
WHERE department = 'Computer Science';
