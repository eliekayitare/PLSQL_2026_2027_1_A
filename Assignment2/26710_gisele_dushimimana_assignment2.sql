-- ===========================================  
-- TASK A1:Department summary (LEFT JOIN + correlated subquery) 
-- Student: GiseleDushimimana | ID:26710  
-- ===============================================================

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS num_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS avg_salary,
    (SELECT COUNT(*) 
     FROM COURSES c 
     WHERE c.department = d.department_name) AS num_courses
FROM DEPARTMENTS d
LEFT JOIN EMPLOYEES e ON e.department = d.department_name
GROUP BY d.department_name, d.location, d.budget
ORDER BY total_salary_bill DESC; 
--================================================================

-- ===========================================  
-- TASK A2: Departments over budget
-- Student: GiseleDushimimana | ID:26710  
-- ==========================================

SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM DEPARTMENTS d
JOIN EMPLOYEES e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;
--============================================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Gisele Dushimimana | ID:26710 
-- ===========================================

-- TASK B1: Variables, BOOLEAN and DBMS_OUTPUT

SET SERVEROUTPUT ON;

DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;

BEGIN
    -- Determine whether the course is heavy
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    -- Display all values
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' ||
        TO_CHAR(v_semester_start, 'DD-MON-YY')
    );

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
---------------------------------------------------------------------------


-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student:Gisele Dushimimana | ID:26710
-- ===========================================
DECLARE
    v_course_name   COURSES.course_name%TYPE;
    v_instructor    COURSES.instructor%TYPE;
    v_credits       COURSES.credits%TYPE;
    v_max_students  COURSES.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
    INTO   v_course_name, v_instructor, v_credits, v_max_students
    FROM   COURSES
    WHERE  course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/
--------------------------------------------------------------------------- 
 
 -- ===========================================
-- TASK B3: %ROWTYPE
-- Student:Gisele Dushimimana | ID:26710
-- ===========================================
DECLARE
    emp   EMPLOYEES%ROWTYPE;
    years NUMBER;
BEGIN
    SELECT * INTO emp FROM EMPLOYEES WHERE employee_id = 22;

    years := TRUNC(MONTHS_BETWEEN(SYSDATE, emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || emp.first_name || ' ' || emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || emp.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM emp.hire_date));
    DBMS_OUTPUT.PUT_LINE('Complete years worked: ' || years);
END;
/
 ---------------------------------------------------------------------------------------
 
 -- ===========================================
-- TASK C1: Employee Commission Checker
-- Student:Gisele Dushimimana | ID:26710
-- ===========================================
DECLARE
    emp             EMPLOYEES%ROWTYPE;
    total_earnings  NUMBER;
BEGIN
    SELECT * INTO emp FROM EMPLOYEES WHERE employee_id = 1;

    IF emp.commission_pct IS NOT NULL AND emp.salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF emp.commission_pct IS NOT NULL AND emp.salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF emp.commission_pct IS NULL AND emp.salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    total_earnings := emp.salary + (emp.salary * NVL(emp.commission_pct, 0));
    DBMS_OUTPUT.PUT_LINE('Total potential earnings: ' || total_earnings);
END;
/
---------------------------------------------------------------------------------------------

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Gisele Dushimimana | ID:26710
-- ===========================================
DECLARE
    v_course_name   COURSES.course_name%TYPE;
    v_max_students  COURSES.max_students%TYPE;
    v_enrolled      NUMBER;
    v_status        VARCHAR2(100);
BEGIN
    SELECT course_name, max_students
    INTO   v_course_name, v_max_students
    FROM   COURSES
    WHERE  course_id = 103;

    SELECT COUNT(*) INTO v_enrolled
    FROM   ENROLLMENTS
    WHERE  course_id = 103;

    IF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled BETWEEN v_max_students * 0.5 AND v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled > v_max_students * 0.8 AND v_enrolled < v_max_students THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Max capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/
-------------------------------------------------------------------------------------

-- ===========================================
-- TASK C3: Student Age Check
-- Student:Giseele Dushimimana | ID:26710
-- ===========================================

-- TASK C3: Student Age Check

SET SERVEROUTPUT ON;

DECLARE
    v_student_id STUDENTS.STUDENT_ID%TYPE := 1035;
    v_first_name STUDENTS.FIRST_NAME%TYPE;
    v_last_name STUDENTS.LAST_NAME%TYPE;
    v_date_of_birth STUDENTS.DATE_OF_BIRTH%TYPE;
    v_enrollment_date STUDENTS.ENROLLMENT_DATE%TYPE;
    v_age NUMBER;

BEGIN
    -- Fetch student information
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_date_of_birth, v_enrollment_date
    FROM students
    WHERE student_id = v_student_id;

    -- Calculate age in whole years
    v_age := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
    );

    DBMS_OUTPUT.PUT_LINE('Student ID: ' || v_student_id);
    DBMS_OUTPUT.PUT_LINE(
        'Student Name: ' || v_first_name || ' ' || v_last_name
    );
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    -- Check age category
    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Minor student, parental consent required'
        );
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Mature student, eligible for the evening program'
        );
    END IF;

    -- Check enrollment year separately
    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' || EXTRACT(YEAR FROM v_enrollment_date)
        );
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student not found.');
END;
/
----------------------------------------------------------------------------------

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student:Gisele Dushimimana | ID:26710
-- ===========================================
DECLARE
    v_score     ENROLLMENTS.score%TYPE;
    v_stored    ENROLLMENTS.grade%TYPE;
    v_computed  VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO   v_score, v_stored
    FROM   ENROLLMENTS
    WHERE  enrollment_id = 5;

    v_computed := CASE
                    WHEN v_score IS NULL THEN 'Not yet graded'
                    WHEN v_score >= 90    THEN 'A'
                    WHEN v_score >= 80    THEN 'B'
                    WHEN v_score >= 70    THEN 'C'
                    WHEN v_score >= 60    THEN 'D'
                    ELSE 'F'
                  END;

    IF v_computed = v_stored THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored,'NULL') ||
                             ', computed ' || v_computed || ')');
    END IF;
END;
/
------------------------------------------------------------------------------------------
-- ===========================================
-- TASK D2: Department Building Codes
-- Student:Gisele Dushimimana| ID:26710
-- =========================================

SET SERVEROUTPUT ON;

DECLARE
    v_department_name DEPARTMENTS.DEPARTMENT_NAME%TYPE;
    v_building_code VARCHAR2(100);
    v_budget DEPARTMENTS.BUDGET%TYPE;
    v_budget_status VARCHAR2(30);

BEGIN
    -- Fetch Computer Science department
    SELECT department_name, budget
    INTO v_department_name, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

    -- Assign building code using Simple CASE
    CASE v_department_name
        WHEN 'Computer Science' THEN
            v_building_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics' THEN
            v_building_code := 'BLD-MT | Science Wing';
        WHEN 'Business' THEN
            v_building_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering' THEN
            v_building_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology' THEN
            v_building_code := 'BLD-PS | Humanities Wing';
        ELSE
            v_building_code := 'BLD-GN | General Wing';
    END CASE;

    -- Determine budget status using CASE expression
    v_budget_status :=
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    -- Display results
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: ' || TO_CHAR(v_budget, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Computer Science department not found.');
END;
/
---------------------------------------------------------------------------------

-- ===========================================
-- TASK D3: Job Title Rank
-- Student:Gisele Dushimimana| ID:26710
-- ===========================================
DECLARE
    emp        EMPLOYEES%ROWTYPE;
    rank_num   NUMBER;
    rank_title VARCHAR2(30);
BEGIN
    SELECT * INTO emp FROM EMPLOYEES WHERE employee_id = 14;

    CASE
        WHEN emp.job_title = 'Full Professor' THEN
            rank_num := 1; rank_title := 'Senior Academic';
        WHEN emp.job_title = 'Associate Professor' THEN
            rank_num := 2; rank_title := 'Mid Academic';
        WHEN emp.job_title = 'Assistant Professor' THEN
            rank_num := 3; rank_title := 'Junior Academic';
        WHEN emp.job_title LIKE '%Developer%' OR emp.job_title LIKE '%Engineer%' THEN
            rank_num := 4; rank_title := 'Technical Staff';
        WHEN emp.job_title LIKE '%Admin%' OR emp.job_title LIKE '%Coordinator%' THEN
            rank_num := 5; rank_title := 'Administrative Staff';
        ELSE
            rank_num := 6; rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Name: ' || emp.first_name || ' ' || emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || rank_num || ' - ' || rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || emp.salary);

    IF rank_num <= 2 AND emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/ 
---------------------------------------------------------------------------------

-- ===========================================
-- TASK E1: Tuition Fee Calculator (Basic LOOP)
-- Student: Gisele Dushimimana | ID:26710
-- ===========================================
DECLARE
    v_course_id     NUMBER := 101;
    v_name          COURSES.course_name%TYPE;
    v_credits       COURSES.credits%TYPE;
    total_credits   NUMBER := 0;
    total_tuition   NUMBER := 0;
    tuition_per_cr  CONSTANT NUMBER := 150000;
BEGIN
    LOOP
        SELECT course_name, credits
        INTO   v_name, v_credits
        FROM   COURSES
        WHERE  course_id = v_course_id;

        total_credits := total_credits + v_credits;
        total_tuition := total_tuition + (v_credits * tuition_per_cr);

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_name || ' (' || v_credits ||
            ') | Total: ' || total_credits ||
            ' credits | RWF ' || TO_CHAR(total_tuition, '999,999,999')
        );

        EXIT WHEN total_credits >= 15;
        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Final total credits: ' || total_credits);
    DBMS_OUTPUT.PUT_LINE('Final tuition: RWF ' || TO_CHAR(total_tuition, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF ' ||
                         TO_CHAR(total_tuition / total_credits, '999,999'));
END;
/
---------------------------------------------------------------------------------------
-- ===========================================
-- TASK E2: WHILE Loop – Department Salary Report
-- Student:Gisele Dushimimana | ID:26710
-- ===========================================
DECLARE
    CURSOR c_emp IS
        SELECT first_name || ' ' || last_name AS full_name, salary
        FROM   EMPLOYEES
        WHERE  department = 'Computer Science';

    rec          c_emp%ROWTYPE;
    total_emp    NUMBER := 0;
    total_sal    NUMBER := 0;
    high_earners NUMBER := 0;
    low_earners  NUMBER := 0;
    max_sal      NUMBER := 0;
    max_name     VARCHAR2(100);
BEGIN
    OPEN c_emp;
    FETCH c_emp INTO rec;

    WHILE c_emp%FOUND LOOP
        total_emp := total_emp + 1;
        total_sal := total_sal + rec.salary;

        IF rec.salary > 75000 THEN high_earners := high_earners + 1; END IF;
        IF rec.salary < 65000 THEN low_earners  := low_earners  + 1; END IF;

        IF rec.salary > max_sal THEN
            max_sal  := rec.salary;
            max_name := rec.full_name;
        END IF;

        FETCH c_emp INTO rec;
    END LOOP;
    CLOSE c_emp;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || total_emp);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(total_sal, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(total_sal / NULLIF(total_emp,0), 2), '999,999.99'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || max_name || ' - RWF ' || TO_CHAR(max_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/
-------------------------------------------------------------------------------------------------------------------------
-- ===========================================
-- TASK E3: FOR Loop – Academic Performance Table
-- Student:Gisele Dushimimana | ID:26710
-- ===========================================
DECLARE
    v_name       STUDENTS.first_name%TYPE;
    v_last       STUDENTS.last_name%TYPE;
    v_gpa        STUDENTS.gpa%TYPE;
    v_enroll_cnt NUMBER;
    v_perf       VARCHAR2(30);
    v_load       VARCHAR2(20);
    cnt_summa    NUMBER := 0;
    cnt_magna    NUMBER := 0;
    cnt_cum      NUMBER := 0;
    cnt_sat      NUMBER := 0;
    cnt_prob     NUMBER := 0;
    printed      NUMBER := 0;
BEGIN
    FOR sid IN 1001 .. 1010 LOOP
        BEGIN
            SELECT first_name, last_name, gpa
            INTO   v_name, v_last, v_gpa
            FROM   STUDENTS
            WHERE  student_id = sid;

            SELECT COUNT(*) INTO v_enroll_cnt
            FROM   ENROLLMENTS
            WHERE  student_id = sid;

            v_perf := CASE
                        WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                        WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                        WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                        WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                        ELSE 'Probation'
                      END;

            v_load := CASE
                        WHEN v_enroll_cnt <= 1 THEN 'Under-enrolled'
                        WHEN v_enroll_cnt BETWEEN 2 AND 3 THEN 'Normal Load'
                        ELSE 'Full Load'
                      END;

            DBMS_OUTPUT.PUT_LINE(
                'ID:' || sid || ' | ' || RPAD(v_name || ' ' || v_last, 15) ||
                ' | GPA:' || TO_CHAR(v_gpa, '0.0') ||
                ' | ' || RPAD(v_perf, 18) || ' | ' || v_load
            );

            printed := printed + 1;

            CASE v_perf
                WHEN 'Summa Cum Laude' THEN cnt_summa := cnt_summa + 1;
                WHEN 'Magna Cum Laude' THEN cnt_magna := cnt_magna + 1;
                WHEN 'Cum Laude'       THEN cnt_cum   := cnt_cum   + 1;
                WHEN 'Satisfactory'    THEN cnt_sat   := cnt_sat   + 1;
                ELSE cnt_prob := cnt_prob + 1;
            END CASE;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN NULL;
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Students printed: ' || printed);
    DBMS_OUTPUT.PUT_LINE('Summa: ' || cnt_summa || ' | Magna: ' || cnt_magna ||
                         ' | Cum: ' || cnt_cum || ' | Satisfactory: ' || cnt_sat ||
                         ' | Probation: ' || cnt_prob);
END;
/

--------------------------------------------------------------------------------------------

-- ===========================================
-- TASK F1: Employee Profile Report (employee_id 5)
-- Student: Gisele Dushimimana | 26710
-- ===========================================
DECLARE
    emp          EMPLOYEES%ROWTYPE;
    years_svc    NUMBER;
    svc_status   VARCHAR2(20);
    pay_grade    NUMBER;
    raise_status VARCHAR2(30);
    proposed_sal NUMBER;
    colleagues   NUMBER := 0;
    highest_sal  NUMBER := 0;
    earn_more    NUMBER := 0;
BEGIN
    -- Step 1: Profile
    SELECT * INTO emp FROM EMPLOYEES WHERE employee_id = 5;
    years_svc := MONTHS_BETWEEN(SYSDATE, emp.hire_date) / 12;

    IF years_svc < 2 THEN
        svc_status := 'Probationary';
    ELSIF years_svc BETWEEN 2 AND 5 THEN
        svc_status := 'Confirmed';
    ELSE
        svc_status := 'Senior Staff';
    END IF;

    -- Step 2: Salary Analysis
    -- Pay grades: 1:<50k | 2:50-70k | 3:70-90k | 4:90-120k | 5:>120k
    pay_grade := CASE
                   WHEN emp.salary < 50000  THEN 1
                   WHEN emp.salary < 70000  THEN 2
                   WHEN emp.salary < 90000  THEN 3
                   WHEN emp.salary < 120000 THEN 4
                   ELSE 5
                 END;

    IF years_svc > 3 AND emp.salary < 85000 THEN
        raise_status := 'Raise recommended';
        proposed_sal := emp.salary * 1.10;
    ELSE
        raise_status := 'No raise due';
        proposed_sal := emp.salary;
    END IF;

    -- Step 3: Department Summary
    FOR r IN (SELECT salary FROM EMPLOYEES
              WHERE department = emp.department AND employee_id <> 5) LOOP
        colleagues := colleagues + 1;
        IF r.salary > highest_sal THEN highest_sal := r.salary; END IF;
        IF r.salary > emp.salary  THEN earn_more   := earn_more + 1; END IF;
    END LOOP;

    IF emp.salary > highest_sal THEN highest_sal := emp.salary; END IF;

    -- Step 4: Report
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('   EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('   AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || emp.first_name || ' ' || emp.last_name || ' (ID: 5)');
    DBMS_OUTPUT.PUT_LINE('Department: ' || emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(emp.hire_date, 'DD-MON-YY') ||
                         ' | Years of Service: ' || TO_CHAR(years_svc, '0.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || svc_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(emp.salary, '999,999') ||
                         ' | Pay Grade: ' || pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(proposed_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(highest_sal, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || earn_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

----------------------------------------------------------------------------------------------------
--=======================================
TASK G1:– Pure SQL version of E2 
NAME:Gisele Dushimimaan | ID:26710
--======================================= 
-- ===========================================
-- TASK F1: PURE SQL version of E2
-- Student: Gisele Dushimimana | ID:26710
-- ===========================================
SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
    MAX(salary) AS highest_salary
FROM EMPLOYEES
WHERE department = 'Computer Science';
----------------------------------------------------------------------------------------------------------
