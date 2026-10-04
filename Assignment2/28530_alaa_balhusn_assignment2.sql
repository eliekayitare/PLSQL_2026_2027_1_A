-- TASK A1(a): Department Summary --
-- Student: [Alaa Balhusn] | ID: [28530] --
-- This query displays each department's location,
-- number of employees, total salary, average salary,
-- and number of courses offered by the department.
-- A LEFT JOIN is used so departments with no employees
-- are still included in the result.
-- A correlated subquery is used to count the courses
-- belonging to each department.
SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS number_of_courses
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.location
ORDER BY total_salary_bill DESC;
-- ===========================================
-- TASK A1(b): Departments Over Budget
-- Student: Alaa Balhusn | ID: 28530
-- ===========================================

-- This query calculates the total salary bill for each department.
-- GROUP BY is used to group employees according to their department.
-- HAVING is used to display only departments where the total
-- salary bill is greater than the department budget.
-- The amount over budget is calculated by subtracting the budget
-- from the total salary bill.

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.budget
HAVING SUM(e.salary) > d.budget;
-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Alaa Balhusn | ID: 28530
-- ===========================================
-- Declare and initialize variables for the course name,
-- number of credits, semester start date, and course difficulty.
-- The course is considered a heavy course when it has
-- 3 or more credits.
-- Since DBMS_OUTPUT.PUT_LINE cannot print a BOOLEAN directly,
-- the Boolean value is converted to TRUE or FALSE text.
SET SERVEROUTPUT ON;
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;

BEGIN
    -- Determine whether the course is a heavy course
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    -- Print the course information
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY')
    );

    -- Convert BOOLEAN to text before printing
    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/
-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Alaa Balhusn | ID: 28530
-- ===========================================
-- Declare variables using %TYPE so their data types
-- match the corresponding columns in the COURSES table.
-- SELECT INTO is used to retrieve the information for
-- course_id 110 (Machine Learning).
-- If the maximum number of students is 25 or fewer,
-- display a limited seats warning.
DECLARE
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;

BEGIN
    -- Fetch the course information for course 110
    SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_students
    FROM courses
    WHERE course_id = 110;

    -- Display the course information
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

    -- Check whether the course has limited seats
    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/
-- ===========================================
-- TASK B3: Employee %ROWTYPE
-- Student: Alaa Balhusn | ID: 28530
-- ===========================================
-- Declare an employee variable using %ROWTYPE so it
-- can store the complete row from the EMPLOYEES table.
-- SELECT INTO retrieves the complete record for employee_id 22.
-- EXTRACT is used to get the hire year.
-- MONTHS_BETWEEN is used to calculate the number of
-- complete years Amy has worked at the university.
DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked NUMBER;

BEGIN
    -- Fetch the complete employee record
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    -- Calculate complete years of service
    v_years_worked := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12
    );

    -- Display employee information
    DBMS_OUTPUT.PUT_LINE(
        'Full Name: ' || v_employee.first_name || ' ' || v_employee.last_name
    );
    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );
    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || v_employee.salary
    );
    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date)
    );
    DBMS_OUTPUT.PUT_LINE(
        'Complete Years Worked: ' || v_years_worked
    );
END;
/
-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: [Alaa Balhusn] | ID: [28530]
-- ===========================================
-- This block fetches employee 1 (John Manager).
-- It uses IF/ELSIF/ELSE to check commission and salary.
-- It also calculates total potential earnings.

DECLARE
    v_employee_id    employees.employee_id%TYPE := 1;
    v_salary         employees.salary%TYPE;
    v_commission     employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT salary, commission_pct
    INTO v_salary, v_commission
    FROM employees
    WHERE employee_id = v_employee_id;

    IF v_commission IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');

    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');

    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');

    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_total_earnings := v_salary +
                        (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE('Total potential earnings: RWF ' ||
                         v_total_earnings);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee not found');
END;
/
-- ===========================================
-- TASK C2: Course Availability Check
-- Student: [Alaa Balhusn] | ID: [28530]
-- ===========================================
-- This block fetches course 103 (PL/SQL Programming).
-- It counts the students enrolled in the course.
-- IF/ELSIF/ELSE is used to determine the availability.

DECLARE
    v_course_id       courses.course_id%TYPE := 103;
    v_course_name     courses.course_name%TYPE;
    v_max_students    courses.max_students%TYPE;
    v_enrolled        NUMBER;
    v_status          VARCHAR2(100);
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = v_course_id;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = v_course_id;

    IF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';

    ELSIF v_enrolled <= v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';

    ELSIF v_enrolled < v_max_students THEN
        v_status := 'Almost full, enroll soon';

    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course not found');
END;
/
-- ===========================================
-- TASK C3: Student Age Check
-- -- Student: [Alaa Balhusn] | ID: [28530]
-- ===========================================
-- This block fetches student 1020 (Tom Clark).
-- It calculates the student's age in complete years.
-- IF/ELSIF/ELSE is used to determine the age category.
-- A separate IF checks the enrollment year.

DECLARE
    v_student_id       students.student_id%TYPE := 1020;
    v_first_name       students.first_name%TYPE;
    v_last_name        students.last_name%TYPE;
    v_date_of_birth    students.date_of_birth%TYPE;
    v_enrollment_date  students.enrollment_date%TYPE;
    v_age              NUMBER;
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_date_of_birth, v_enrollment_date
    FROM students
    WHERE student_id = v_student_id;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');

    ELSIF v_age BETWEEN 18 AND 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');

    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_enrollment_date));
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student not found');
END;
/
-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: [Alaa Balhusn] | ID: [28530]
-- ===========================================
-- This block fetches the score and stored grade
-- for enrollment_id 5.
-- A searched CASE converts the score into a letter grade.
-- The computed grade is then compared with the stored grade.

DECLARE
    v_enrollment_id  enrollments.enrollment_id%TYPE := 5;
    v_score          enrollments.score%TYPE;
    v_stored_grade   enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = v_enrollment_id;

    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    IF v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') ||
            ', computed ' || v_computed_grade || ')'
        );
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Enrollment not found');
END;
/
-- ===========================================
-- TASK D2: Department Building Codes
-- Student: [Alaa Balhusn] | ID: [28530]
-- ===========================================
-- This block fetches the Computer Science department.
-- A simple CASE assigns the department building code.
-- A CASE expression determines the budget status.

DECLARE
    v_department_name  departments.department_name%TYPE;
    v_budget           departments.budget%TYPE;
    v_building_code    VARCHAR2(50);
    v_budget_status    VARCHAR2(30);
BEGIN
    SELECT department_name, budget
    INTO v_department_name, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

    v_building_code :=
        CASE v_department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    v_budget_status :=
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || v_budget);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Department not found');
END;
/
-- ===========================================
-- TASK D3: Job Title Rank
-- Student: [Alaa Balhusn] | ID: [28530]
-- ===========================================
-- This block fetches employee 14 (Nina).
-- A searched CASE assigns a rank number and rank title
-- based on the employee's job title.
-- An IF statement checks promotion eligibility.

DECLARE
    v_employee_id   employees.employee_id%TYPE := 14;
    v_first_name    employees.first_name%TYPE;
    v_last_name     employees.last_name%TYPE;
    v_job_title     employees.job_title%TYPE;
    v_salary        employees.salary%TYPE;
    v_rank_number   NUMBER;
    v_rank_title    VARCHAR2(50);
BEGIN
    SELECT first_name, last_name, job_title, salary
    INTO v_first_name, v_last_name, v_job_title, v_salary
    FROM employees
    WHERE employee_id = v_employee_id;

    v_rank_number :=
        CASE
            WHEN v_job_title = 'Full Professor' THEN 1
            WHEN v_job_title = 'Associate Professor' THEN 2
            WHEN v_job_title = 'Assistant Professor' THEN 3
            WHEN v_job_title LIKE '%Developer%'
              OR v_job_title LIKE '%Engineer%' THEN 4
            WHEN v_job_title LIKE '%Admin%'
              OR v_job_title LIKE '%Coordinator%' THEN 5
            ELSE 6
        END;

    v_rank_title :=
        CASE
            WHEN v_job_title = 'Full Professor' THEN 'Senior Academic'
            WHEN v_job_title = 'Associate Professor' THEN 'Mid Academic'
            WHEN v_job_title = 'Assistant Professor' THEN 'Junior Academic'
            WHEN v_job_title LIKE '%Developer%'
              OR v_job_title LIKE '%Engineer%' THEN 'Technical Staff'
            WHEN v_job_title LIKE '%Admin%'
              OR v_job_title LIKE '%Coordinator%' THEN 'Administrative Staff'
            ELSE 'General Staff'
        END;

    DBMS_OUTPUT.PUT_LINE('Employee Name: ' ||
                         v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_number);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || v_salary);

    IF v_rank_number <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee not found');
END;
/
-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: [Alaa Balhusn] | ID: [28530]
-- ===========================================
-- This block adds courses in course_id order starting from 101.
-- It uses a basic LOOP and exits when total credits reach 15 or more.
-- Tuition is calculated at RWF 150,000 per credit.
-- The final total tuition and average cost per credit are displayed.

DECLARE
    v_course_id       courses.course_id%TYPE := 101;
    v_course_name     courses.course_name%TYPE;
    v_credits         courses.credits%TYPE;
    v_total_credits   NUMBER := 0;
    v_total_tuition   NUMBER := 0;
    v_tuition_per_credit CONSTANT NUMBER := 150000;
BEGIN
    LOOP
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition +
                           (v_credits * v_tuition_per_credit);

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name ||
            ' (' || v_credits || ') | Total: ' ||
            v_total_credits || ' credits | RWF ' ||
            v_total_tuition
        );

        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Final Total: RWF ' || v_total_tuition);
    DBMS_OUTPUT.PUT_LINE(
        'Average Cost per Credit: RWF ' ||
        (v_total_tuition / v_total_credits)
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course not found');
END;
/
-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: [Alaa Balhusn] | ID: [28530]
-- ===========================================
-- This block processes every Computer Science employee
-- using a WHILE loop.
-- It calculates the total salary, employee count,
-- high earners, low earners, and highest-paid employee.

DECLARE
    CURSOR c_employees IS
        SELECT first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_first_name       employees.first_name%TYPE;
    v_last_name        employees.last_name%TYPE;
    v_salary           employees.salary%TYPE;

    v_total_employees  NUMBER := 0;
    v_total_salary     NUMBER := 0;
    v_high_earners     NUMBER := 0;
    v_low_earners      NUMBER := 0;

    v_highest_salary   employees.salary%TYPE := 0;
    v_highest_name     VARCHAR2(101);

    v_more_rows        BOOLEAN := TRUE;
BEGIN
    OPEN c_employees;

    FETCH c_employees INTO v_first_name, v_last_name, v_salary;

    WHILE v_more_rows LOOP

        IF c_employees%NOTFOUND THEN
            v_more_rows := FALSE;
        ELSE
            v_total_employees := v_total_employees + 1;
            v_total_salary := v_total_salary + v_salary;

            IF v_salary > 75000 THEN
                v_high_earners := v_high_earners + 1;
            END IF;

            IF v_salary < 65000 THEN
                v_low_earners := v_low_earners + 1;
            END IF;

            IF v_salary > v_highest_salary THEN
                v_highest_salary := v_salary;
                v_highest_name := v_first_name || ' ' || v_last_name;
            END IF;

            FETCH c_employees INTO v_first_name, v_last_name, v_salary;
        END IF;

    END LOOP;

    CLOSE c_employees;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || v_total_salary);
    DBMS_OUTPUT.PUT_LINE(
        'Average Salary: RWF ' ||
        (v_total_salary / v_total_employees)
    );
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE(
        'Highest Paid: ' || v_highest_name ||
        ' - RWF ' || v_highest_salary
    );
    DBMS_OUTPUT.PUT_LINE('==========================================');

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('No Computer Science employees found');

        IF c_employees%ISOPEN THEN
            CLOSE c_employees;
        END IF;
END;
/
-- ===========================================
-- TASK E3: Numeric FOR Loop - Student Performance Report
-- Student: [Alaa Balhusn] | ID: [28530]
-- ===========================================
-- This block processes student IDs 1001 to 1010
-- using a numeric FOR loop.
-- It assigns a performance label using CASE
-- and a course-load label using another CASE.

DECLARE
    v_first_name        students.first_name%TYPE;
    v_last_name         students.last_name%TYPE;
    v_gpa               students.gpa%TYPE;
    v_enrollment_count  NUMBER;

    v_performance       VARCHAR2(30);
    v_course_load       VARCHAR2(30);

    v_students_printed  NUMBER := 0;
    v_summa             NUMBER := 0;
    v_magna             NUMBER := 0;
    v_cum_laude         NUMBER := 0;
    v_satisfactory      NUMBER := 0;
    v_probation         NUMBER := 0;
BEGIN
    FOR v_id IN 1001..1010 LOOP

        SELECT first_name, last_name, gpa
        INTO v_first_name, v_last_name, v_gpa
        FROM students
        WHERE student_id = v_id;

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE student_id = v_id;

        -- Determine academic performance
        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

        -- Determine course load
        v_course_load :=
            CASE
                WHEN v_enrollment_count <= 1 THEN 'Under-enrolled'
                WHEN v_enrollment_count <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

        DBMS_OUTPUT.PUT_LINE(
            'ID:' || v_id ||
            ' | ' || v_first_name || ' ' || v_last_name ||
            ' | GPA:' || v_gpa ||
            ' | ' || v_performance ||
            ' | ' || v_course_load
        );

        v_students_printed := v_students_printed + 1;

        -- Count each performance category
        CASE v_performance
            WHEN 'Summa Cum Laude' THEN
                v_summa := v_summa + 1;
            WHEN 'Magna Cum Laude' THEN
                v_magna := v_magna + 1;
            WHEN 'Cum Laude' THEN
                v_cum_laude := v_cum_laude + 1;
            WHEN 'Satisfactory' THEN
                v_satisfactory := v_satisfactory + 1;
            WHEN 'Probation' THEN
                v_probation := v_probation + 1;
        END CASE;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_students_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_laude);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student not found');
END;
/
-- ===========================================
-- TASK F1: Combined Employee Profile Report
-- Student: [Alaa Balhusn] | ID: [28530]
-- ===========================================
-- This block combines concepts from Sections B to E.
-- Step 1: Fetch employee 5 using %ROWTYPE and calculate years of service.
-- Step 2: Use IF/ELSIF/ELSE for service status and CASE for pay grade.
-- Pay Grade ranges:
-- Grade 1: salary below 60,000
-- Grade 2: 60,000 to 69,999
-- Grade 3: 70,000 to 79,999
-- Grade 4: 80,000 to 99,999
-- Grade 5: 100,000 or more
-- Step 3: Use a FOR loop to analyze all employees in the department.
-- Step 4: Print the complete employee profile report.

DECLARE
    -- Step 1: Full employee row using %ROWTYPE
    v_employee employees%ROWTYPE;

    v_years_service NUMBER;
    v_service_status VARCHAR2(30);

    -- Step 2: Salary analysis
    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(50);
    v_proposed_salary NUMBER;

    -- Step 3: Department analysis
    v_colleagues NUMBER := 0;
    v_highest_salary employees.salary%TYPE := 0;
    v_colleagues_earning_more NUMBER := 0;

BEGIN
    -- Fetch employee 5
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;

    -- Calculate years of service
    v_years_service :=
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12;

    -- Classify service status
    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';

    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';

    ELSE
        v_service_status := 'Senior Staff';
    END IF;


    -- Step 2: Assign pay grade using CASE
    v_pay_grade :=
        CASE
            WHEN v_employee.salary < 60000 THEN 1
            WHEN v_employee.salary < 70000 THEN 2
            WHEN v_employee.salary < 80000 THEN 3
            WHEN v_employee.salary < 100000 THEN 4
            ELSE 5
        END;

    -- Check whether a raise is recommended
    IF v_years_service > 3 AND v_employee.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_employee.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_employee.salary;
    END IF;


    -- Step 3: Analyze all employees in Tom's department
    FOR v_colleague IN (
        SELECT employee_id, salary
        FROM employees
        WHERE department = v_employee.department
    )
    LOOP

        -- Exclude Tom from the colleague count
        IF v_colleague.employee_id <> v_employee.employee_id THEN
            v_colleagues := v_colleagues + 1;

            -- Count colleagues earning more than Tom
            IF v_colleague.salary > v_employee.salary THEN
                v_colleagues_earning_more :=
                    v_colleagues_earning_more + 1;
            END IF;
        END IF;

        -- Find highest salary in the department
        IF v_colleague.salary > v_highest_salary THEN
            v_highest_salary := v_colleague.salary;
        END IF;

    END LOOP;


    -- Step 4: Print the final report
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_employee.first_name || ' ' ||
        v_employee.last_name || ' (ID: ' ||
        v_employee.employee_id || ')'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_employee.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: ' ||
        TO_CHAR(v_employee.hire_date, 'DD-MON-RR') ||
        ' | Years of Service: ' ||
        TO_CHAR(v_years_service, 'FM0.0')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' || v_service_status
    );

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_employee.salary, 'FM999,999') ||
        ' | Pay Grade: ' || v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' || v_raise_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, 'FM999,999')
    );

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Colleagues: ' || v_colleagues
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Highest Salary: RWF ' ||
        TO_CHAR(v_highest_salary, 'FM999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' ||
        v_colleagues_earning_more
    );

    DBMS_OUTPUT.PUT_LINE('========================================');

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee 5 not found');
END;
/
-- ===========================================
-- TASK G1: SQL - Computer Science Salary Report
-- Student: [Alaa Balhusn] | ID: [28530]
-- ===========================================
-- This plain SQL query produces the same figures
-- as the E2 Computer Science Salary Report.
-- It calculates total employees, total salary,
-- average salary, high earners, low earners,
-- and the highest-paid employee.

SELECT
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    AVG(salary) AS average_salary,
    SUM(CASE
            WHEN salary > 75000 THEN 1
            ELSE 0
        END) AS high_earners,
    SUM(CASE
            WHEN salary < 65000 THEN 1
            ELSE 0
        END) AS low_earners,
    MAX(first_name || ' ' || last_name)
        KEEP (DENSE_RANK FIRST ORDER BY salary DESC)
        AS highest_paid_employee,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';