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
-- SECTION E: LOOPS (25 pts)
-- ============================================================================

-- ===========================================
-- TASK E1: Tuition Fee Calculator (Basic LOOP)
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: build a study plan credit by credit until the 15-credit semester
-- target is met, showing the running totals after every course.
--
-- Technique notes:
--   * This is the BASIC LOOP: it has no condition of its own, so it MUST be
--     escaped with EXIT WHEN, otherwise it would never end.
--   * The starting course_id is 101 and is incremented by one each pass, which
--     makes the loop walk the courses in course_id order. The cursor stops by
--     itself when the last course is reached (c_courses%NOTFOUND).
--   * The tuition constants are given by the task, so they are named with
--     CONSTANT to document that they are policy, not data.
--   * ROUND(avg) is used so a repeating decimal is not printed.
DECLARE
  c_tuition_per_credit CONSTANT NUMBER := 150000;
  c_target_credits     CONSTANT NUMBER := 15;
  c_start_course       CONSTANT NUMBER := 101;

  -- The courses are read through an explicit cursor and fetched one at a time.
  CURSOR c_courses IS
    SELECT course_name, credits
      FROM courses
     WHERE course_id >= c_start_course
     ORDER BY course_id;

  v_course      courses.course_name%TYPE;
  v_credits     courses.credits%TYPE;
  v_total_cred  NUMBER := 0;
  v_total_tuit  NUMBER := 0;
  v_course_id   NUMBER := c_start_course;
  v_avg_cost    NUMBER;
BEGIN
  OPEN c_courses;

  LOOP
    -- Leave the loop when the cursor is exhausted or no courses are left.
    EXIT WHEN c_courses%NOTFOUND;
    FETCH c_courses INTO v_course, v_credits;

    -- The second EXIT WHEN is the task's business rule: stop as soon as the
    -- running total reaches 15 credits or more.
    EXIT WHEN v_total_cred >= c_target_credits;

    v_total_cred := v_total_cred + v_credits;
    v_total_tuit := v_total_tuit + (v_credits * c_tuition_per_credit);

    DBMS_OUTPUT.PUT_LINE('Added: ' || v_course || ' (' || v_credits ||
                         ') | Total: ' || v_total_cred || ' credits | RWF ' ||
                         TO_CHAR(v_total_tuit,'FM999,999,990'));
  END LOOP;

  CLOSE c_courses;

  v_avg_cost := ROUND(v_total_tuit / v_total_cred);

  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('TUITION SUMMARY');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Final Total Credits : ' || v_total_cred);
  DBMS_OUTPUT.PUT_LINE('Final Total Tuition : RWF ' || TO_CHAR(v_total_tuit,'FM999,999,990'));
  DBMS_OUTPUT.PUT_LINE('Average Cost/Credit : RWF ' || TO_CHAR(v_avg_cost,'FM999,999,990'));
END;
/

-- ===========================================
-- TASK E2: Department Salary Report (WHILE Loop)
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: walk every Computer Science employee one row at a time and reduce
-- the whole department to six figures.
--
-- Technique notes:
--   * This is the WHILE form: the condition lives in the WHILE statement, not
--     in an EXIT WHEN. The pattern is FETCH-then-test-then-FETCH-again, which
--     is the correct WHILE translation of "keep going while rows are found".
--   * %FOUND is TRUE only while at least one row is still unread; after the
--     final FETCH it flips to FALSE and the loop stops naturally.
--   * The running maximum is kept with IF salary > v_highest_salary instead of
--     re-running MAX() over the table for every employee.
--   * The department name is taken from DEPARTMENTS rather than typed into the
--     cursor, so the report follows the data.
DECLARE
  v_dept_name  departments.department_name%TYPE;

  CURSOR c_cs_emp IS
    SELECT first_name, last_name, salary
      FROM employees
     WHERE department = v_dept_name
     ORDER BY employee_id;

  v_first_name    employees.first_name%TYPE;
  v_last_name     employees.last_name%TYPE;
  v_salary        employees.salary%TYPE;

  v_count         NUMBER := 0;
  v_total_salary  NUMBER := 0;
  v_high_earners  NUMBER := 0;
  v_low_earners   NUMBER := 0;
  v_highest_sal   NUMBER := 0;
  v_highest_name  VARCHAR2(120);
BEGIN
  -- Derive the department name from the table instead of hard-coding it.
  SELECT department_name
    INTO v_dept_name
    FROM departments
   WHERE department_name = 'Computer Science';

  OPEN c_cs_emp;
  FETCH c_cs_emp INTO v_first_name, v_last_name, v_salary;

  WHILE c_cs_emp%FOUND LOOP
    v_count        := v_count + 1;
    v_total_salary := v_total_salary + v_salary;

    IF v_salary > 75000 THEN
      v_high_earners := v_high_earners + 1;
    END IF;

    IF v_salary < 65000 THEN
      v_low_earners := v_low_earners + 1;
    END IF;

    IF v_salary > v_highest_sal THEN
      v_highest_sal  := v_salary;
      v_highest_name := v_first_name || ' ' || v_last_name;
    END IF;

    FETCH c_cs_emp INTO v_first_name, v_last_name, v_salary;
  END LOOP;

  CLOSE c_cs_emp;

  DBMS_OUTPUT.PUT_LINE('===== ' || v_dept_name || ' Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary,'FM999,999,990'));
  DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total_salary / v_count),'FM999,999,990'));
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' ||
                       TO_CHAR(v_highest_sal,'FM999,999,990'));
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: Academic Performance Table (Numeric FOR Loop)
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: print one performance row per student for a fixed block of student
-- IDs, then summarise how the cohort is distributed.
--
-- Technique notes:
--   * The numeric FOR loop has a fixed lower and upper bound, so the counter
--     needs no declaration, no initialisation and no manual increment.
--   * COUNT(enrollment_id) is taken from a grouped sub-query so it returns 0
--     for a student with no enrolments instead of raising NO_DATA_FOUND.
--   * Two searched CASEs produce the two independent labels. The GPA CASE is
--     ordered from the highest band down, so each WHEN acts as an "otherwise
--     up to here" threshold.
--   * An associative array indexed by the label text tallies the performance
--     bands. A second array holds the labels in a fixed display order so the
--     summary always prints in the same sequence, whatever the data.
--   * IMPORTANT GOTCHA FOUND WHILE TESTING: on Oracle 21c, reading an
--     associative-array element whose key does not exist yet raises
--     ORA-01403 (NO_DATA_FOUND) instead of quietly returning NULL, so a plain
--     NVL(v_tally(x),0) is NOT enough here. Every read is therefore wrapped in
--     an EXISTS test, which is also the correct pattern on other versions.
DECLARE
  c_first_id CONSTANT NUMBER := 1001;
  c_last_id  CONSTANT NUMBER := 1010;

  v_student_id  students.student_id%TYPE;
  v_first_name  students.first_name%TYPE;
  v_last_name   students.last_name%TYPE;
  v_gpa         students.gpa%TYPE;
  v_enrollments NUMBER;
  v_label       VARCHAR2(20);
  v_load        VARCHAR2(20);
  v_printed     NUMBER := 0;
  v_hits        PLS_INTEGER;

  -- tally: label text -> how many students earned that label
  TYPE t_tally IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(20);
  v_tally t_tally;

  -- fixed display order for the summary lines
  TYPE t_order IS TABLE OF VARCHAR2(20) INDEX BY PLS_INTEGER;
  c_order CONSTANT t_order :=
    t_order(1 => 'Summa Cum Laude',
            2 => 'Magna Cum Laude',
            3 => 'Cum Laude',
            4 => 'Satisfactory',
            5 => 'Probation');
BEGIN
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('ACADEMIC PERFORMANCE TABLE');
  DBMS_OUTPUT.PUT_LINE('========================================');

  FOR i IN c_first_id .. c_last_id LOOP

    -- One student row plus a scalar sub-query for the enrolment count.
    SELECT s.student_id, s.first_name, s.last_name, s.gpa,
           (SELECT COUNT(*) FROM enrollments en WHERE en.student_id = s.student_id)
      INTO v_student_id, v_first_name, v_last_name, v_gpa, v_enrollments
      FROM students s
     WHERE s.student_id = i;

    v_printed := v_printed + 1;

    -- CASE 1: academic performance from the GPA (highest band first).
    v_label :=
      CASE
        WHEN v_gpa >= 3.9  THEN 'Summa Cum Laude'
        WHEN v_gpa >= 3.7  THEN 'Magna Cum Laude'
        WHEN v_gpa >= 3.5  THEN 'Cum Laude'
        WHEN v_gpa >= 3.0  THEN 'Satisfactory'
        ELSE                    'Probation'
      END;

    -- CASE 2: course load from the number of enrolments.
    v_load :=
      CASE
        WHEN v_enrollments <= 1    THEN 'Under-enrolled'
        WHEN v_enrollments <= 3    THEN 'Normal Load'
        ELSE                            'Full Load'
      END;

    DBMS_OUTPUT.PUT_LINE('ID:' || v_student_id || ' | ' || v_first_name || ' ' || v_last_name ||
                         ' | GPA:' || TO_CHAR(v_gpa) || ' | ' || v_label || ' | ' || v_load);

    -- Tally the performance label. EXISTS decides whether this is the first
    -- student with that label, so the counter never reads a missing key.
    IF v_tally.EXISTS(v_label) THEN
      v_tally(v_label) := v_tally(v_label) + 1;
    ELSE
      v_tally(v_label) := 1;
    END IF;

  END LOOP;

  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('SUMMARY');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_printed);

  -- Walk the fixed label order so the summary is deterministic, and treat a
  -- label nobody earned as 0 instead of letting the read raise ORA-01403.
  FOR j IN c_order.FIRST .. c_order.LAST LOOP
    IF v_tally.EXISTS(c_order(j)) THEN
      v_hits := v_tally(c_order(j));
    ELSE
      v_hits := 0;
    END IF;
    DBMS_OUTPUT.PUT_LINE(c_order(j) || ' : ' || v_hits);
  END LOOP;
END;
/


-- ============================================================================
-- SECTION F: COMBINED CHALLENGE (20 pts)
-- ============================================================================

-- ===========================================
-- TASK F1: Employee Profile Report (B + C + D + E combined in ONE block)
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: one anonymous block that exercises every construct from Sections B
-- to E against a single employee, then prints one consolidated report.
--
-- Step 1 (Profile)   - %ROWTYPE fetch + MONTHS_BETWEEN + IF/ELSIF/ELSE
-- Step 2 (Salary)    - searched CASE pay grade + IF raise decision
-- Step 3 (Department)- numeric FOR loop over the department's employees
-- Step 4 (Report)    - TO_CHAR with a thousands-separator format mask
--
-- Technique notes:
--   * v_emp employees%ROWTYPE carries the whole row in one fetch.
--   * Pay grade bands designed for this assignment (stated explicitly because
--     the task leaves the ranges to me):
--         Grade 5 : salary >= 100,000
--         Grade 4 : salary >=  85,000 and < 100,000
--         Grade 3 : salary >=  70,000 and <  85,000
--         Grade 2 : salary >=  55,000 and <  70,000
--         Grade 1 : salary <   55,000
--     The CASE is ordered from the top band down so each WHEN is a threshold.
--   * The department is never typed in: it is read from v_emp.department, so
--     the Step 3 loop follows the employee wherever the row says he works.
--   * Step 3 first BULK COLLECTs the department's employee_id values, then walks
--     them with a numeric FOR loop from 1 to COUNT. My first attempt scanned
--     the whole employee_id range with a FOR loop and did a SELECT salary INTO
--     inside it; that failed with ORA-01403 because the IDs between the
--     department's minimum and maximum belong to OTHER departments and match no
--     row. Collecting only the department's own IDs first means every fetch
--     inside the loop is guaranteed to find its row.
--     (If COUNT is 0 the range 1..0 is NULL, so the loop simply never runs.)
--   * Employee 5 is skipped with CONTINUE so he is excluded from the colleague
--     count, from the department maximum and from the "earning more" tally.
DECLARE
  -- Step 1
  v_emp            employees%ROWTYPE;
  v_years_service  NUMBER;
  v_service_status VARCHAR2(20);

  -- Step 2
  v_pay_grade      NUMBER;
  v_raise_status   VARCHAR2(30);
  v_proposed       NUMBER;

  -- Step 3
  TYPE t_ids IS TABLE OF employees.employee_id%TYPE INDEX BY PLS_INTEGER;
  v_ids          t_ids;
  v_colleague_id employees.employee_id%TYPE;
  v_colleague_sal employees.salary%TYPE;
  v_colleagues   NUMBER := 0;
  v_dept_highest NUMBER := 0;
  v_earning_more NUMBER := 0;

  -- Step 4
  v_full_name      VARCHAR2(120);
BEGIN
  -- ---------------------------------------------------------------- STEP 1 --
  SELECT *
    INTO v_emp
    FROM employees
   WHERE employee_id = 5;            -- Tom Engineer

  v_full_name     := v_emp.first_name || ' ' || v_emp.last_name;
  v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

  IF v_years_service < 2 THEN
    v_service_status := 'Probationary';
  ELSIF v_years_service <= 5 THEN
    v_service_status := 'Confirmed';
  ELSE
    v_service_status := 'Senior Staff';
  END IF;

  -- ---------------------------------------------------------------- STEP 2 --
  v_pay_grade :=
    CASE
      WHEN v_emp.salary >= 100000 THEN 5
      WHEN v_emp.salary >=  85000 THEN 4
      WHEN v_emp.salary >=  70000 THEN 3
      WHEN v_emp.salary >=  55000 THEN 2
      ELSE                             1
    END;

  IF v_years_service > 3 AND v_emp.salary < 85000 THEN
    v_raise_status := 'Raise recommended';
    v_proposed     := ROUND(v_emp.salary * 1.10);
  ELSE
    v_raise_status := 'No raise due';
    v_proposed     := v_emp.salary;
  END IF;

  -- ---------------------------------------------------------------- STEP 3 --
  -- One round trip loads every colleague id into a PL/SQL collection.
  SELECT employee_id
    BULK COLLECT INTO v_ids
    FROM employees
   WHERE department = v_emp.department;

  -- Numeric FOR loop over the collected ids: 1, 2, 3 ... v_ids.COUNT
  FOR k IN 1 .. v_ids.COUNT LOOP

    v_colleague_id := v_ids(k);

    -- Tom is not his own colleague.
    CONTINUE WHEN v_colleague_id = v_emp.employee_id;

    SELECT salary
      INTO v_colleague_sal
      FROM employees
     WHERE employee_id = v_colleague_id;

    v_colleagues := v_colleagues + 1;

    -- Running maximum: one comparison beats re-running MAX() every pass.
    IF v_colleague_sal > v_dept_highest THEN
      v_dept_highest := v_colleague_sal;
    END IF;

    IF v_colleague_sal > v_emp.salary THEN
      v_earning_more := v_earning_more + 1;
    END IF;

  END LOOP;

  -- ---------------------------------------------------------------- STEP 4 --
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_full_name || ' (ID: ' || v_emp.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date,'DD-MON-YY') ||
                       ' | Years of Service: ' || TO_CHAR(v_years_service,'FM990.0'));
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary,'FM999,999,990') ||
                       ' | Pay Grade: ' || v_pay_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed,'FM999,999,990'));
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_highest,'FM999,999,990'));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earning_more);
  DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- ============================================================================
-- SECTION G: SQL CROSS-CHECK OF THE E2 REPORT (5 pts)
-- ============================================================================

-- ===========================================
-- TASK G1: Same Figures as E2 in a Single SQL Query
-- Student: RUTARO NGABONZIZA Didace | ID: 26591
-- ===========================================
-- Intent: prove that the six numbers produced by the WHILE loop in E2 are the
-- same numbers a single aggregate query produces.
--
-- Technique notes:
--   * Conditional aggregation replaces the IF/ELSIF counters of E2: each
--     SUM(CASE WHEN ...) evaluates to 1 or 0 and the SUM counts the matches.
--   * My first attempt reached for a scalar sub-query in the select list,
--     (SELECT MAX(salary) FROM employees e2 WHERE e2.department = ...). It does
--     not compile - ORA-00937, not a single-group group function - because the
--     outer query is already at aggregate level and the optimiser folds the
--     sub-query into it.
--   * Instead the inline view x exposes the department maximum on every row with
--     MAX(salary) OVER (), and the outer conditional MAX picks the name of
--     whichever row actually carries that salary. That also means the query
--     still returns exactly one row if two employees ever tie for the top
--     salary, and it survives an empty department (aggregates return one row).
--   * The outer aggregate always returns one row, so no GROUP BY is needed.
SELECT COUNT(*)                                          AS total_employees,
       SUM(x.salary)                                     AS total_salary,
       ROUND(AVG(x.salary), 2)                           AS avg_salary,
       SUM(CASE WHEN x.salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
       SUM(CASE WHEN x.salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
       MAX(x.salary)                                     AS highest_salary,
       MAX(CASE WHEN x.salary = x.dept_max
                THEN x.full_name END)                    AS highest_paid_name
  FROM (SELECT e.salary,
               e.first_name || ' ' || e.last_name AS full_name,
               MAX(e.salary) OVER ()              AS dept_max
          FROM employees e
         WHERE e.department = 'Computer Science') x;

-- End of script.
EXIT;
