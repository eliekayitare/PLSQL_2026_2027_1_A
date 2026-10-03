SECTION A
-- ===========================================
-- TASK A1: SQL Recap 
-- Student: MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================
--a)
SELECT D.DEPARTMENT_NAME,
       D.LOCATION,
       COUNT(DISTINCT E.EMPLOYEE_ID) AS TOTAL_EMPLOYEES,
       ROUND(AVG(E.SALARY), 2) AS AVG_SALARY,
       COUNT(DISTINCT C.COURSE_ID) AS TOTAL_COURSES
FROM DEPARTMENTS D
LEFT JOIN EMPLOYEES E
    ON D.DEPARTMENT_NAME = E.DEPARTMENT
LEFT JOIN COURSES C
    ON D.DEPARTMENT_NAME = C.DEPARTMENT
GROUP BY D.DEPARTMENT_NAME, D.LOCATION
ORDER BY TOTAL_EMPLOYEES DESC;

--b)

SELECT D.DEPARTMENT_NAME,
       D.BUDGET,
       SUM(E.SALARY) AS TOTAL_SALARY_BILL,
       SUM(E.SALARY) - D.BUDGET AS AMOUNT_OVER_BUDGET
FROM DEPARTMENTS D
JOIN EMPLOYEES E
    ON D.DEPARTMENT_NAME = E.DEPARTMENT
GROUP BY D.DEPARTMENT_NAME, D.BUDGET
HAVING SUM(E.SALARY) > D.BUDGET;

SECTION B
-- ===========================================
-- TASK B1:  Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT
-- Student: MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_course_name    VARCHAR2(100) := 'Database Management Systems';
    v_credits        NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course   BOOLEAN;
BEGIN
    v_heavy_course := v_credits >= 3;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));

    -- Convert BOOLEAN to text before printing
    DBMS_OUTPUT.PUT_LINE(
        'Heavy Course: ' ||
        CASE
            WHEN v_heavy_course THEN 'TRUE'
            ELSE 'FALSE'
        END
    );
END;
/

-- ===========================================
-- TASK B2:  Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT
-- Student: MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_course_name  COURSES.COURSE_NAME%TYPE;
    v_instructor   COURSES.INSTRUCTOR%TYPE;
    v_credits      COURSES.CREDITS%TYPE;
    v_max_students COURSES.MAX_STUDENTS%TYPE;
BEGIN
    SELECT COURSE_NAME, INSTRUCTOR, CREDITS, MAX_STUDENTS
    INTO   v_course_name, v_instructor, v_credits, v_max_students
    FROM COURSES
    WHERE COURSE_ID = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/

-- ===========================================
-- TASK B3:  Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT
-- Student: MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_employee EMPLOYEES%ROWTYPE;
    v_years_worked NUMBER;
BEGIN
    SELECT * INTO v_employee FROM EMPLOYEES
    WHERE EMPLOYEE_ID = 22;

    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.HIRE_DATE) / 12 );

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_employee.FIRST_NAME || ' ' || v_employee.LAST_NAME);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.DEPARTMENT);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.SALARY );
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_employee.HIRE_DATE));
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);
END;
/

SECTION C

-- ===========================================
-- TASK C1:  IF / ELSIF / ELSE Conditions
-- Student: MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_employee EMPLOYEES%ROWTYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM EMPLOYEES
    WHERE EMPLOYEE_ID = 1;

    v_total_earnings := v_employee.SALARY
                       + (v_employee.SALARY * NVL(v_employee.COMMISSION_PCT, 0));

    IF v_employee.COMMISSION_PCT IS NOT NULL
       AND v_employee.SALARY > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');

    ELSIF v_employee.COMMISSION_PCT IS NOT NULL
          AND v_employee.SALARY <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier' );

    ELSIF v_employee.COMMISSION_PCT IS NULL
          AND v_employee.SALARY > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');

    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile' );

    END IF;

    DBMS_OUTPUT.PUT_LINE('Total potential earnings: ' || v_total_earnings );
END;
/

-- ===========================================
-- TASK C2:  IF / ELSIF / ELSE Conditions
-- Student: MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_course_id       COURSES.COURSE_ID%TYPE;
    v_course_name     COURSES.COURSE_NAME%TYPE;
    v_max_students    COURSES.MAX_STUDENTS%TYPE;
    v_enrolled        NUMBER;
    v_status          VARCHAR2(100);
BEGIN
    -- Fetch course information
    SELECT COURSE_ID, COURSE_NAME, MAX_STUDENTS
    INTO v_course_id, v_course_name, v_max_students
    FROM COURSES
    WHERE COURSE_ID = 103;

    -- Count students enrolled in the course
    SELECT COUNT(*)
    INTO v_enrolled
    FROM ENROLLMENTS
    WHERE COURSE_ID = v_course_id;

    -- Determine availability
    IF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';

    ELSIF v_enrolled <= v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';

    ELSIF v_enrolled < v_max_students THEN
        v_status := 'Almost full, enroll soon';

    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    -- Print results
    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
END;
/

-- ===========================================
-- TASK C3:  IF / ELSIF / ELSE Conditions
-- Student: MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_student STUDENTS%ROWTYPE;
    v_age     NUMBER;
    v_year    NUMBER;
BEGIN
    -- Fetch student 1020
    SELECT *
    INTO v_student
    FROM STUDENTS
    WHERE STUDENT_ID = 1020;

    -- Calculate age in whole years
    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.DATE_OF_BIRTH) / 12);

    -- Print student information
    DBMS_OUTPUT.PUT_LINE('Student: ' || v_student.FIRST_NAME || ' ' || v_student.LAST_NAME);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    -- Check age category
    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required' );

    ELSIF v_age BETWEEN 18 AND 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age' );

    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program' );
    END IF;

    -- Check enrollment year separately
    v_year := EXTRACT(YEAR FROM v_student.ENROLLMENT_DATE);

    IF v_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)' );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || v_year);
    END IF;
END;
/

SECTION D

-- ===========================================
-- TASK D1:  CASE Statements and Expressions
-- Student: MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_score          ENROLLMENTS.SCORE%TYPE;
    v_stored_grade   ENROLLMENTS.GRADE%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    -- Fetch score and stored grade
    SELECT SCORE, GRADE
    INTO v_score, v_stored_grade
    FROM ENROLLMENTS
    WHERE ENROLLMENT_ID = 5;

    -- Convert score to grade
    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    -- Print the score and grades
    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade);
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    -- Compare stored and computed grades
    IF v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' || v_stored_grade ||
            ', computed ' || v_computed_grade || ')'
        );
    END IF;
END;
/

-- ===========================================
-- TASK D2:  CASE Statements and Expressions
-- Student: MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_department DEPARTMENTS%ROWTYPE;
    v_building_code VARCHAR2(50);
BEGIN
    -- Fetch the Computer Science department
    SELECT *
    INTO v_department
    FROM DEPARTMENTS
    WHERE DEPARTMENT_NAME = 'Computer Science';

    -- Simple CASE for building code
    v_building_code :=
        CASE v_department.DEPARTMENT_NAME
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department.DEPARTMENT_NAME );

    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code );

    -- CASE expression for budget status
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' ||
        CASE
            WHEN v_department.BUDGET > 600000 THEN 'Well Funded'
            WHEN v_department.BUDGET >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END
    );

    DBMS_OUTPUT.PUT_LINE('Budget: ' || v_department.BUDGET);
END;
/

-- ===========================================
-- TASK D3:  CASE Statements and Expressions
-- Student: MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_employee      EMPLOYEES%ROWTYPE;
    v_rank_number   NUMBER;
    v_rank_title    VARCHAR2(50);
BEGIN
    -- Fetch employee 14
    SELECT *
    INTO v_employee
    FROM EMPLOYEES
    WHERE EMPLOYEE_ID = 14;

    -- Assign rank number and rank title
    CASE
        WHEN v_employee.JOB_TITLE = 'Full Professor' THEN
            v_rank_number := 1;
            v_rank_title := 'Senior Academic';

        WHEN v_employee.JOB_TITLE = 'Associate Professor' THEN
            v_rank_number := 2;
            v_rank_title := 'Mid Academic';

        WHEN v_employee.JOB_TITLE = 'Assistant Professor' THEN
            v_rank_number := 3;
            v_rank_title := 'Junior Academic';

        WHEN v_employee.JOB_TITLE LIKE '%Developer%'
          OR v_employee.JOB_TITLE LIKE '%Engineer%' THEN
            v_rank_number := 4;
            v_rank_title := 'Technical Staff';

        WHEN v_employee.JOB_TITLE LIKE '%Admin%'
          OR v_employee.JOB_TITLE LIKE '%Coordinator%' THEN
            v_rank_number := 5;
            v_rank_title := 'Administrative Staff';

        ELSE
            v_rank_number := 6;
            v_rank_title := 'General Staff';
    END CASE;

    -- Print employee information
    DBMS_OUTPUT.PUT_LINE(
        'Employee Name: ' ||
        v_employee.FIRST_NAME || ' ' || v_employee.LAST_NAME
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_employee.JOB_TITLE
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank Number: ' || v_rank_number
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank Title: ' || v_rank_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: ' || v_employee.SALARY
    );

    -- Check promotion eligibility
    IF v_rank_number <= 2 AND v_employee.SALARY < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/

SECTION E

-- ===========================================
-- TASK E1: LOOPS
-- Student: MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- =========================================== 


