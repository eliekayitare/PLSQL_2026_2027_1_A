```sql
-- ============================================================
-- DATABASE DEVELOPMENT WITH PL/SQL - ASSIGNMENT 2
-- PL/SQL Fundamentals: Variables, Conditions and Loops
-- ============================================================
-- Student Name : Umwali Denyse
-- Student ID   : 20252SEN400
-- ============================================================

SET SERVEROUTPUT ON;


-- ============================================================
-- TASK A1(a): Department Overview
-- Plain SQL
-- ============================================================

-- I use DEPARTMENTS as the main table so that every department
-- appears in the result, including departments without employees.
-- A LEFT JOIN keeps departments that have no employees.
-- COUNT(employee_id) returns 0 for a department with no employees.
-- NVL changes NULL salary totals and averages to 0.
-- I use a correlated subquery for courses so that joining COURSES
-- does not multiply employee rows and produce incorrect totals.

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS num_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS num_courses
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_id,
    d.department_name,
    d.location
ORDER BY total_salary_bill DESC;


-- ============================================================
-- TASK A1(b): Departments Over Budget
-- Plain SQL
-- ============================================================

-- I group employees by department and calculate the total salary.
-- HAVING is used because the condition depends on SUM(), which
-- is calculated after the rows have been grouped.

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


-- ============================================================
-- TASK B1: Variables and DBMS_OUTPUT
-- ============================================================

-- The variables store the course name, credits, semester start
-- date and whether the course is considered heavy.
-- A BOOLEAN cannot be printed directly with DBMS_OUTPUT, so I
-- use an IF statement to display TRUE or FALSE.

DECLARE
    v_course_name VARCHAR2(100);
    v_credits     NUMBER(1);
    v_sem_start   DATE := DATE '2024-09-01';
    v_heavy       BOOLEAN;
BEGIN

    SELECT
        course_name,
        credits
    INTO
        v_course_name,
        v_credits
    FROM courses
    WHERE course_code = 'CS201';

    v_heavy := (v_credits >= 3);

    DBMS_OUTPUT.PUT_LINE(
        'Course: ' || v_course_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Credits: ' || v_credits
    );

    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' ||
        TO_CHAR(v_sem_start, 'DD-MON-YY')
    );

    IF v_heavy THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'Course CS201 was not found.'
        );
END;
/


-- ============================================================
-- TASK B2: SELECT INTO with %TYPE
-- ============================================================

-- %TYPE makes each variable use the same data type as its
-- corresponding table column.
-- SELECT INTO retrieves information for course 110.
-- The exception handles the situation where the course does
-- not exist.

DECLARE
    v_name     courses.course_name%TYPE;
    v_instr    courses.instructor%TYPE;
    v_credits  courses.credits%TYPE;
    v_max      courses.max_students%TYPE;
BEGIN

    SELECT
        course_name,
        instructor,
        credits,
        max_students
    INTO
        v_name,
        v_instr,
        v_credits,
        v_max
    FROM courses
    WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instr);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max);

    IF v_max <= 25 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Limited seats available!'
        );
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No course found with that ID.'
        );
END;
/


-- ============================================================
-- TASK B3: %ROWTYPE
-- ============================================================

-- %ROWTYPE allows one variable to store an entire employee row.
-- I retrieve employee 22 and access the individual columns
-- through the record variable.

DECLARE
    v_emp   employees%ROWTYPE;
    v_years NUMBER;
BEGIN

    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 22;

    v_years :=
        TRUNC(
            MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12
        );

    DBMS_OUTPUT.PUT_LINE(
        'Name: ' ||
        v_emp.first_name || ' ' || v_emp.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_emp.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: ' || v_emp.salary
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' ||
        EXTRACT(YEAR FROM v_emp.hire_date)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Years of Service: ' || v_years
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No employee found with that ID.'
        );
END;
/


-- ============================================================
-- TASK C1: Employee Commission Checker
-- IF / ELSIF / ELSE
-- ============================================================

-- I retrieve employee 1 and use IF/ELSIF/ELSE to determine
-- the employee's commission category.
-- NVL is used so a NULL commission is treated as zero when
-- calculating potential earnings.

DECLARE
    v_emp   employees%ROWTYPE;
    v_total NUMBER;
BEGIN

    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 1;

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' ||
        v_emp.first_name || ' ' || v_emp.last_name
    );

    IF v_emp.commission_pct IS NOT NULL
       AND v_emp.salary > 80000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'High-value manager with commission'
        );

    ELSIF v_emp.commission_pct IS NOT NULL
          AND v_emp.salary <= 80000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Manager with commission, standard tier'
        );

    ELSIF v_emp.commission_pct IS NULL
          AND v_emp.salary > 90000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Standard employee profile'
        );

    END IF;

    v_total :=
        v_emp.salary +
        (v_emp.salary * NVL(v_emp.commission_pct, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Total potential earnings: ' || v_total
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No employee found with that ID.'
        );
END;
/


-- ============================================================
-- TASK C2: Course Availability Check
-- IF / ELSIF
-- ============================================================

-- I first retrieve the course capacity and then count the
-- students currently enrolled in course 103.
-- The enrollment count is compared with 50% and 80% of the
-- maximum capacity.

DECLARE
    v_name     courses.course_name%TYPE;
    v_max      courses.max_students%TYPE;
    v_enrolled NUMBER;
    v_status   VARCHAR2(50);
BEGIN

    SELECT
        course_name,
        max_students
    INTO
        v_name,
        v_max
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

    IF v_enrolled < v_max * 0.50 THEN

        v_status := 'Open, plenty of seats available';

    ELSIF v_enrolled <= v_max * 0.80 THEN

        v_status := 'Filling up, limited seats';

    ELSIF v_enrolled < v_max THEN

        v_status := 'Almost full, enroll soon';

    ELSE

        v_status := 'FULL, enrollment closed';

    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_name);
    DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max);
    DBMS_OUTPUT.PUT_LINE(
        'Current Enrollment: ' || v_enrolled
    );
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'Course 103 was not found.'
        );
END;
/


-- ============================================================
-- TASK C3: Student Age Check
-- IF / ELSIF / ELSE
-- ============================================================

-- I retrieve student 1020 and calculate the student's age
-- using MONTHS_BETWEEN. TRUNC removes the incomplete year.

DECLARE
    v_stud students%ROWTYPE;
    v_age  NUMBER;
    v_year NUMBER;
BEGIN

    SELECT *
    INTO v_stud
    FROM students
    WHERE student_id = 1020;

    v_age :=
        TRUNC(
            MONTHS_BETWEEN(
                SYSDATE,
                v_stud.date_of_birth
            ) / 12
        );

    v_year :=
        EXTRACT(YEAR FROM v_stud.enrollment_date);

    DBMS_OUTPUT.PUT_LINE(
        'Student: ' ||
        v_stud.first_name || ' ' ||
        v_stud.last_name ||
        ' | Age: ' || v_age
    );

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

    IF v_year = 2023 THEN

        DBMS_OUTPUT.PUT_LINE(
            'First-year cohort (2023)'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || v_year
        );

    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No student found with that ID.'
        );
END;
/


-- ============================================================
-- TASK D1: Score to Grade Conversion
-- Searched CASE
-- ============================================================

-- The NULL score is checked first so that an ungraded enrollment
-- is not incorrectly classified as F.

DECLARE
    v_score    enrollments.score%TYPE;
    v_stored   enrollments.grade%TYPE;
    v_computed VARCHAR2(20);
BEGIN

    SELECT
        score,
        grade
    INTO
        v_score,
        v_stored
    FROM enrollments
    WHERE enrollment_id = 5;

    CASE
        WHEN v_score IS NULL THEN
            v_computed := 'Not yet graded';

        WHEN v_score >= 90 THEN
            v_computed := 'A';

        WHEN v_score >= 80 THEN
            v_computed := 'B';

        WHEN v_score >= 70 THEN
            v_computed := 'C';

        WHEN v_score >= 60 THEN
            v_computed := 'D';

        ELSE
            v_computed := 'F';
    END CASE;

    DBMS_OUTPUT.PUT_LINE(
        'Score: ' || v_score ||
        ' | Stored Grade: ' || v_stored
    );

    DBMS_OUTPUT.PUT_LINE(
        'Computed Grade: ' || v_computed
    );

    IF v_computed = v_stored THEN

        DBMS_OUTPUT.PUT_LINE(
            'Grade match: YES'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' ||
            v_stored ||
            ', computed ' ||
            v_computed || ')'
        );

    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'Enrollment 5 was not found.'
        );
END;
/


-- ============================================================
-- TASK D2: Department Building Codes
-- Simple CASE + CASE Expression
-- ============================================================

-- I retrieve the Computer Science department and use a simple
-- CASE to assign the appropriate building code.
-- A CASE expression is then used to determine the budget status.

DECLARE
    v_dept departments%ROWTYPE;
    v_code VARCHAR2(50);
BEGIN

    SELECT *
    INTO v_dept
    FROM departments
    WHERE department_name = 'Computer Science';

    CASE v_dept.department_name

        WHEN 'Computer Science' THEN
            v_code := 'BLD-CS | ICT Wing';

        WHEN 'Mathematics' THEN
            v_code := 'BLD-MT | Science Wing';

        WHEN 'Business' THEN
            v_code := 'BLD-BS | Commerce Wing';

        WHEN 'Engineering' THEN
            v_code := 'BLD-EN | Technical Wing';

        WHEN 'Psychology' THEN
            v_code := 'BLD-PS | Humanities Wing';

        ELSE
            v_code := 'BLD-GN | General Wing';

    END CASE;

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_dept.department_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Building Code: ' || v_code
    );

    DBMS_OUTPUT.PUT_LINE(
        'Budget: RWF ' ||
        TO_CHAR(v_dept.budget, 'FM9,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Budget Status: ' ||
        CASE
            WHEN v_dept.budget > 600000 THEN
                'Well Funded'

            WHEN v_dept.budget >= 400000 THEN
                'Adequately Funded'

            ELSE
                'Underfunded'
        END
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'Computer Science department was not found.'
        );
END;
/


-- ============================================================
-- TASK D3: Job Title Rank
-- Searched CASE + IF
-- ============================================================

-- I retrieve employee 14 and use a searched CASE to assign
-- both a rank number and a rank title.
-- The final IF determines whether the employee is eligible
-- for promotion.

DECLARE
    v_emp       employees%ROWTYPE;
    v_rank      NUMBER;
    v_rank_title VARCHAR2(30);
BEGIN

    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 14;

    CASE

        WHEN v_emp.job_title = 'Full Professor' THEN
            v_rank := 1;
            v_rank_title := 'Senior Academic';

        WHEN v_emp.job_title = 'Associate Professor' THEN
            v_rank := 2;
            v_rank_title := 'Mid Academic';

        WHEN v_emp.job_title = 'Assistant Professor' THEN
            v_rank := 3;
            v_rank_title := 'Junior Academic';

        WHEN v_emp.job_title LIKE '%Developer%'
             OR v_emp.job_title LIKE '%Engineer%' THEN
            v_rank := 4;
            v_rank_title := 'Technical Staff';

        WHEN v_emp.job_title LIKE '%Admin%'
             OR v_emp.job_title LIKE '%Coordinator%' THEN
            v_rank := 5;
            v_rank_title := 'Administrative Staff';

        ELSE
            v_rank := 6;
            v_rank_title := 'General Staff';

    END CASE;

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' ||
        v_emp.first_name || ' ' ||
        v_emp.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_emp.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rank: ' || v_rank ||
        ' (' || v_rank_title || ')'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: ' || v_emp.salary
    );

    IF v_rank <= 2
       AND v_emp.salary < 100000 THEN

        DBMS_OUTPUT.PUT_LINE(
            'Promotion eligible'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'Not eligible for promotion yet'
        );

    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'Employee 14 was not found.'
        );
END;
/


-- ============================================================
-- TASK E1: Basic LOOP
-- Tuition Fee Calculator
-- ============================================================

-- I start from course 101 and continue adding courses until
-- the total number of credits reaches at least 15.
-- The tuition is calculated using RWF 150,000 per credit.

DECLARE
    v_rate          NUMBER := 150000;
    v_id            courses.course_id%TYPE := 101;
    v_name          courses.course_name%TYPE;
    v_credits       courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
BEGIN

    LOOP

        SELECT
            course_name,
            credits
        INTO
            v_name,
            v_credits
        FROM courses
        WHERE course_id = v_id;

        v_total_credits :=
            v_total_credits + v_credits;

        v_total_tuition :=
            v_total_credits * v_rate;

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_name ||
            ' (' || v_credits || ')' ||
            ' | Total: ' || v_total_credits ||
            ' credits | RWF ' ||
            TO_CHAR(
                v_total_tuition,
                'FM9,999,999'
            )
        );

        EXIT WHEN v_total_credits >= 15;

        v_id := v_id + 1;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Final total credits: ' ||
        v_total_credits
    );

    DBMS_OUTPUT.PUT_LINE(
        'Final tuition: RWF ' ||
        TO_CHAR(
            v_total_tuition,
            'FM9,999,999'
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average cost per credit: RWF ' ||
        TO_CHAR(
            ROUND(
                v_total_tuition /
                v_total_credits,
                2
            ),
            'FM9,999,999'
        )
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'Ran out of courses before reaching 15 credits.'
        );
END;
/


-- ============================================================
-- TASK E2: WHILE Loop
-- Department Salary Report
-- ============================================================

-- The cursor retrieves all Computer Science employees.
-- I fetch the first record before entering the WHILE loop.
-- The loop calculates the number of employees, total salary,
-- high earners, low earners and the highest-paid employee.

DECLARE

    CURSOR c_cs IS
        SELECT
            first_name,
            last_name,
            salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_rec        c_cs%ROWTYPE;
    v_count      NUMBER := 0;
    v_total      NUMBER := 0;
    v_high       NUMBER := 0;
    v_low        NUMBER := 0;
    v_max_salary employees.salary%TYPE := -1;
    v_max_name   VARCHAR2(101);

BEGIN

    OPEN c_cs;

    FETCH c_cs INTO v_rec;

    WHILE c_cs%FOUND LOOP

        v_count := v_count + 1;
        v_total := v_total + v_rec.salary;

        IF v_rec.salary > 75000 THEN
            v_high := v_high + 1;
        END IF;

        IF v_rec.salary < 65000 THEN
            v_low := v_low + 1;
        END IF;

        IF v_rec.salary > v_max_salary THEN
            v_max_salary := v_rec.salary;
            v_max_name :=
                v_rec.first_name || ' ' ||
                v_rec.last_name;
        END IF;

        FETCH c_cs INTO v_rec;

    END LOOP;

    CLOSE c_cs;

    DBMS_OUTPUT.PUT_LINE(
        '===== Computer Science Salary Report ====='
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Employees: ' || v_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total Salary Bill: RWF ' ||
        TO_CHAR(
            v_total,
            'FM9,999,999'
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'Average Salary: RWF ' ||
        TO_CHAR(
            ROUND(v_total / v_count, 2),
            'FM9,999,990.00'
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'High Earners (>75k): ' || v_high
    );

    DBMS_OUTPUT.PUT_LINE(
        'Low Earners (<65k): ' || v_low
    );

    DBMS_OUTPUT.PUT_LINE(
        'Highest Paid: ' ||
        v_max_name ||
        ' - RWF ' ||
        TO_CHAR(
            v_max_salary,
            'FM9,999,999'
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        '=========================================='
    );

END;
/


-- ============================================================
-- TASK E3: FOR Loop
-- Academic Performance Table
-- ============================================================

-- The FOR loop automatically goes through student IDs 1001
-- to 1010. For every student, I retrieve the GPA and count
-- the student's enrollments.
-- The first CASE determines academic performance.
-- The second CASE determines the course load.

DECLARE

    v_name    VARCHAR2(101);
    v_gpa     students.gpa%TYPE;
    v_enr     NUMBER;
    v_label   VARCHAR2(20);
    v_load    VARCHAR2(20);

    v_printed NUMBER := 0;
    v_summa   NUMBER := 0;
    v_magna   NUMBER := 0;
    v_cum     NUMBER := 0;
    v_satis   NUMBER := 0;
    v_prob    NUMBER := 0;

BEGIN

    FOR i IN 1001 .. 1010 LOOP

        SELECT
            first_name || ' ' || last_name,
            gpa
        INTO
            v_name,
            v_gpa
        FROM students
        WHERE student_id = i;

        SELECT COUNT(*)
        INTO v_enr
        FROM enrollments
        WHERE student_id = i;

        CASE

            WHEN v_gpa >= 3.9 THEN
                v_label := 'Summa Cum Laude';
                v_summa := v_summa + 1;

            WHEN v_gpa >= 3.7 THEN
                v_label := 'Magna Cum Laude';
                v_magna := v_magna + 1;

            WHEN v_gpa >= 3.5 THEN
                v_label := 'Cum Laude';
                v_cum := v_cum + 1;

            WHEN v_gpa >= 3.0 THEN
                v_label := 'Satisfactory';
                v_satis := v_satis + 1;

            ELSE
                v_label := 'Probation';
                v_prob := v_prob + 1;

        END CASE;

        CASE

            WHEN v_enr <= 1 THEN
                v_load := 'Under-enrolled';

            WHEN v_enr <= 3 THEN
                v_load := 'Normal Load';

            ELSE
                v_load := 'Full Load';

        END CASE;

        v_printed := v_printed + 1;

        DBMS_OUTPUT.PUT_LINE(
            'ID:' || i ||
            ' | ' || v_name ||
            ' | GPA:' || v_gpa ||
            ' | ' || v_label ||
            ' | ' || v_load
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Students printed: ' || v_printed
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
        'Satisfactory: ' || v_satis
    );

    DBMS_OUTPUT.PUT_LINE(
        'Probation: ' || v_prob
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'A student record required by the loop was not found.'
        );
END;
/


-- ============================================================
-- TASK F1: Employee Profile Report
-- Combined PL/SQL Challenge
-- ============================================================

-- This block combines variables, %ROWTYPE, IF statements,
-- CASE, a FOR loop and DBMS_OUTPUT into one employee report.
-- Employee 5 is used as required by the task.

DECLARE

    v_emp          employees%ROWTYPE;
    v_years        NUMBER;
    v_status       VARCHAR2(20);
    v_grade        NUMBER;
    v_raise_status VARCHAR2(30);
    v_proposed     VARCHAR2(30);

    v_colleagues   NUMBER := 0;
    v_dept_max     employees.salary%TYPE := 0;
    v_earn_more    NUMBER := 0;

BEGIN

    -- Step 1: Retrieve employee information

    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 5;

    v_years :=
        MONTHS_BETWEEN(
            SYSDATE,
            v_emp.hire_date
        ) / 12;

    IF v_years < 2 THEN

        v_status := 'Probationary';

    ELSIF v_years <= 5 THEN

        v_status := 'Confirmed';

    ELSE

        v_status := 'Senior Staff';

    END IF;


    -- Step 2: Determine salary grade

    CASE

        WHEN v_emp.salary < 50000 THEN
            v_grade := 1;

        WHEN v_emp.salary < 60000 THEN
            v_grade := 2;

        WHEN v_emp.salary < 75000 THEN
            v_grade := 3;

        WHEN v_emp.salary < 90000 THEN
            v_grade := 4;

        ELSE
            v_grade := 5;

    END CASE;


    -- Step 3: Check whether a raise is recommended

    IF v_years > 3
       AND v_emp.salary < 85000 THEN

        v_raise_status := 'Raise recommended';

        v_proposed :=
            'RWF ' ||
            TO_CHAR(
                v_emp.salary * 1.10,
                'FM999,999'
            );

    ELSE

        v_raise_status := 'No raise due';
        v_proposed := 'N/A';

    END IF;


    -- Step 4: Analyse employees in the same department

    FOR r IN (
        SELECT
            employee_id,
            salary
        FROM employees
        WHERE department = v_emp.department
    ) LOOP

        IF r.employee_id <> v_emp.employee_id THEN

            v_colleagues :=
                v_colleagues + 1;

            IF r.salary > v_emp.salary THEN
                v_earn_more :=
                    v_earn_more + 1;
            END IF;

        END IF;


        IF r.salary > v_dept_max THEN
            v_dept_max := r.salary;
        END IF;

    END LOOP;


    -- Step 5: Display the final report

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        '          EMPLOYEE PROFILE REPORT'
    );

    DBMS_OUTPUT.PUT_LINE(
        '          AUCA Staff Records System'
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' ||
        v_emp.first_name || ' ' ||
        v_emp.last_name ||
        ' (ID: ' ||
        v_emp.employee_id || ')'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_emp.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_emp.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: ' ||
        TO_CHAR(
            v_emp.hire_date,
            'DD-MON-YY'
        ) ||
        ' | Years of Service: ' ||
        TO_CHAR(
            v_years,
            'FM990.0'
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' || v_status
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(
            v_emp.salary,
            'FM999,999'
        ) ||
        ' | Pay Grade: ' ||
        v_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' ||
        v_raise_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: ' ||
        v_proposed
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
            v_dept_max,
            'FM999,999'
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' ||
        v_earn_more
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

EXCEPTION

    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No employee found with that ID.'
        );

END;
/


-- ============================================================
-- TASK G1: Plain SQL Version of the E2 Report
-- ============================================================

-- This query produces the same type of summary as TASK E2,
-- but it uses SQL aggregate functions instead of a PL/SQL loop.
-- COUNT(CASE...) counts only employees satisfying each condition.
-- KEEP with DENSE_RANK returns the name associated with the
-- highest salary.

SELECT
    COUNT(*) AS total_employees,

    SUM(salary) AS total_salary_bill,

    ROUND(AVG(salary), 2) AS average_salary,

    COUNT(
        CASE
            WHEN salary > 75000 THEN 1
        END
    ) AS high_earners,

    COUNT(
        CASE
            WHEN salary < 65000 THEN 1
        END
    ) AS low_earners,

    MAX(
        first_name || ' ' || last_name
    ) KEEP (
        DENSE_RANK LAST
        ORDER BY salary
    ) AS highest_paid_name,

    MAX(salary) AS highest_salary

FROM employees

WHERE department = 'Computer Science';
```

