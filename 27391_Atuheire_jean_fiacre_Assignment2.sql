
SET SERVEROUTPUT ON SIZE UNLIMITED;


 INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
 ASSIGNMENT 2
 Student: [ATUHEITRE JEAN FIACRE]
Student ID: [27391 ]


A1(a) Department summary


 TASK A1(a): Department Summary
 Student: [Your Name] | ID: [Your ID]


SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS employee_count,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS average_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS course_count
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.location
ORDER BY
    total_salary_bill DESC;


    A1(b) Departments over budget

   
 TASK A1(b): Departments Over Budget
 Student: [Your Name] | ID: [Your ID]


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
HAVING SUM(e.salary) > d.budget
ORDER BY
    amount_over_budget DESC;

    SECTION B

    B1 //Variables and DBMS_OUTPUT

   
 TASK B1: Variables and DBMS_OUTPUT
 Student: [Your Name] | ID: [Your ID]


DECLARE
    v_course_name VARCHAR2(100);
    v_credits     NUMBER(1);
    v_start_date  DATE;
    v_heavy       BOOLEAN;
BEGIN
    // Initialize the variables
    v_course_name := 'Database Management Systems';
    v_credits := 4;
    v_start_date := DATE '2024-09-01';

    // TRUE when credits are 3 or more
    v_heavy := v_credits >= 3;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY')
    );

    -- BOOLEAN cannot be printed directly
    IF v_heavy THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/

B2/ %TYPE and SELECT INTO

 
TASK B2: SELECT INTO with %TYPE
 Student: [Your Name] | ID: [Your ID]


DECLARE
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits     courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT
        course_name,
        instructor,
        credits,
        max_students
    INTO
        v_course_name,
        v_instructor,
        v_credits,
        v_max_students
    FROM courses
    WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/


B3  %ROWTYPE


TASK B3: %ROWTYPE Employee Record
 Student: [Your Name] | ID: [Your ID]


DECLARE
    v_employee employees%ROWTYPE;
    v_years    NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_years :=
        TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' ||
        v_employee.first_name || ' ' ||
        v_employee.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || TO_CHAR(v_employee.salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' ||
        EXTRACT(YEAR FROM v_employee.hire_date)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Complete Years Worked: ' || v_years
    );
END;
/



SECTION C  /  IF / ELSIF / ELSE

C1  Employee Commission Checker



DECLARE
    v_salary        employees.salary%TYPE;
    v_commission    employees.commission_pct%TYPE;
    v_first_name    employees.first_name%TYPE;
    v_last_name     employees.last_name%TYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT
        first_name,
        last_name,
        salary,
        commission_pct
    INTO
        v_first_name,
        v_last_name,
        v_salary,
        v_commission
    FROM employees
    WHERE employee_id = 1;

    IF v_commission IS NOT NULL AND v_salary > 80000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'High-value manager with commission'
        );

    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Manager with commission, standard tier'
        );

    ELSIF v_commission IS NULL AND v_salary > 90000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Standard employee profile'
        );

    END IF;

    v_total_earnings :=
        v_salary + (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' ||
        v_first_name || ' ' || v_last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Potential Earnings: RWF ' ||
        TO_CHAR(v_total_earnings, '999,999.00')
    );
END;
/

C2  Course Availability Check


 Student: [Your Name] | ID: [Your ID]


DECLARE
    v_course_name   courses.course_name%TYPE;
    v_max_students  courses.max_students%TYPE;
    v_enrolled      NUMBER;
    v_status        VARCHAR2(100);
BEGIN
    SELECT
        course_name,
        max_students
    INTO
        v_course_name,
        v_max_students
    FROM courses
    WHERE course_id = 103;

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

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability: ' || v_status);
END;
/


C3 // Student Age Check

 TASK C3: Student Age Check
 Student: [Your Name] | ID: [Your ID]

DECLARE
    v_first_name       students.first_name%TYPE;
    v_last_name        students.last_name%TYPE;
    v_date_of_birth    students.date_of_birth%TYPE;
    v_enrollment_date  students.enrollment_date%TYPE;
    v_age              NUMBER;
BEGIN
    SELECT
        first_name,
        last_name,
        date_of_birth,
        enrollment_date
    INTO
        v_first_name,
        v_last_name,
        v_date_of_birth,
        v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    v_age :=
        TRUNC(
            MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
        );

    DBMS_OUTPUT.PUT_LINE(
        'Student: ' ||
        v_first_name || ' ' || v_last_name
    );

    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Minor student, parental consent required'
        );

    ELSIF v_age <= 25 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Traditional student age'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Mature student, eligible for the evening program'
        );

    END IF;

    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN

        DBMS_OUTPUT.PUT_LINE(
            'First-year cohort (2023)'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' ||
            EXTRACT(YEAR FROM v_enrollment_date)
        );

    END IF;
END;
/



SECTION D /CASE STATEMENTS


D1/ Score to Grade Conversion

Enrollment ID = 5.


 TASK D1: Score to Grade Conversion
 Student: [Your Name] | ID: [Your ID]


DECLARE
    v_score          enrollments.score%TYPE;
    v_stored_grade   enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT
        score,
        grade
    INTO
        v_score,
        v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    DBMS_OUTPUT.PUT_LINE(
        'Score: ' || NVL(TO_CHAR(v_score), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Stored Grade: ' || NVL(v_stored_grade, 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Computed Grade: ' || v_computed_grade
    );

    IF NVL(v_stored_grade, 'NULL') = v_computed_grade THEN

        DBMS_OUTPUT.PUT_LINE('Grade match: YES');

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' ||
            NVL(v_stored_grade, 'NULL') ||
            ', computed ' ||
            v_computed_grade || ')'
        );

    END IF;
END;
/

D2/ Department Building Codes



 TASK D2: Department Building Codes
Student: [Your Name] | ID: [Your ID]

DECLARE
    v_department_name departments.department_name%TYPE;
    v_budget          departments.budget%TYPE;
    v_building_code   VARCHAR2(50);
    v_budget_status   VARCHAR2(30);
BEGIN
    SELECT
        department_name,
        budget
    INTO
        v_department_name,
        v_budget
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

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_department_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Building Code: ' || v_building_code
    );

    DBMS_OUTPUT.PUT_LINE(
        'Budget: RWF ' || TO_CHAR(v_budget, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Budget Status: ' || v_budget_status
    );
END;
/
D3 /Job Title Rank

Employee 14 is Nina, Assistant Professor.


TASK D3: Job Title Rank
Student: [Your Name] | ID: [Your ID]


DECLARE
    v_first_name employees.first_name%TYPE;
    v_last_name  employees.last_name%TYPE;
    v_job_title  employees.job_title%TYPE;
    v_salary     employees.salary%TYPE;

    v_rank_number NUMBER;
    v_rank_title  VARCHAR2(50);
BEGIN
    SELECT
        first_name,
        last_name,
        job_title,
        salary
    INTO
        v_first_name,
        v_last_name,
        v_job_title,
        v_salary
    FROM employees
    WHERE employee_id = 14;

    CASE
        WHEN v_job_title = 'Full Professor' THEN
            v_rank_number := 1;
            v_rank_title := 'Senior Academic';

        WHEN v_job_title = 'Associate Professor' THEN
            v_rank_number := 2;
            v_rank_title := 'Mid Academic';

        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank_number := 3;
            v_rank_title := 'Junior Academic';

        WHEN v_job_title LIKE '%Developer%'
          OR v_job_title LIKE '%Engineer%' THEN
            v_rank_number := 4;
            v_rank_title := 'Technical Staff';

        WHEN v_job_title LIKE '%Admin%'
          OR v_job_title LIKE '%Coordinator%' THEN
            v_rank_number := 5;
            v_rank_title := 'Administrative Staff';

        ELSE
            v_rank_number := 6;
            v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' ||
        v_first_name || ' ' || v_last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank Number: ' || v_rank_number
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank Title: ' || v_rank_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || TO_CHAR(v_salary, '999,999')
    );

    IF v_rank_number <= 2 AND v_salary < 100000 THEN

        DBMS_OUTPUT.PUT_LINE('Promotion eligible');

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Not eligible for promotion yet'
        );

    END IF;
END;
/
SECTION E — LOOPS


E1 /: Tuition Fee Calculator

Tuition = RWF 150,000 per credit.

Starting course ID = 101.


 TASK E1: Basic LOOP - Tuition Fee Calculator
   Student: [Your Name] | ID: [Your ID]


DECLARE
    v_course_id    courses.course_id%TYPE := 101;
    v_course_name  courses.course_name%TYPE;
    v_credits      courses.credits%TYPE;

    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;

    c_fee_per_credit CONSTANT NUMBER := 150000;
BEGIN

    LOOP

        SELECT
            course_name,
            credits
        INTO
            v_course_name,
            v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits :=
            v_total_credits + v_credits;

        v_total_tuition :=
            v_total_tuition +
            (v_credits * c_fee_per_credit);

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name ||
            ' (' || v_credits || ')' ||
            ' | Total: ' || v_total_credits ||
            ' credits | RWF ' ||
            TO_CHAR(v_total_tuition, '999,999')
        );

        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        '-----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Final Total Credits: ' || v_total_credits
    );

    DBMS_OUTPUT.PUT_LINE(
        'Final Tuition: RWF ' ||
        TO_CHAR(v_total_tuition, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Cost per Credit: RWF ' ||
        TO_CHAR(
            v_total_tuition / v_total_credits,
            '999,999.00'
        )
    );
END;
/



E2/ Department Salary Report



 TASK E2: WHILE Loop - Department Salary Report
 Student: [Your Name] | ID: [Your ID]


DECLARE

    CURSOR c_employees IS
        SELECT
            employee_id,
            first_name,
            last_name,
            salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_employee_id employees.employee_id%TYPE;
    v_first_name  employees.first_name%TYPE;
    v_last_name   employees.last_name%TYPE;
    v_salary      employees.salary%TYPE;

    v_total_employees NUMBER := 0;
    v_total_salary    NUMBER := 0;
    v_high_earners    NUMBER := 0;
    v_low_earners     NUMBER := 0;

    v_highest_salary NUMBER := 0;
    v_highest_name   VARCHAR2(200);

    v_cursor_open BOOLEAN := FALSE;

BEGIN

    OPEN c_employees;
    v_cursor_open := TRUE;

    FETCH c_employees
    INTO
        v_employee_id,
        v_first_name,
        v_last_name,
        v_salary;

    WHILE c_employees%FOUND LOOP

        v_total_employees :=
            v_total_employees + 1;

        v_total_salary :=
            v_total_salary + v_salary;

        IF v_salary > 75000 THEN
            v_high_earners :=
                v_high_earners + 1;
        END IF;

        IF v_salary < 65000 THEN
            v_low_earners :=
                v_low_earners + 1;
        END IF;

        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;

            v_highest_name :=
                v_first_name || ' ' || v_last_name;
        END IF;

        FETCH c_employees
        INTO
            v_employee_id,
            v_first_name,
            v_last_name,
            v_salary;

    END LOOP;

    CLOSE c_employees;
    v_cursor_open := FALSE;

    DBMS_OUTPUT.PUT_LINE(
        '===== Computer Science Salary Report ====='
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Employees: ' || v_total_employees
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Salary Bill: RWF ' ||
        TO_CHAR(v_total_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Salary: RWF ' ||
        TO_CHAR(
            v_total_salary / NULLIF(v_total_employees, 0),
            '999,999.00'
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'High Earners (>75k): ' || v_high_earners
    );

    DBMS_OUTPUT.PUT_LINE(
        'Low Earners (<65k): ' || v_low_earners
    );

    DBMS_OUTPUT.PUT_LINE(
        'Highest Paid: ' ||
        v_highest_name ||
        ' - RWF ' ||
        TO_CHAR(v_highest_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        '=========================================='
    );

EXCEPTION
    WHEN OTHERS THEN

        IF v_cursor_open THEN
            CLOSE c_employees;
        END IF;

        RAISE;
END;
/



E3 /  Academic Performance


IDs 1001 through 1010
student name
GPA
enrollment count
first CASE = academic performance
second CASE = course load
number of students
count per performance label.


 TASK E3: FOR Loop - Academic Performance Table
 Student: [Your Name] | ID: [Your ID]


DECLARE

    v_first_name students.first_name%TYPE;
    v_last_name  students.last_name%TYPE;
    v_gpa        students.gpa%TYPE;
    v_enrollments NUMBER;

    v_performance VARCHAR2(30);
    v_course_load VARCHAR2(30);

    v_students_printed NUMBER := 0;

    v_summa NUMBER := 0;
    v_magna NUMBER := 0;
    v_cum   NUMBER := 0;
    v_satisfactory NUMBER := 0;
    v_probation NUMBER := 0;

BEGIN

    DBMS_OUTPUT.PUT_LINE(
        '============================================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Academic Performance Table'
    );

    DBMS_OUTPUT.PUT_LINE(
        '============================================================'
    );

    FOR i IN 1001..1010 LOOP

        SELECT
            first_name,
            last_name,
            gpa
        INTO
            v_first_name,
            v_last_name,
            v_gpa
        FROM students
        WHERE student_id = i;

        SELECT COUNT(*)
        INTO v_enrollments
        FROM enrollments
        WHERE student_id = i;

        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN
                    'Summa Cum Laude'

                WHEN v_gpa >= 3.7 THEN
                    'Magna Cum Laude'

                WHEN v_gpa >= 3.5 THEN
                    'Cum Laude'

                WHEN v_gpa >= 3.0 THEN
                    'Satisfactory'

                ELSE
                    'Probation'
            END;

        v_course_load :=
            CASE
                WHEN v_enrollments <= 1 THEN
                    'Under-enrolled'

                WHEN v_enrollments <= 3 THEN
                    'Normal Load'

                ELSE
                    'Full Load'
            END;

        IF v_performance = 'Summa Cum Laude' THEN
            v_summa := v_summa + 1;

        ELSIF v_performance = 'Magna Cum Laude' THEN
            v_magna := v_magna + 1;

        ELSIF v_performance = 'Cum Laude' THEN
            v_cum := v_cum + 1;

        ELSIF v_performance = 'Satisfactory' THEN
            v_satisfactory := v_satisfactory + 1;

        ELSE
            v_probation := v_probation + 1;
        END IF;

        v_students_printed :=
            v_students_printed + 1;

        DBMS_OUTPUT.PUT_LINE(
            'ID:' || i ||
            ' | ' || v_first_name || ' ' || v_last_name ||
            ' | GPA:' || TO_CHAR(v_gpa, '0.0') ||
            ' | ' || v_performance ||
            ' | ' || v_course_load
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        '------------------------------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Students Printed: ' || v_students_printed
    );

    DBMS_OUTPUT.PUT_LINE(
        'Summa Cum Laude: ' || v_summa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Magna Cum Laude: ' || v_magna
    );

    DBMS_OUTPUT.PUT_LINE(
        'Cum Laude: ' || v_cum
    );

    DBMS_OUTPUT.PUT_LINE(
        'Satisfactory: ' || v_satisfactory
    );

    DBMS_OUTPUT.PUT_LINE(
        'Probation: ' || v_probation
    );

    DBMS_OUTPUT.PUT_LINE(
        '============================================================'
    );

END;
/


SECTION F / COMBINED CHALLENGE


F1/ Employee Profile Report


Grade 1: salary >= 120,000
Grade 2: 100,000 – 119,999.99
Grade 3: 85,000 – 99,999.99
Grade 4: 65,000 – 84,999.99
Grade 5: below 65,000

/// TASK F1: Combined Employee Profile Report
 Student: [Your Name] | ID: [Your ID]


DECLARE

    
 STEP 1: Employee Profile

    v_employee employees%ROWTYPE;

    v_years_service NUMBER;
    v_service_status VARCHAR2(30);

    
     STEP 2: Salary Analysis
    

    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(50);
    v_proposed_salary NUMBER;

    
     STEP 3: Department Summary
    

    v_colleagues NUMBER := 0;
    v_highest_dept_salary NUMBER := 0;
    v_earning_more NUMBER := 0;

BEGIN

    //Fetch employee ID 5

    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;

    
     Calculate Years of Service
    

    v_years_service :=
        MONTHS_BETWEEN(
            SYSDATE,
            v_employee.hire_date
        ) / 12;

    
     Service Classification
   

    IF v_years_service < 2 THEN

        v_service_status := 'Probationary';

    ELSIF v_years_service <= 5 THEN

        v_service_status := 'Confirmed';

    ELSE

        v_service_status := 'Senior Staff';

    END IF;

   
     Pay Grade
    
     Grade 1: >= 120,000
     Grade 2: 100,000 - 119,999.99
     Grade 3: 85,000 - 99,999.99
     Grade 4: 65,000 - 84,999.99
     Grade 5: < 65,000
    

    v_pay_grade :=
        CASE
            WHEN v_employee.salary >= 120000 THEN 1
            WHEN v_employee.salary >= 100000 THEN 2
            WHEN v_employee.salary >= 85000 THEN 3
            WHEN v_employee.salary >= 65000 THEN 4
            ELSE 5
        END;

    
 Raise Analysis
    

    IF v_years_service > 3
       AND v_employee.salary < 85000 THEN

        v_raise_status := 'Raise recommended';
        v_proposed_salary :=
            v_employee.salary * 1.10;

    ELSE

        v_raise_status := 'No raise due';
        v_proposed_salary :=
            v_employee.salary;

    END IF;

    
   Department Summary
   

    FOR emp IN (
        SELECT
            employee_id,
            salary
        FROM employees
        WHERE department = v_employee.department
    )
    LOOP

        -- Exclude Tom himself
        IF emp.employee_id <> v_employee.employee_id THEN

            v_colleagues :=
                v_colleagues + 1;

            IF emp.salary > v_employee.salary THEN
                v_earning_more :=
                    v_earning_more + 1;
            END IF;

        END IF;

        IF emp.salary > v_highest_dept_salary THEN
            v_highest_dept_salary :=
                emp.salary;
        END IF;

    END LOOP;

 STEP 4: Final Report
    

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        ' EMPLOYEE PROFILE REPORT'
    );

    DBMS_OUTPUT.PUT_LINE(
        ' AUCA Staff Records System'
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' ||
        v_employee.first_name || ' ' ||
        v_employee.last_name ||
        ' (ID: ' || v_employee.employee_id || ')'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' ||
        v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' ||
        v_employee.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: ' ||
        TO_CHAR(v_employee.hire_date, 'DD-MON-YY') ||
        ' | Years of Service: ' ||
        TO_CHAR(v_years_service, '0.0')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' ||
        v_service_status
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_employee.salary, '999,999') ||
        ' | Pay Grade: ' ||
        v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' ||
        v_raise_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Colleagues: ' ||
        v_colleagues
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Highest Salary: RWF ' ||
        TO_CHAR(
            v_highest_dept_salary,
            '999,999'
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' ||
        v_earning_more
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

END;
/



SECTION G  SQL

G1 //Verify E2 with Plain SQL


Total employees
Total salary bill
Average salary
High earners
Low earners
Highest-paid employee name
Highest-paid employee salary


 TASK G1: Computer Science Salary Verification
 Student: [Your Name] | ID: [Your ID]

SELECT
    COUNT(*) AS total_employees,

    SUM(salary) AS total_salary_bill,

    ROUND(AVG(salary), 2) AS average_salary,

    SUM(
        CASE
            WHEN salary > 75000 THEN 1
            ELSE 0
        END
    ) AS high_earners,

    SUM(
        CASE
            WHEN salary < 65000 THEN 1
            ELSE 0
        END
    ) AS low_earners,

    (
        SELECT
            first_name || ' ' || last_name
        FROM employees
        WHERE department = 'Computer Science'
          AND salary = (
              SELECT MAX(salary)
              FROM employees
              WHERE department = 'Computer Science'
          )
          AND ROWNUM = 1
    ) AS highest_paid_employee,

    MAX(salary) AS highest_paid_salary

FROM employees
WHERE department = 'Computer Science';
Why ROWNUM = 1?

If two employees have exactly the same highest salary, 
the subquery could otherwise return more than one row. 
ROWNUM = 1 ensures that the scalar subquery returns one name.