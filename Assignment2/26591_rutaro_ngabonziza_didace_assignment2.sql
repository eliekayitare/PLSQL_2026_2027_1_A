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