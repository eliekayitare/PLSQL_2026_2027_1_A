/* ============================================================================
   ASSIGNMENT 2: PL/SQL FUNDAMENTALS (VARIABLES, CONDITIONS AND LOOPS)
   Student ID: 26591
   Student Name: RUTARO NGABONZIZA Didace
   Database Schema: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS
   Target Database: Oracle Database (XEPDB1)

   HOW TO RUN THIS SCRIPT
     1. Connect as the schema owner (the five tables must already exist).
     2. Run this whole file with F5 in SQL Developer, or:
          @26591_rutaro_ngabonziza_didace_assignment2.sql
        from SQL*Plus while inside the Assignment2 folder.
     3. DBMS_OUTPUT is switched on at the top of the script, so every
        anonymous block prints its own report.
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE  200
SET PAGESIZE  200
SET FEEDBACK  OFF
SET VERIFY    OFF

-- ============================================================================
-- SECTION A: SQL RECAP (10 pts)
-- ============================================================================

-- ===========================================
-- TASK A1a: Department Overview with LEFT JOIN + Correlated Subquery
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: give the full picture per department - how many people it employs,
-- how much it costs in salaries, the average salary and how many courses it
-- offers - without ever dropping a department from the report.
--
-- Technique notes:
--   * LEFT JOIN employees ON e.department = d.department_name keeps English
--     (0 employees) in the result; COUNT(e.employee_id) counts only real
--     employee rows so it correctly reports 0 instead of 1.
--   * SUM/AVG would return NULL for that department, so NVL(...,0) turns the
--     NULL into a clean 0 as the task requires.
--   * The course count is a CORRELATED SUBQUERY (one extra pass over COURSES
--     per department) instead of a second join, because joining COURSES as
--     well would multiply the employee rows and inflate SUM(salary).
--   * GROUP BY uses d.department_id so two departments sharing a name could
--     never be collapsed into one group.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)                            AS employee_count,
       NVL(SUM(e.salary), 0)                           AS total_salary,
       NVL(ROUND(AVG(e.salary), 2), 0)                 AS avg_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name)        AS course_count
  FROM departments d
  LEFT JOIN employees e
         ON e.department = d.department_name
 GROUP BY d.department_id, d.department_name, d.location
 ORDER BY total_salary DESC;

-- ===========================================
-- TASK A1b: Departments Spending More Than Their Budget (GROUP BY + HAVING)
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: compare each department's payroll against its own budget and keep
-- only the ones that overspend.
--
-- Technique notes:
--   * The budget lives in DEPARTMENTS and the payroll in EMPLOYEES, so the two
--     must be brought together by a join before they can be compared.
--   * WHERE cannot reference SUM(salary) because the aggregate does not exist
--     yet at that stage; HAVING is evaluated after grouping, which is exactly
--     where a "total greater than X" filter belongs.
--   * An INNER JOIN is safe here: a department with no employees has a salary
--     bill of 0 and can never exceed a positive budget.
--   * d.budget - SUM(e.salary) is negative because we are already over budget,
--     so the surplus is written as SUM(e.salary) - d.budget.
SELECT d.department_name,
       d.budget,
       SUM(e.salary)                    AS total_salary,
       SUM(e.salary) - d.budget         AS amount_over_budget
  FROM departments d
  JOIN employees e
    ON e.department = d.department_name
 GROUP BY d.department_id, d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
 ORDER BY amount_over_budget DESC;


-- ============================================================================
-- SECTION B: VARIABLES, %TYPE, %ROWTYPE AND DBMS_OUTPUT (15 pts)
-- ============================================================================

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: introduce the four variable kinds PL/SQL offers and prove that
-- DBMS_OUTPUT.PUT_LINE can print each of them.
--
-- Technique notes:
--   * Every variable is initialised in its own DECLARE section so the block is
--     runnable as-is without any extra input.
--   * A BOOLEAN has no printable representation in SQL*Plus/SQL Developer, so
--     it is converted to the text 'TRUE'/'FALSE' with a searched CASE before
--     it reaches PUT_LINE.
--   * TO_CHAR(v_semester_start,'DD-MON-YY') renders 01-SEP-2024 as 01-SEP-24.
DECLARE
  -- Explicitly sized variables, because these values are literals and are not
  -- copied from any table column.
  v_course_name    VARCHAR2(100) := 'Database Management Systems';
  v_credits        NUMBER(1)     := 4;
  v_semester_start DATE          := DATE '2024-09-01';
  -- BOOLEAN is a PL/SQL-only type; it has no SQL equivalent.
  v_heavy_course   BOOLEAN;
BEGIN
  -- The condition is evaluated once and its result stored in the BOOLEAN.
  v_heavy_course := (v_credits >= 3);

  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start,'DD-MON-YY'));
  -- CASE converts the BOOLEAN into printable text.
  DBMS_OUTPUT.PUT_LINE('Heavy Course: ' ||
                       CASE WHEN v_heavy_course THEN 'TRUE' ELSE 'FALSE' END);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE Variables
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: pull one course row into PL/SQL memory so the values can be tested
-- and formatted by procedural code.
--
-- Technique notes:
--   * %TYPE copies the column's exact data type and length, so the variables
--     can never drift out of sync with the table definition.
--   * SELECT INTO must return exactly one row: zero rows raise NO_DATA_FOUND
--     and more than one row raise TOO_MANY_ROWS, which is why the primary key
--     course_id is used as the filter.
--   * The seat check is an IF on top of the fetched value, not extra SQL.
DECLARE
  -- %TYPE anchors each variable to a real column of COURSES.
  v_course_name   courses.course_name%TYPE;
  v_instructor    courses.instructor%TYPE;
  v_credits       courses.credits%TYPE;
  v_max_students  courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_students
    FROM courses
   WHERE course_id = 110;          -- Machine Learning

  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('COURSE DETAILS (course_id 110)');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Course Name  : ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Instructor   : ' || v_instructor);
  DBMS_OUTPUT.PUT_LINE('Credits      : ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Students : ' || v_max_students);

  -- Extra message printed only when the room is small.
  IF v_max_students <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Notice       : Limited seats available!');
  END IF;
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE - Fetching a Complete Employee Record
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: fetch a whole table row in one statement instead of listing the
-- columns one by one.
--
-- Technique notes:
--   * v_emp is declared as employees%ROWTYPE, so it automatically carries every
--     column of EMPLOYEES (11 columns here) with the right types. Adding a
--     column to the table would not break this block.
--   * SELECT INTO with no column list assigns the columns to the record fields
--     positionally, in the order defined by the table.
--   * EXTRACT(YEAR FROM hire_date) pulls the year out of the DATE.
--   * COMPLETE years of service = TRUNC(MONTHS_BETWEEN(SYSDATE,hire_date)/12),
--     because MONTHS_BETWEEN works in months and one year is twelve of them.
--     TRUNC (not ROUND) is the right choice here: Amy was hired on 10-MAR-2014,
--     so at the time of writing she has completed 12 whole years, not 13. ROUND
--     would round 12.5 up and claim a year she has not finished yet.
DECLARE
  v_emp          employees%ROWTYPE;   -- a variable that IS a whole row
  v_full_name    VARCHAR2(120);
  v_years_worked NUMBER;
BEGIN
  SELECT *
    INTO v_emp
    FROM employees
   WHERE employee_id = 22;           -- Amy Professor, Full Professor

  v_full_name := v_emp.first_name || ' ' || v_emp.last_name;

  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('EMPLOYEE RECORD (employee_id 22)');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Full Name      : ' || v_full_name);
  DBMS_OUTPUT.PUT_LINE('Job Title      : ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Department     : ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary         : RWF ' || TO_CHAR(v_emp.salary,'FM999,999,990'));
  DBMS_OUTPUT.PUT_LINE('Hire Year      : ' || EXTRACT(YEAR FROM v_emp.hire_date));
  DBMS_OUTPUT.PUT_LINE('Commission PCT : ' || NVL(TO_CHAR(v_emp.commission_pct),'None'));

  -- TRUNC gives whole COMPLETED years; SYSDATE is evaluated at run time so the
  -- figure grows as time passes without any code change.
  v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);
  DBMS_OUTPUT.PUT_LINE('Years Worked   : ' || v_years_worked);
END;
/


-- ============================================================================
-- SECTION C: IF / ELSIF / ELSE CONDITIONS (15 pts)
-- ============================================================================

-- ===========================================
-- TASK C1: Employee Commission Checker (IF / ELSIF / ELSE)
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: classify one manager by combining two independent facts - whether a
-- commission applies and how large the salary is - and print exactly one
-- verdict.
--
-- Technique notes:
--   * Order of the branches matters. "commission IS NOT NULL AND salary > 80000"
--     is tested before the <= 80000 branch, otherwise the high earner would
--     always be swallowed by the first matching test.
--   * IS NOT NULL is used instead of a truth test because in PL/SQL a NULL
--     condition is UNKNOWN, not FALSE, and the first TRUE branch wins.
--   * The final ELSE is the catch-all, so the chain can never print nothing.
DECLARE
  v_commission  employees.commission_pct%TYPE;
  v_salary      employees.salary%TYPE;
  v_first_name  employees.first_name%TYPE;
  v_last_name   employees.last_name%TYPE;
  v_total_pay   NUMBER;
BEGIN
  SELECT first_name, last_name, salary, commission_pct
    INTO v_first_name, v_last_name, v_salary, v_commission
    FROM employees
   WHERE employee_id = 1;            -- John Manager

  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('COMMISSION CHECK (employee_id 1)');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee    : ' || v_first_name || ' ' || v_last_name);
  DBMS_OUTPUT.PUT_LINE('Salary      : RWF ' || TO_CHAR(v_salary,'FM999,999,990'));
  DBMS_OUTPUT.PUT_LINE('Commission %: ' || NVL(TO_CHAR(v_commission),'NULL'));

  IF v_commission IS NOT NULL AND v_salary > 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Profile     : High-value manager with commission');
  ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
    DBMS_OUTPUT.PUT_LINE('Profile     : Manager with commission, standard tier');
  ELSIF v_commission IS NULL AND v_salary > 90000 THEN
    DBMS_OUTPUT.PUT_LINE('Profile     : Senior employee, consider adding a commission incentive');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Profile     : Standard employee profile');
  END IF;

  -- NVL supplies 0 when there is no commission, so the arithmetic never
  -- collapses to NULL.
  v_total_pay := v_salary + (v_salary * NVL(v_commission, 0));
  DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' ||
                       TO_CHAR(v_total_pay,'FM999,999,990.00'));
END;
/

-- ===========================================
-- TASK C2: Course Availability Check (IF / ELSIF)
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: turn a raw enrolment count into a human-readable seat status by
-- comparing it against scaled thresholds derived from max_students.
--
-- Technique notes:
--   * The thresholds are percentages OF the capacity (v_max * 0.5 / 0.8), not
--     hard-coded seat numbers, so the logic survives a change of capacity.
--   * The branches are tested from the lowest threshold upwards and each one
--     is a strict inequality, so a student can never match two branches.
--   * COUNT(*) returns one row with 0 when nothing is enrolled, which is why
--     SELECT COUNT(*) ... INTO is safe here and never raises NO_DATA_FOUND.
DECLARE
  v_course_name  courses.course_name%TYPE;
  v_max          courses.max_students%TYPE;
  v_enrolled     NUMBER;
BEGIN
  -- Fetch the course, then count the enrolment rows for the same course_id.
  SELECT course_name, max_students
    INTO v_course_name, v_max
    FROM courses
   WHERE course_id = 103;            -- PL/SQL Programming

  SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
   WHERE course_id = 103;

  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('COURSE AVAILABILITY CHECK');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Course            : ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Maximum Capacity  : ' || v_max);
  DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);

  -- Ascending order of thresholds; the final ELSE catches the FULL case.
  IF v_enrolled < v_max * 0.5 THEN
    DBMS_OUTPUT.PUT_LINE('Availability      : Open, plenty of seats available');
  ELSIF v_enrolled <= v_max * 0.8 THEN
    DBMS_OUTPUT.PUT_LINE('Availability      : Filling up, limited seats');
  ELSIF v_enrolled < v_max THEN
    DBMS_OUTPUT.PUT_LINE('Availability      : Almost full, enroll soon');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Availability      : FULL, enrollment closed');
  END IF;
END;
/

-- ===========================================
-- TASK C3: Student Age Check (IF / ELSIF / ELSE)
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: derive a student's age from date_of_birth, classify it, and add a
-- cohort note from a second, completely independent IF.
--
-- Technique notes:
--   * TRUNC(MONTHS_BETWEEN(SYSDATE, dob)/12) drops the fractional part, giving
--     whole completed years. SYSDATE comes first so the result is positive.
--   * Two separate IF chains are used because the cohort note must be printed
--     in addition to the age verdict, not instead of it.
--   * EXTRACT(YEAR FROM enrollment_date) supplies the year, so no hard-coded
--     string is needed for the "Joined in ..." branch.
DECLARE
  v_first_name    students.first_name%TYPE;
  v_last_name     students.last_name%TYPE;
  v_dob           students.date_of_birth%TYPE;
  v_enroll_date   students.enrollment_date%TYPE;
  v_age           NUMBER;
BEGIN
  SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_dob, v_enroll_date
    FROM students
   WHERE student_id = 1020;          -- Tom Clark

  v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);

  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('STUDENT AGE CHECK');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Student      : ' || v_first_name || ' ' || v_last_name);
  DBMS_OUTPUT.PUT_LINE('Date of Birth: ' || TO_CHAR(v_dob,'DD-MON-YYYY'));
  DBMS_OUTPUT.PUT_LINE('Age          : ' || v_age);

  IF v_age < 18 THEN
    DBMS_OUTPUT.PUT_LINE('Age Group    : Minor student, parental consent required');
  ELSIF v_age <= 25 THEN
    DBMS_OUTPUT.PUT_LINE('Age Group    : Traditional student age');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Age Group    : Mature student, eligible for the evening program');
  END IF;

  -- Second, independent decision about the enrolment cohort.
  IF EXTRACT(YEAR FROM v_enroll_date) = 2023 THEN
    DBMS_OUTPUT.PUT_LINE('Cohort       : First-year cohort (2023)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Cohort       : Joined in ' || EXTRACT(YEAR FROM v_enroll_date));
  END IF;
END;
/


-- ============================================================================
-- SECTION D: CASE STATEMENTS AND EXPRESSIONS (15 pts)
-- ============================================================================

-- ===========================================
-- TASK D1: Score to Grade Conversion (Searched CASE)
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: recompute the letter grade from the raw score with PL/SQL logic and
-- then validate the grade the table already stores.
--
-- Technique notes:
--   * This is a SEARCHED CASE: it has no equality operand after CASE, only WHEN
--     <condition> pairs, which is required for range tests such as ">= 90".
--   * The NULL test is written FIRST. Any comparison with NULL evaluates to
--     UNKNOWN, so "WHEN score >= 90 THEN 'A'" would never fire for a NULL score
--     and the row would silently fall through to the ELSE branch.
--   * The IF that follows compares the two grades with an explicit NULL-safe
--     comparison, because "IF v_computed = v_stored" is UNKNOWN when either
--     side is NULL and would take the wrong branch.
DECLARE
  v_score          enrollments.score%TYPE;
  v_stored_grade   enrollments.grade%TYPE;
  v_computed_grade VARCHAR2(10);
BEGIN
  SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
   WHERE enrollment_id = 5;

  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('SCORE TO GRADE CONVERSION (enrollment_id 5)');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Score          : ' || NVL(TO_CHAR(v_score),'NULL'));
  DBMS_OUTPUT.PUT_LINE('Stored Grade   : ' || NVL(v_stored_grade,'NULL'));

  v_computed_grade :=
    CASE
      WHEN v_score IS NULL              THEN 'Not yet graded'
      WHEN v_score >= 90                THEN 'A'
      WHEN v_score >= 80                THEN 'B'
      WHEN v_score >= 70                THEN 'C'
      WHEN v_score >= 60                THEN 'D'
      ELSE                                   'F'
    END;

  DBMS_OUTPUT.PUT_LINE('Computed Grade : ' || v_computed_grade);

  -- Both sides are NVL-wrapped so the comparison is never UNKNOWN.
  IF NVL(v_computed_grade,'?') = NVL(v_stored_grade,'?') THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade,'NULL') ||
                         ', computed ' || v_computed_grade || ')');
  END IF;
END;
/

-- ===========================================
-- TASK D2: Department Building Codes (Simple CASE + CASE Expression)
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: translate a department name into a physical building/wing label and
-- separately judge whether its budget is healthy.
--
-- Technique notes:
--   * A SIMPLE CASE compares one expression against a list of literal values
--     (CASE department_name WHEN 'Computer Science' THEN ...), which is
--     shorter and faster than a searched CASE for plain equality tests.
--   * The budget status is written as a CASE EXPRESSION placed directly inside
--     the assignment, so v_status receives the label without an extra IF.
--   * The ELSE branch of a simple CASE is the catch-all that catches every
--     department that is not listed explicitly.
DECLARE
  v_dept_name   departments.department_name%TYPE;
  v_location    departments.location%TYPE;
  v_budget      departments.budget%TYPE;
  v_building    VARCHAR2(60);
  v_status      VARCHAR2(30);
BEGIN
  SELECT department_name, location, budget
    INTO v_dept_name, v_location, v_budget
    FROM departments
   WHERE department_name = 'Computer Science';

  -- SIMPLE CASE: one expression tested against several known values.
  v_building :=
    CASE v_dept_name
      WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
      WHEN 'Mathematics'      THEN 'BLD-MT | Science Wing'
      WHEN 'Business'         THEN 'BLD-BS | Commerce Wing'
      WHEN 'Engineering'      THEN 'BLD-EN | Technical Wing'
      WHEN 'Psychology'       THEN 'BLD-PS | Humanities Wing'
      ELSE                         'BLD-GN | General Wing'
    END;

  -- CASE EXPRESSION nested straight into the assignment.
  v_status :=
    CASE
      WHEN v_budget > 600000  THEN 'Well Funded'
      WHEN v_budget >= 400000 THEN 'Adequately Funded'
      ELSE                         'Underfunded'
    END;

  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('DEPARTMENT BUILDING CODES');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Department   : ' || v_dept_name);
  DBMS_OUTPUT.PUT_LINE('Location     : ' || v_location);
  DBMS_OUTPUT.PUT_LINE('Budget       : RWF ' || TO_CHAR(v_budget,'FM999,999,990'));
  DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building);
  DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_status);
END;
/

-- ===========================================
-- TASK D3: Job Title Rank (Searched CASE + IF)
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: turn a free-text job title into an ordered academic/technical rank
-- and then combine that rank with the salary to decide on promotion.
--
-- Technique notes:
--   * The first three branches use equality because the titles are stored
--     verbatim; the technical and administrative branches use LIKE '%...%' so
--     they also catch compound titles such as 'DevOps Engineer',
--     'Administrative Officer' or 'Events Coordinator'.
--   * Branches are ordered most-specific first: the equality tests run before
--     the LIKE tests, otherwise 'Full Stack Developer' could be captured by a
--     looser pattern.
--   * Two separate searched CASEs feed two variables, so both the rank number
--     and the rank label come from the same ordering.
--   * The final decision is an IF because it mixes the CASE result with the
--     salary, which no single CASE could express as cleanly.
DECLARE
  v_first_name  employees.first_name%TYPE;
  v_last_name   employees.last_name%TYPE;
  v_job_title   employees.job_title%TYPE;
  v_salary      employees.salary%TYPE;
  v_rank        NUMBER;
  v_rank_title  VARCHAR2(30);
BEGIN
  SELECT first_name, last_name, job_title, salary
    INTO v_first_name, v_last_name, v_job_title, v_salary
    FROM employees
   WHERE employee_id = 14;           -- Nina Professor

  -- CASE 1: the numeric rank.
  v_rank :=
    CASE
      WHEN v_job_title = 'Full Professor'       THEN 1
      WHEN v_job_title = 'Associate Professor'  THEN 2
      WHEN v_job_title = 'Assistant Professor'  THEN 3
      WHEN v_job_title LIKE '%Developer%'
        OR v_job_title LIKE '%Engineer%'        THEN 4
      WHEN v_job_title LIKE '%Admin%'
        OR v_job_title LIKE '%Coordinator%'     THEN 5
      ELSE                                            6
    END;

  -- CASE 2: the matching label, using the identical branch order.
  v_rank_title :=
    CASE
      WHEN v_job_title = 'Full Professor'       THEN 'Senior Academic'
      WHEN v_job_title = 'Associate Professor'  THEN 'Mid Academic'
      WHEN v_job_title = 'Assistant Professor'  THEN 'Junior Academic'
      WHEN v_job_title LIKE '%Developer%'
        OR v_job_title LIKE '%Engineer%'        THEN 'Technical Staff'
      WHEN v_job_title LIKE '%Admin%'
        OR v_job_title LIKE '%Coordinator%'     THEN 'Administrative Staff'
      ELSE                                            'General Staff'
    END;

  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('JOB TITLE RANK (employee_id 14)');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee  : ' || v_first_name || ' ' || v_last_name);
  DBMS_OUTPUT.PUT_LINE('Job Title : ' || v_job_title);
  DBMS_OUTPUT.PUT_LINE('Rank      : ' || v_rank);
  DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
  DBMS_OUTPUT.PUT_LINE('Salary    : RWF ' || TO_CHAR(v_salary,'FM999,999,990'));

  -- Rank 1 or 2 counts as "2 or better", so the test is v_rank <= 2.
  IF v_rank <= 2 AND v_salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion : Promotion eligible');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Promotion : Not eligible for promotion yet');
  END IF;
END;
/


-- ============================================================================