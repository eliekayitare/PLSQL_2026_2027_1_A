-- ===========================================
-- TASK A1(a): SQL Recap
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: The LEFT JOIN keeps departments without employees, and a subquery counts courses per department to avoid row fan-out.
SELECT d.department_name, d.location, COUNT(e.employee_id) AS num_employees, NVL(SUM(e.salary),0) AS total_salary_bill,
ROUND(NVL(AVG(e.salary),0),2) AS avg_salary, (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS num_courses
FROM departments d LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location ORDER BY total_salary_bill DESC;

-- ===========================================
-- TASK A1(b): SQL Recap (Departments Over Budget)
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: The GROUP BY aggregates salaries per department and HAVING keeps only the departments where the salary bill exceeds the budget.
SELECT d.department_name, d.budget, SUM(e.salary) AS total_salary_bill, SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget HAVING SUM(e.salary) > d.budget ORDER BY amount_over_budget DESC;


-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: This Declares the four required variables and converts the BOOLEAN to text (because dbms_output cannot print BOOLEAN directly).
SET SERVEROUTPUT ON
DECLARE
  v_course_name VARCHAR2(100) := 'Database Management Systems';
  v_credits     NUMBER(1)     := 4;
  v_sem_start   DATE          := DATE '2024-09-01';
  v_heavy       BOOLEAN;
  v_heavy_txt   VARCHAR2(5);
BEGIN
  v_heavy := (v_credits >= 3);
  v_heavy_txt := CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END;
  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_sem_start,'DD-MON-YY'));
  DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_txt);
END;
/

-- ===========================================
-- TASK B2: %TYPE and DBMS_OUTPUT
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: What %TYPE does is that it anchors each variable to the column's data type and IF adds the limited-seats note.
SET SERVEROUTPUT ON
DECLARE
  v_name courses.course_name%TYPE;
  v_instructor courses.instructor%TYPE;
  v_credits courses.credits%TYPE;
  v_max courses.max_students%TYPE;
BEGIN
  SELECT course_name, instructor, credits, max_students INTO v_name, v_instructor, v_credits, v_max
  FROM courses WHERE course_id = 110;
  DBMS_OUTPUT.PUT_LINE('Course: ' || v_name);
  DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
  DBMS_OUTPUT.PUT_LINE('Max Seats: ' || v_max);
  IF v_max <= 25 THEN DBMS_OUTPUT.PUT_LINE('Limited seats available!'); END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN DBMS_OUTPUT.PUT_LINE('Course 110 not found.');
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE and DBMS_OUTPUT
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: %ROWTYPE fetches the whole employee row in one variable and then MONTHS_BETWEEN 
--gives service length in whole ywars (complete 12 months).
SET SERVEROUTPUT ON
DECLARE
  v_emp employees%ROWTYPE;
  v_years NUMBER;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 22;
  DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
  DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
  v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date)/12);
  DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years);
END;
/


-- ===========================================
-- TASK C1: IF/ELSIF/ELSE for Commission Checker
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: The condition statement picks exactly one profile message and then NVL treats 
--a missing commission as zero when calculating total earnings.
SET SERVEROUTPUT ON
DECLARE
  v_emp employees%ROWTYPE;
  v_total NUMBER;
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 1;
  IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
  ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
  ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
  ELSE DBMS_OUTPUT.PUT_LINE('Standard employee profile'); END IF;
  v_total := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct,0));
  DBMS_OUTPUT.PUT_LINE('Total potential earnings: ' || TO_CHAR(v_total,'999,999.99'));
END;
/

-- ===========================================
-- TASK C2: IF/ELSIF/ELSE for Course Availability Check
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: We Count enrollments  and use IF/ELSIF/ELSE  based on max_students to pick the availability label.
SET SERVEROUTPUT ON
DECLARE
  v_name courses.course_name%TYPE;
  v_max courses.max_students%TYPE;
  v_enrolled NUMBER;
  v_status VARCHAR2(60);
BEGIN
  SELECT course_name, max_students INTO v_name, v_max FROM courses WHERE course_id = 103;
  SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = 103;
  IF v_enrolled < v_max * 0.5 THEN v_status := 'Open, plenty of seats available';
  ELSIF v_enrolled <= v_max * 0.8 THEN v_status := 'Filling up, limited seats';
  ELSIF v_enrolled < v_max THEN v_status := 'Almost full, enroll soon';
  ELSE v_status := 'FULL, enrollment closed'; END IF;
  DBMS_OUTPUT.PUT_LINE('Course: ' || v_name);
  DBMS_OUTPUT.PUT_LINE('Capacity: ' || v_max);
  DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled);
  DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/

-- ===========================================
-- TASK C3: IF/ELSIF/ELSE for Student Age Check
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: The TRUNC (truncate) function removes extra decimal places and gives age in whole years
-- and then two the  separate IFs classify age band and enrollment year.
SET SERVEROUTPUT ON
DECLARE
  v_stu students%ROWTYPE;
  v_age NUMBER;
BEGIN
  SELECT * INTO v_stu FROM students WHERE student_id = 1020;
  v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_stu.date_of_birth)/12);
  IF v_age < 18 THEN DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
  ELSIF v_age <= 25 THEN DBMS_OUTPUT.PUT_LINE('Traditional student age');
  ELSE DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program'); END IF;
  IF EXTRACT(YEAR FROM v_stu.enrollment_date) = 2023 THEN DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
  ELSE DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_stu.enrollment_date)); END IF;
END;
/


-- ===========================================
-- TASK D1: Score to Grade conversions
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: The CASE sets the score ranges and gives them the letters, treating  the ones not marked as Null and
--compares with the stored grade (the CASE statement is assigned to a variable for storage and reusability purposes). 
SET SERVEROUTPUT ON
DECLARE
  v_score enrollments.score%TYPE;
  v_stored enrollments.grade%TYPE;
  v_computed VARCHAR2(20);
BEGIN
  SELECT score, grade INTO v_score, v_stored FROM enrollments WHERE enrollment_id = 5;
  v_computed := CASE WHEN v_score IS NULL THEN 'Not yet graded'
                     WHEN v_score >= 90 THEN 'A'
                     WHEN v_score >= 80 THEN 'B'
                     WHEN v_score >= 70 THEN 'C'
                     WHEN v_score >= 60 THEN 'D'
                     ELSE 'F' END;
  IF v_stored = v_computed THEN DBMS_OUTPUT.PUT_LINE('Grade match: YES');
  ELSE DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored || ', computed ' || v_computed || ')'); END IF;
END;
/

-- ===========================================
-- TASK D2: Department Building Codes
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: The CASE maps department_name to a building code and then the second CASE expression assigns the budget status.
SET SERVEROUTPUT ON
DECLARE
  v_dept departments%ROWTYPE;
  v_bldg VARCHAR2(50);
  v_budget VARCHAR2(30);
BEGIN
  SELECT * INTO v_dept FROM departments WHERE department_name = 'Computer Science';
  v_bldg := CASE v_dept.department_name
              WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
              WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
              WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
              WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
              WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
              ELSE 'BLD-GN | General Wing' END;
  v_budget := CASE WHEN v_dept.budget > 600000 THEN 'Well Funded'
                   WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
                   ELSE 'Underfunded' END;
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
  DBMS_OUTPUT.PUT_LINE('Building:   ' || v_bldg);
  DBMS_OUTPUT.PUT_LINE('Budget:     ' || v_dept.budget || ' (' || v_budget || ')');
END;
/

-- ===========================================
-- TASK D3: Job Title Rank 
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: Searched CASE ranks the job title (LIKE for Developer/Engineer/Admin/Coordinator); IF decides promotion eligibility.
SET SERVEROUTPUT ON
DECLARE
  v_emp employees%ROWTYPE;
  v_rank NUMBER;
  v_title VARCHAR2(40);
BEGIN
  SELECT * INTO v_emp FROM employees WHERE employee_id = 14;
  v_rank := CASE WHEN v_emp.job_title = 'Full Professor' THEN 1
                 WHEN v_emp.job_title = 'Associate Professor' THEN 2
                 WHEN v_emp.job_title = 'Assistant Professor' THEN 3
                 WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN 4
                 WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN 5
                 ELSE 6 END;
  v_title := CASE v_rank WHEN 1 THEN 'Senior Academic' WHEN 2 THEN 'Mid Academic'
                         WHEN 3 THEN 'Junior Academic' WHEN 4 THEN 'Technical Staff'
                         WHEN 5 THEN 'Administrative Staff' ELSE 'General Staff' END;
  DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  DBMS_OUTPUT.PUT_LINE('Job: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank || ' - ' || v_title);
  DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
  IF v_rank <= 2 AND v_emp.salary < 100000 THEN DBMS_OUTPUT.PUT_LINE('Promotion eligible');
  ELSE DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet'); END IF;
END;
/

-- ===========================================
-- TASK E1: Basic LOOP  (Tuition Calculator)
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: This is a Basic LOOP wich stops once 15 credits are reached; each iteration gets the next course by course_id.
SET SERVEROUTPUT ON
DECLARE
  v_id courses.course_id%TYPE := 101;
  v_name courses.course_name%TYPE;
  v_credits courses.credits%TYPE;
  v_total_cr NUMBER := 0;
  v_total_rw NUMBER := 0;
  v_rate CONSTANT NUMBER := 150000;
BEGIN
  LOOP
    EXIT WHEN v_total_cr >= 15;
    BEGIN
      SELECT course_name, credits INTO v_name, v_credits FROM courses WHERE course_id = v_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN EXIT; END;
    v_total_cr := v_total_cr + v_credits;
    v_total_rw := v_total_cr * v_rate;
    DBMS_OUTPUT.PUT_LINE('Added: ' || v_name || ' (' || v_credits || ') | Total: ' || v_total_cr || ' credits | RWF ' || TO_CHAR(v_total_rw,'999,999,999'));
    v_id := v_id + 1;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('------------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Final Total Credits : ' || v_total_cr);
  DBMS_OUTPUT.PUT_LINE('Final Tuition       : RWF ' || TO_CHAR(v_total_rw,'999,999,999'));
  DBMS_OUTPUT.PUT_LINE('Avg Cost per Credit : RWF ' || TO_CHAR(v_total_rw / v_total_cr,'999,999.99'));
END;
/

-- ===========================================
-- TASK E2: WHILE Loop (CS Salary Report)
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: The WHILE loop fetches rows from an explicit cursor until %NOTFOUND, 
--which gets totals and tracking high/low earners and the top salary.
SET SERVEROUTPUT ON
DECLARE
  CURSOR c_cs IS SELECT first_name, last_name, salary FROM employees WHERE department = 'Computer Science' ORDER BY employee_id;
  v_row c_cs%ROWTYPE;
  v_total NUMBER := 0; v_count NUMBER := 0; v_high NUMBER := 0; v_low NUMBER := 0;
  v_top_name VARCHAR2(100); v_top_sal NUMBER := 0; v_fetch_ok BOOLEAN := TRUE;
BEGIN
  OPEN c_cs;
  WHILE v_fetch_ok LOOP
    FETCH c_cs INTO v_row;
    IF c_cs%NOTFOUND THEN v_fetch_ok := FALSE;
    ELSE
      v_count := v_count + 1;
      v_total := v_total + v_row.salary;
      IF v_row.salary > 75000 THEN v_high := v_high + 1; END IF;
      IF v_row.salary < 65000 THEN v_low := v_low + 1; END IF;
      IF v_row.salary > v_top_sal THEN v_top_sal := v_row.salary; v_top_name := v_row.first_name || ' ' || v_row.last_name; END IF;
    END IF;
  END LOOP;
  CLOSE c_cs;
  DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
  DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
  DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total,'999,999'));
  DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total/NULLIF(v_count,0),2),'999,999.99'));
  DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
  DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low);
  DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_name || ' - RWF ' || TO_CHAR(v_top_sal,'999,999'));
  DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop (Academic Performance)
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: The FOR  loop, loops through student IDs from 1001 to 1010 to fetch their academic and enrollment data; 
--CASE  assigns performance and course-load labels and then tallies the totals for each.
SET SERVEROUTPUT ON
DECLARE
  v_name students.first_name%TYPE; v_last students.last_name%TYPE; v_gpa students.gpa%TYPE;
  v_enr NUMBER; v_perf VARCHAR2(25); v_load VARCHAR2(20);
  v_printed NUMBER := 0; v_sl NUMBER := 0; v_ml NUMBER := 0; v_cl NUMBER := 0; v_sat NUMBER := 0; v_prob NUMBER := 0;
BEGIN
  FOR i IN 1001..1010 LOOP
    BEGIN
      SELECT first_name, last_name, gpa INTO v_name, v_last, v_gpa FROM students WHERE student_id = i;
    EXCEPTION WHEN NO_DATA_FOUND THEN CONTINUE; END;
    SELECT COUNT(*) INTO v_enr FROM enrollments WHERE student_id = i;
    v_perf := CASE WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude' WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                   WHEN v_gpa >= 3.5 THEN 'Cum Laude' WHEN v_gpa >= 3.0 THEN 'Satisfactory' ELSE 'Probation' END;
    v_load := CASE WHEN v_enr <= 1 THEN 'Under-enrolled' WHEN v_enr <= 3 THEN 'Normal Load' ELSE 'Full Load' END;
    DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || RPAD(v_name || ' ' || v_last,20) || ' | GPA:' || v_gpa || ' | ' || RPAD(v_perf,20) || ' | ' || v_load);
    v_printed := v_printed + 1;
    CASE v_perf WHEN 'Summa Cum Laude' THEN v_sl := v_sl + 1 WHEN 'Magna Cum Laude' THEN v_ml := v_ml + 1
                WHEN 'Cum Laude' THEN v_cl := v_cl + 1 WHEN 'Satisfactory' THEN v_sat := v_sat + 1 ELSE v_prob := v_prob + 1 END CASE;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
  DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_sl);
  DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_ml);
  DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cl);
  DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_sat);
  DBMS_OUTPUT.PUT_LINE('Probation: ' || v_prob);
END;
/


-- ===========================================
-- TASK F1: Employee Profile Report
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: Combines: %ROWTYPE, IF/ELSIF service classification, CASE pay grade, FOR loop over colleagues, then prints the full report.
SET SERVEROUTPUT ON
DECLARE
  v_emp employees%ROWTYPE;
  v_years NUMBER; v_status VARCHAR2(20); v_grade NUMBER;
  v_raise_msg VARCHAR2(30); v_proposed NUMBER;
  v_colleagues NUMBER := 0; v_max_sal NUMBER := 0; v_more NUMBER := 0;
BEGIN
  -- Step 1: Profile
  SELECT * INTO v_emp FROM employees WHERE employee_id = 5;
  v_years := ROUND(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date)/12, 1);
  IF v_years < 2 THEN v_status := 'Probationary';
  ELSIF v_years <= 5 THEN v_status := 'Confirmed';
  ELSE v_status := 'Senior Staff'; END IF;
 
  -- Step 2: Salary Analysis (pay grades: 1:<50k, 2:50-69k, 3:70-89k, 4:90-109k, 5:>=110k)
  v_grade := CASE WHEN v_emp.salary < 50000 THEN 1 WHEN v_emp.salary < 70000 THEN 2
                  WHEN v_emp.salary < 90000 THEN 3 WHEN v_emp.salary < 110000 THEN 4 ELSE 5 END;
  IF v_years > 3 AND v_emp.salary < 85000 THEN v_raise_msg := 'Raise recommended'; v_proposed := ROUND(v_emp.salary * 1.10);
  ELSE v_raise_msg := 'No raise due'; v_proposed := v_emp.salary; END IF;

  -- Step 3: Department Summary
  FOR r IN (SELECT employee_id, salary FROM employees WHERE department = v_emp.department AND employee_id <> v_emp.employee_id) LOOP
    v_colleagues := v_colleagues + 1;
    IF r.salary > v_max_sal THEN v_max_sal := r.salary; END IF;
    IF r.salary > v_emp.salary THEN v_more := v_more + 1; END IF;
  END LOOP;

  -- Step 4: Report
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
  DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
  DBMS_OUTPUT.PUT_LINE('========================================');
  DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
  DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
  DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
  DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date,'DD-MON-YY') || ' | Years of Service: ' || v_years);
  DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_status);
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary,'999,999') || ' | Pay Grade: ' || v_grade);
  DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_msg);
  DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed,'999,999'));
  DBMS_OUTPUT.PUT_LINE('----------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
  DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_max_sal,'999,999'));
  DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_more);
  DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ===========================================
-- TASK G1: SQL version of E2 report 
-- Student: [Cyubahiro Ivan] | ID: [28314]
-- ===========================================
-- Explanation: The single plain SQL statement aggregates the Computer Science department and pulls the top earner via a scalar subquery.
SELECT COUNT(*)AS total_employees,
       SUM(salary)AS total_salary_bill,
       ROUND(AVG(salary),2) AS avg_salary,
       SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
       SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
       MAX(salary) AS highest_salary,
       MAX(first_name || ' ' || last_name)
         KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid
FROM employees
WHERE department = 'Computer Science';