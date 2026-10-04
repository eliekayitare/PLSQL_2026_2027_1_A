-- ============================================================
-- File    : 28478_melissa_assignment2.sql
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Student : Melissa | ID: 28478
-- Date    : October 2026
-- ============================================================

SET SERVEROUTPUT ON


-- ============================================================
-- SECTION A: SQL RECAP (10 pts)
-- ============================================================

-- ===========================================
-- TASK A1(a): Department Summary Query
-- Student: Melissa | ID: 28478
-- ===========================================
-- LEFT JOIN keeps departments with no employees (they show 0).
-- A correlated subquery counts courses separately to avoid a cross-product
-- that would inflate both employee and course counts in the same query.
-- Results ordered by total salary bill descending.

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id)                           AS num_employees,
    NVL(SUM(e.salary), 0)                          AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2)                AS avg_salary,
    (SELECT COUNT(*)
       FROM courses c
      WHERE c.department = d.department_name)       AS num_courses
FROM departments d
    LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;


-- ===========================================
-- TASK A1(b): Departments Over Budget
-- Student: Melissa | ID: 28478
-- ===========================================
-- GROUP BY aggregates salary per department.
-- HAVING keeps only those where the total salary bill exceeds the budget.

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary)            AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
    JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;


-- ============================================================
-- SECTION B: VARIABLES, %TYPE, %ROWTYPE AND DBMS_OUTPUT (15 pts)
-- ============================================================

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Melissa | ID: 28478
-- ===========================================
-- Declares four variables of different types and prints them.
-- BOOLEAN cannot be passed to DBMS_OUTPUT directly, so an IF block
-- converts it to the string 'TRUE' or 'FALSE' before printing.

DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits     NUMBER(1)     := 4;
    v_start_date  DATE          := DATE '2024-09-01';
    v_is_heavy    BOOLEAN;
    v_heavy_text  VARCHAR2(5);
BEGIN
    IF v_credits >= 3 THEN
        v_is_heavy   := TRUE;
        v_heavy_text := 'TRUE';
    ELSE
        v_is_heavy   := FALSE;
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: '         || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: '        || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: '   || v_heavy_text);
END;
/


-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Melissa | ID: 28478
-- ===========================================
-- Fetches course_id 110 (Machine Learning) using SELECT INTO.
-- %TYPE anchors each variable to its column so types always match the schema.
-- An extra warning is printed if max_students is 25 or fewer.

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

    DBMS_OUTPUT.PUT_LINE('Course Name  : ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor   : ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits      : ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students : ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/


-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Melissa | ID: 28478
-- ===========================================
-- Fetches the full row for employee_id 22 (Amy, Full Professor) into a
-- single %ROWTYPE variable, giving access to all columns without declaring
-- each one individually.
-- EXTRACT gives the hire year; TRUNC(MONTHS_BETWEEN / 12) gives complete years.

DECLARE
    v_emp           employees%ROWTYPE;
    v_hire_year     NUMBER;
    v_years_service NUMBER;
BEGIN
    SELECT * INTO v_emp
      FROM employees
     WHERE employee_id = 22;

    v_hire_year     := EXTRACT(YEAR FROM v_emp.hire_date);
    v_years_service := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name   : ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department  : ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary      : RWF ' || v_emp.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year   : ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_service || ' complete year(s)');
END;
/


-- ============================================================
-- SECTION C: IF / ELSIF / ELSE CONDITIONS (15 pts)
-- ============================================================

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Melissa | ID: 28478
-- ===========================================
-- Fetches employee_id 1 (John, Manager).
-- IF/ELSIF/ELSE evaluates four salary and commission combinations in priority
-- order and prints exactly one message.
-- NVL(commission_pct, 0) prevents a NULL arithmetic error in the earnings total.

DECLARE
    v_emp     employees%ROWTYPE;
    v_total   NUMBER;
    v_message VARCHAR2(200);
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 1;

    v_total := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));

    IF    v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
        v_message := 'High-value manager with commission';
    ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
        v_message := 'Manager with commission, standard tier';
    ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
        v_message := 'Senior employee, consider adding a commission incentive';
    ELSE
        v_message := 'Standard employee profile';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Employee                : ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Status                  : ' || v_message);
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || v_total);
END;
/


-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Melissa | ID: 28478
-- ===========================================
-- Fetches course_id 103 (PL/SQL Programming) and counts current enrollments.
-- IF/ELSIF/ELSE checks four thresholds written as fractions of max_students
-- so the logic works for any class size, not just this one course.

DECLARE
    v_course_name  courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
    v_status       VARCHAR2(100);
BEGIN
    SELECT course_name, max_students INTO v_course_name, v_max_students
      FROM courses WHERE course_id = 103;

    SELECT COUNT(*) INTO v_enrolled
      FROM enrollments WHERE course_id = 103;

    IF    v_enrolled < v_max_students * 0.5  THEN v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled <= v_max_students * 0.8 THEN v_status := 'Filling up, limited seats';
    ELSIF v_enrolled < v_max_students        THEN v_status := 'Almost full, enroll soon';
    ELSE                                          v_status := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course Name  : ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Max Capacity : ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Enrolled     : ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Status       : ' || v_status);
END;
/


-- ===========================================
-- TASK C3: Student Age Check
-- Student: Melissa | ID: 28478
-- ===========================================
-- Fetches student_id 1020 (Tom Clark).
-- Age in whole years uses TRUNC(MONTHS_BETWEEN(SYSDATE, dob) / 12) as required.
-- Two separate IF blocks: first for age bracket, second for enrollment year.

DECLARE
    v_student   students%ROWTYPE;
    v_age       NUMBER;
    v_enroll_yr NUMBER;
BEGIN
    SELECT * INTO v_student FROM students WHERE student_id = 1020;

    v_age       := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);
    v_enroll_yr := EXTRACT(YEAR FROM v_student.enrollment_date);

    DBMS_OUTPUT.PUT_LINE('Student : ' || v_student.first_name || ' ' || v_student.last_name);
    DBMS_OUTPUT.PUT_LINE('Age     : ' || v_age);

    -- Age bracket check
    IF    v_age < 18  THEN
        DBMS_OUTPUT.PUT_LINE('Category: Minor student, parental consent required');
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Category: Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Category: Mature student, eligible for the evening program');
    END IF;

    -- Enrollment year check (separate IF as required)
    IF v_enroll_yr = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('Cohort  : First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cohort  : Joined in ' || v_enroll_yr);
    END IF;
END;
/


-- ============================================================
-- SECTION D: CASE STATEMENTS AND EXPRESSIONS (15 pts)
-- ============================================================

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Melissa | ID: 28478
-- ===========================================
-- Fetches enrollment_id 78. A searched CASE converts the score to a letter grade.
-- IS NULL is checked first so a missing score never falls into a numeric range.
-- The computed grade is compared with the stored grade and a match message is printed.

DECLARE
    v_score          enrollments.score%TYPE;
    v_stored_grade   enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(15);
    v_match_msg      VARCHAR2(100);
BEGIN
    SELECT score, grade INTO v_score, v_stored_grade
      FROM enrollments WHERE enrollment_id = 78;

    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90   THEN 'A'
            WHEN v_score >= 80   THEN 'B'
            WHEN v_score >= 70   THEN 'C'
            WHEN v_score >= 60   THEN 'D'
            ELSE                      'F'
        END;

    IF v_stored_grade = v_computed_grade THEN
        v_match_msg := 'Grade match: YES';
    ELSE
        v_match_msg := 'Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL')
                       || ', computed ' || v_computed_grade || ')';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Enrollment ID  : 78');
    DBMS_OUTPUT.PUT_LINE('Score          : ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade   : ' || NVL(v_stored_grade, 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Computed Grade : ' || v_computed_grade);
    DBMS_OUTPUT.PUT_LINE(v_match_msg);
END;
/


-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Melissa | ID: 28478
-- ===========================================
-- Fetches the Computer Science department row.
-- Simple CASE (CASE value WHEN literal) maps department name to building code.
-- Searched CASE expression inside PUT_LINE prints the budget status inline.

DECLARE
    v_dept     departments%ROWTYPE;
    v_building VARCHAR2(50);
BEGIN
    SELECT * INTO v_dept FROM departments
     WHERE department_name = 'Computer Science';

    v_building :=
        CASE v_dept.department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics'      THEN 'BLD-MT | Science Wing'
            WHEN 'Business'         THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering'      THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology'       THEN 'BLD-PS | Humanities Wing'
            ELSE                         'BLD-GN | General Wing'
        END;

    DBMS_OUTPUT.PUT_LINE('Department   : ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Location     : ' || v_dept.location);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building);
    DBMS_OUTPUT.PUT_LINE('Budget       : RWF ' || TO_CHAR(v_dept.budget, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' ||
        CASE
            WHEN v_dept.budget > 600000                  THEN 'Well Funded'
            WHEN v_dept.budget BETWEEN 400000 AND 600000 THEN 'Adequately Funded'
            ELSE                                              'Underfunded'
        END);
END;
/


-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Melissa | ID: 28478
-- ===========================================
-- Fetches employee_id 14 (Nina, Assistant Professor).
-- Two separate searched CASE expressions assign rank number and rank title.
-- LIKE patterns match Developer/Engineer and Admin/Coordinator groups.
-- IF checks promotion eligibility: rank <= 2 AND salary < 100,000.

DECLARE
    v_emp        employees%ROWTYPE;
    v_rank_num   NUMBER;
    v_rank_title VARCHAR2(30);
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 14;

    v_rank_num :=
        CASE
            WHEN v_emp.job_title = 'Full Professor'      THEN 1
            WHEN v_emp.job_title = 'Associate Professor' THEN 2
            WHEN v_emp.job_title = 'Assistant Professor' THEN 3
            WHEN v_emp.job_title LIKE '%Developer%'
              OR v_emp.job_title LIKE '%Engineer%'       THEN 4
            WHEN v_emp.job_title LIKE '%Admin%'
              OR v_emp.job_title LIKE '%Coordinator%'    THEN 5
            ELSE                                              6
        END;

    v_rank_title :=
        CASE
            WHEN v_emp.job_title = 'Full Professor'      THEN 'Senior Academic'
            WHEN v_emp.job_title = 'Associate Professor' THEN 'Mid Academic'
            WHEN v_emp.job_title = 'Assistant Professor' THEN 'Junior Academic'
            WHEN v_emp.job_title LIKE '%Developer%'
              OR v_emp.job_title LIKE '%Engineer%'       THEN 'Technical Staff'
            WHEN v_emp.job_title LIKE '%Admin%'
              OR v_emp.job_title LIKE '%Coordinator%'    THEN 'Administrative Staff'
            ELSE                                              'General Staff'
        END;

    DBMS_OUTPUT.PUT_LINE('Employee  : ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title : ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank      : ' || v_rank_num || ' - ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary    : RWF ' || TO_CHAR(v_emp.salary, '999,999'));

    IF v_rank_num <= 2 AND v_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion : Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Promotion : Not eligible for promotion yet');
    END IF;
END;
/


-- ============================================================
