-- Nziza Ian | ID: 29188

SET SERVEROUTPUT ON;

-- ============================================
-- TASK A1(a): Department summary
-- ============================================
-- LEFT JOIN on employees so departments with no staff still show (as 0).
-- Course count is a correlated subquery, so it doesn't get multiplied by the employee join.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id) AS num_employees,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
       (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- ============================================
-- TASK A1(b): Departments over budget
-- ============================================
-- GROUP BY department, then HAVING keeps only the ones where salaries beat the budget.
SELECT d.department_name,
       d.budget,
       SUM(e.salary) AS total_salary_bill,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

-- ============================================
-- TASK B1: Variables and DBMS_OUTPUT
-- ============================================
DECLARE
  v_course_name VARCHAR2(100);
  v_credits     NUMBER(1);
  v_sem_start   DATE := DATE '2024-09-01';
  v_heavy       BOOLEAN;
BEGIN
  -- just grab the first course in the table
  SELECT course_name, credits
  INTO v_course_name, v_credits
  FROM courses
  WHERE ROWNUM = 1;

  v_heavy := (v_credits >= 3);

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_sem_start, 'DD-MON-YY'));
  -- BOOLEAN can't be printed directly, so CASE turns it into text
  DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/

-- ============================================
-- TASK B2: SELECT INTO with %TYPE
-- ============================================
DECLARE
  v_name       courses.course_name%TYPE;
  v_instructor courses.instructor%TYPE;
  v_credits    courses.credits%TYPE;
  v_max        courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
  INTO v_name, v_instructor, v_credits, v_max
  FROM courses
  WHERE course_id = 110;

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max);

  -- warn if the class is small
  IF v_max <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Limited seats available!');
  END IF;
END;
/

-- ============================================
-- TASK B3: %ROWTYPE
-- ============================================
DECLARE
  v_emp employees%ROWTYPE;
BEGIN
  -- one variable holds the whole row for Amy
  SELECT * INTO v_emp FROM employees WHERE employee_id = 22;

  DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));
  DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
  -- months between divided by 12, TRUNC drops the partial year
  DBMS_OUTPUT.PUT_LINE('Complete Years of Service: ' || TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12));
END;
/

-- ============================================
-- TASK C1: Employee Commission Checker
-- ============================================
DECLARE
  v_emp employees%ROWTYPE;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 1;

  -- conditions go from most specific to the catch-all ELSE
  IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Standard employee profile');
  END IF;

  -- NVL makes a missing commission count as 0
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: RWF ' ||
    TO_CHAR(v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0)), '999,999,999.99'));
END;
/

-- ============================================
-- TASK C2: Course Availability Check
-- ============================================
DECLARE
  v_course   courses%ROWTYPE;
  v_enrolled NUMBER;
  v_status   VARCHAR2(60);
BEGIN
  SELECT * INTO v_course FROM courses WHERE course_id = 103;
  -- enrolled students counted from ENROLLMENTS
  SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = 103;

  -- checked in order, so each branch only runs if the one above failed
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

-- ============================================
-- TASK C3: Student Age Check
-- ============================================
DECLARE
  v_dob  students.date_of_birth%TYPE;
  v_enr  students.enrollment_date%TYPE;
  v_name VARCHAR2(100);
  v_age  NUMBER;
BEGIN
  SELECT first_name || ' ' || last_name, date_of_birth, enrollment_date
  INTO v_name, v_dob, v_enr
  FROM students
  WHERE student_id = 1020;

  -- age in whole years
  v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);

  DBMS_OUTPUT.PUT_LINE('Student: ' || v_name || ' | Age: ' || v_age);

  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
  END IF;

  -- separate IF for the cohort note
  IF EXTRACT(YEAR FROM v_enr) = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_enr));
  END IF;
END;
/

-- ============================================
-- TASK D1: Score to Grade Conversion
-- ============================================
DECLARE
  v_score    enrollments.score%TYPE;
  v_stored   enrollments.grade%TYPE;
  v_computed VARCHAR2(20);
BEGIN
  SELECT score, grade INTO v_score, v_stored
  FROM enrollments
  WHERE enrollment_id = 5;

  -- searched CASE; NULL check goes first so it isn't treated as a failing score
  v_computed := CASE
                  WHEN v_score IS NULL THEN 'Not yet graded'
                  WHEN v_score >= 90 THEN 'A'
                  WHEN v_score >= 80 THEN 'B'
                  WHEN v_score >= 70 THEN 'C'
                  WHEN v_score >= 60 THEN 'D'
                  ELSE 'F'
                END;

  DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
  DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed);

  -- compare with what's stored in the table
  IF v_stored = v_computed THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored || ', computed ' || v_computed || ')');
  END IF;
END;
/

-- ============================================
-- TASK D2: Department Building Codes
-- ============================================
DECLARE
  v_dept          departments%ROWTYPE;
  v_building      VARCHAR2(60);
  v_budget_status VARCHAR2(30);
BEGIN
  SELECT * INTO v_dept FROM departments WHERE department_name = 'Computer Science';

  -- simple CASE: compares one value against fixed names
  v_building := CASE v_dept.department_name
                  WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
                  WHEN 'Mathematics'      THEN 'BLD-MT | Science Wing'
                  WHEN 'Business'         THEN 'BLD-BS | Commerce Wing'
                  WHEN 'Engineering'      THEN 'BLD-EN | Technical Wing'
                  WHEN 'Psychology'       THEN 'BLD-PS | Humanities Wing'
                  ELSE 'BLD-GN | General Wing'
                END;

  -- CASE used directly inside the assignment for the budget status
  v_budget_status := CASE
                       WHEN v_dept.budget > 600000 THEN 'Well Funded'
                       WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
                       ELSE 'Underfunded'
                     END;

  DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
  DBMS_OUTPUT.PUT_LINE('Building: ' || v_building);
  DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_dept.budget, '999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

-- ============================================
-- TASK D3: Job Title Rank
-- ============================================
DECLARE
  v_emp        employees%ROWTYPE;
  v_rank       NUMBER;
  v_rank_title VARCHAR2(30);
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 14;

  -- searched CASE, LIKE catches titles that only contain a keyword
  v_rank := CASE
              WHEN v_emp.job_title = 'Full Professor' THEN 1
              WHEN v_emp.job_title = 'Associate Professor' THEN 2
              WHEN v_emp.job_title = 'Assistant Professor' THEN 3
              WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN 4
              WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN 5
              ELSE 6
            END;

  -- same logic again for the rank title
  v_rank_title := CASE
                    WHEN v_emp.job_title = 'Full Professor' THEN 'Senior Academic'
                    WHEN v_emp.job_title = 'Associate Professor' THEN 'Mid Academic'
                    WHEN v_emp.job_title = 'Assistant Professor' THEN 'Junior Academic'
                    WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN 'Technical Staff'
                    WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN 'Administrative Staff'
                    ELSE 'General Staff'
                  END;

  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank || ' (' || v_rank_title || ')');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999'));

  -- promotion needs rank 2 or better AND salary under 100,000
  IF v_rank <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
  END IF;
END;
/

-- ============================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- ============================================
DECLARE
  c_rate          CONSTANT NUMBER := 150000;
  v_id            courses.course_id%TYPE := 101;
  v_name          courses.course_name%TYPE;
  v_credits       courses.credits%TYPE;
  v_total_credits NUMBER := 0;
  v_total_tuition NUMBER := 0;
BEGIN
  LOOP
    SELECT course_name, credits
    INTO v_name, v_credits
    FROM courses
    WHERE course_id = v_id;

    -- keep running totals
    v_total_credits := v_total_credits + v_credits;
    v_total_tuition := v_total_credits * c_rate;

    DBMS_OUTPUT.PUT_LINE('Added: ' || v_name || ' (' || v_credits || ') | Total: ' ||
      v_total_credits || ' credits | RWF ' || TRIM(TO_CHAR(v_total_tuition, '999,999,999')));

    -- stop once we hit 15 credits, otherwise move to the next course id
    EXIT WHEN v_total_credits >= 15;
    v_id := v_id + 1;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
  DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TRIM(TO_CHAR(v_total_tuition, '999,999,999')));
  DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || TRIM(TO_CHAR(v_total_tuition / v_total_credits, '999,999,999')));
END;
/

-- ============================================
-- TASK E2: WHILE Loop - Department Salary Report
-- ============================================
DECLARE
  CURSOR c_cs IS
    SELECT first_name, last_name, salary
    FROM employees
    WHERE department = 'Computer Science';
  v_rec       c_cs%ROWTYPE;
  v_count     NUMBER := 0;
  v_total     NUMBER := 0;
  v_high      NUMBER := 0;
  v_low       NUMBER := 0;
  v_max_sal   NUMBER := 0;
  v_max_name  VARCHAR2(100);
BEGIN
  OPEN c_cs;
  FETCH c_cs INTO v_rec;
  -- keep looping while the last fetch found a row
  WHILE c_cs%FOUND LOOP
    v_count := v_count + 1;
    v_total := v_total + v_rec.salary;

    IF v_rec.salary > 75000 THEN
      v_high := v_high + 1;
    END IF;

    IF v_rec.salary < 65000 THEN
      v_low := v_low + 1;
    END IF;

    -- remember the biggest salary and who has it
    IF v_rec.salary > v_max_sal THEN
      v_max_sal := v_rec.salary;
      v_max_name := v_rec.first_name || ' ' || v_rec.last_name;
    END IF;

    FETCH c_cs INTO v_rec;
  END LOOP;
  CLOSE c_cs;

  DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TRIM(TO_CHAR(v_total, '999,999,999')));
  DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TRIM(TO_CHAR(ROUND(v_total / v_count, 2), '999,999,999.99')));
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_max_name || ' - RWF ' || TRIM(TO_CHAR(v_max_sal, '999,999,999')));
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ============================================
-- TASK E3: FOR Loop - Academic Performance Table
-- ============================================
DECLARE
  -- collection indexed by label so I can count each performance label
  TYPE t_counts IS TABLE OF NUMBER INDEX BY VARCHAR2(30);
  v_counts   t_counts;
  v_label    VARCHAR2(30);
  v_load     VARCHAR2(30);
  v_name     students.first_name%TYPE;
  v_gpa      students.gpa%TYPE;
  v_enr      NUMBER;
  v_printed  NUMBER := 0;
BEGIN
  FOR i IN 1001 .. 1010 LOOP
    SELECT first_name || ' ' || last_name, gpa
    INTO v_name, v_gpa
    FROM students
    WHERE student_id = i;

    SELECT COUNT(*) INTO v_enr FROM enrollments WHERE student_id = i;

    -- performance label from GPA
    v_label := CASE
                 WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                 WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                 WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                 WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                 ELSE 'Probation'
               END;

    -- course load from number of enrollments
    v_load := CASE
                WHEN v_enr <= 1 THEN 'Under-enrolled'
                WHEN v_enr <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
              END;

    -- add 1 to this label's count (start at 1 if new)
    IF v_counts.EXISTS(v_label) THEN
      v_counts(v_label) := v_counts(v_label) + 1;
    ELSE
      v_counts(v_label) := 1;
    END IF;

    v_printed := v_printed + 1;

    DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || RPAD(v_name, 15) || ' | GPA:' || v_gpa ||
      ' | ' || RPAD(v_label, 16) || ' | ' || v_load);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);

  -- walk through the collection to print count per label
  v_label := v_counts.FIRST;
  WHILE v_label IS NOT NULL LOOP
    DBMS_OUTPUT.PUT_LINE(v_label || ': ' || v_counts(v_label));
    v_label := v_counts.NEXT(v_label);
  END LOOP;
END;
/

-- ============================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- ============================================
-- Pay grade ranges I chose (RWF):
--   Grade 1: below 50,000    Grade 2: 50,000 - 64,999
--   Grade 3: 65,000 - 79,999 Grade 4: 80,000 - 94,999
--   Grade 5: 95,000 and above
DECLARE
  v_emp        employees%ROWTYPE;
  v_years      NUMBER;
  v_service    VARCHAR2(20);
  v_grade      NUMBER;
  v_raise      VARCHAR2(30);
  v_proposed   NUMBER;
  v_colleagues NUMBER := 0;
  v_max_sal    NUMBER := 0;
  v_more       NUMBER := 0;
BEGIN
  -- Step 1: profile
  SELECT * INTO v_emp FROM employees WHERE employee_id = 5;

  v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

  IF v_years < 2 THEN
    v_service := 'Probationary';
  ELSIF v_years <= 5 THEN
    v_service := 'Confirmed';
  ELSE
    v_service := 'Senior Staff';
  END IF;

  -- Step 2: pay grade and raise
  v_grade := CASE
               WHEN v_emp.salary < 50000 THEN 1
               WHEN v_emp.salary < 65000 THEN 2
               WHEN v_emp.salary < 80000 THEN 3
               WHEN v_emp.salary < 95000 THEN 4
               ELSE 5
             END;

  IF v_years > 3 AND v_emp.salary < 85000 THEN
    v_raise := 'Raise recommended';
    v_proposed := v_emp.salary * 1.10;
  ELSE
    v_raise := 'No raise due';
    v_proposed := v_emp.salary;
  END IF;

  -- Step 3: loop over everyone in his department
  FOR r IN (SELECT employee_id, salary FROM employees WHERE department = v_emp.department) LOOP
    IF r.salary > v_max_sal THEN
      v_max_sal := r.salary;
    END IF;
    -- colleagues = everyone except Tom
    IF r.employee_id <> v_emp.employee_id THEN
      v_colleagues := v_colleagues + 1;
      IF r.salary > v_emp.salary THEN
        v_more := v_more + 1;
      END IF;
    END IF;
  END LOOP;

  -- Step 4: print the report
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('   EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE('   AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
    ' | Years of Service: ' || TRIM(TO_CHAR(v_years, '990.0')));
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TRIM(TO_CHAR(v_emp.salary, '999,999')) || ' | Pay Grade: ' || v_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TRIM(TO_CHAR(v_proposed, '999,999')));
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TRIM(TO_CHAR(v_max_sal, '999,999')));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_more);
  DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ============================================
-- TASK G1: Plain SQL version of the E2 report
-- ============================================
-- COUNT(CASE ...) counts only the rows that match the condition.
-- KEEP (DENSE_RANK LAST ...) picks the name of the top earner without a subquery.
SELECT COUNT(*) AS total_employees,
       SUM(salary) AS total_salary_bill,
       ROUND(AVG(salary), 2) AS average_salary,
       COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
       COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
       MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
       MAX(salary) AS highest_salary
FROM employees
WHERE department = 'Computer Science';
