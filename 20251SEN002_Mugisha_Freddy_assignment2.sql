--===================================
-- ASSIGNMENT 2 PL/SQL
-- Mugisha freddy 20251SEN002
--==================================


--=================================
--SECTION A:
--================================
--TASK A1a:
--================================
/* Explanation: This query shows each department, its location, number of employees, total salary, average salary, and number of courses. COUNT is used to count employees, while SUM and AVG calculate the total and average salary. NVL changes a NULL result to 0. The subquery counts the courses that belong to each department. LEFT JOIN is used so that departments can still appear even when they have no employees. */
SELECT 
d.department_name,
d.location,
COUNT(e.employee_id)                 AS num_employees,
NVL(SUM(e.salary), 0)                AS total_salary_bill,
NVL(ROUND(AVG(e.salary), 2), 0)      AS avg_salary,
(SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS number_of_courses
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP  BY d.department_name, d.location
ORDER  BY total_salary_bill DESC;

--==============================
--TASK A1b:
--=============================
/* Explanation: This query finds departments where the total salary is greater than the department budget. GROUP BY groups the employees according to their department. SUM adds all employee salaries, and HAVING keeps only the departments whose salary total is above the budget. The difference between the salary bill and budget is shown as over_budget. */
SELECT 
d.department_name,
d.budget,
SUM(e.salary)            AS total_salary_bill,
SUM(e.salary) - d.budget AS over_budget
FROM   departments d
JOIN   employees e ON e.department = d.department_name
GROUP  BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

--==========================
--SECTION B:
--==========================
--TASK B1:
--==========================
/* Explanation: This program stores the course name, credits, and semester start date in variables. The IF statement checks the number of credits. If the course has 3 or more credits, the Boolean variable is set to TRUE; otherwise it is FALSE. CASE WHEN is used when displaying the Boolean value because the Boolean variable cannot be directly joined with text. */
SET SERVEROUTPUT ON;

DECLARE
v_course  VARCHAR2(100):= 'Database Management Systems';
v_credits NUMBER(1):= 4;
v_start   DATE:= DATE '2024-09-01';
v_heavy   BOOLEAN;
BEGIN
IF v_credits>=3 THEN 
    v_heavy:= TRUE;
ELSE 
    v_heavy:=FALSE;
END IF;
DBMS_OUTPUT.PUT_LINE('Course: '|| v_course);
DBMS_OUTPUT.PUT_LINE('Credits: '|| v_credits);
DBMS_OUTPUT.PUT_LINE('Semester Start: '|| v_start);
DBMS_OUTPUT.PUT_LINE('Heavy Course: '|| CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/
--====================
--TASK B2
--====================
/* Explanation: SELECT INTO gets the course information from the courses table and stores it in four variables. The course is selected using course_id 110. %TYPE allows each variable to use the same data type as the related table column. The IF statement checks the maximum number of students. If it is 25 or less, the program displays "Limited Seats Available". */
SET SERVEROUTPUT ON;
DECLARE
v_name courses.course_name%TYPE;
v_instructor courses.instructor%TYPE;
v_credits courses.credits%TYPE;
v_max_students courses.max_students%TYPE;
BEGIN
SELECT course_name,instructor,credits,max_students INTO v_name,v_instructor,v_credits,v_max_students 
FROM courses WHERE course_id=110;

dbms_output.put_line('Course name:' || v_name);
dbms_output.put_line('Instructor:' || v_instructor);
dbms_output.put_line('Credits:' || v_credits);
dbms_output.put_line('Max Students:' || v_max_students);
IF v_max_students<=25 THEN 
    dbms_output.put_line('Limited Seats Available');
END IF;
END;
/
--========================
--TASK B3
--========================
/* Explanation: %ROWTYPE is used to store the complete employee record in one variable. SELECT INTO gets the employee with ID 22. The program then displays the employee's name, department, and salary. EXTRACT gets the year when the employee was hired. MONTHS_BETWEEN calculates the months between the hire date and today, and dividing by 12 gives the years of service. Values inside a %ROWTYPE variable are accessed using the column name after a dot. */
DECLARE
v_emp employees%ROWTYPE;
years_worked NUMBER;
BEGIN
SELECT * INTO v_emp FROM employees WHERE employee_id=22;
dbms_output.put_line('Full name: ' ||v_emp.first_name||' '||v_emp.last_name);
dbms_output.put_line('Department: ' ||v_emp.department);
dbms_output.put_line('Salary: ' ||v_emp.salary);
dbms_output.put_line('Hire Year: ' ||EXTRACT(YEAR FROM v_emp.hire_date));
years_worked:=(TRUNC(MONTHS_BETWEEN(SYSDATE,v_emp.hire_date)))/12;
dbms_output.put_line('Complete Years Worked: '||years_worked);
END;
/

--======================
--SECTION C:
--======================
--TASK C1
--======================
/* Explanation: %TYPE is used so the variables have the same data types as the table columns. SELECT INTO gets the employee's commission percentage and salary. The IF and ELSIF statements check the employee's salary and commission to decide which category to display. NVL changes a NULL commission to 0, so it can be used when calculating potential earnings. The salary plus the possible commission is then displayed. */
DECLARE
v_cpt employees.commission_pct%TYPE;
v_salary employees.salary%TYPE;
BEGIN 
SELECT commission_pct,salary INTO v_cpt,v_salary FROM employees WHERE employee_id=1;
IF v_cpt IS NOT NULL AND v_salary>80000 THEN
    dbms_output.put_line('High-value manager with commission');
ELSIF v_cpt IS NOT NULL AND v_salary<=80000 THEN 
    dbms_output.put_line('Manager with commission, standard tier');
ELSIF v_cpt IS NULL AND v_salary>90000 THEN 
    dbms_output.put_line('Senior employee, consider adding a commission incentive');
ELSE 
    dbms_output.put_line('Standard employee profile');
END IF;
dbms_output.put_line('Potential Earnings:'|| (v_salary + (v_salary * NVL(v_cpt,0))));
END;
/
--=======================
--TASK C2:
--=======================
/* Explanation: This program checks the availability of course 103. SELECT INTO gets the course name, maximum capacity, and number of enrolled students. LEFT JOIN is used to count enrollments, including the course even when there are no enrollments. The IF and ELSIF statements compare the number enrolled with the course capacity and give an availability status. */
DECLARE 
v_course_name courses.course_name%TYPE;
v_max_students courses.max_students%TYPE;
v_enrolled NUMBER;
status VARCHAR(100);
BEGIN 
SELECT c.course_name,c.max_students,COUNT(e.student_id) as enrolled 
INTO v_course_name,v_max_students,v_enrolled
FROM courses c
LEFT JOIN enrollments e ON c.course_id=e.course_id WHERE c.course_id=103
GROUP BY c.course_name,c.max_students;
IF v_enrolled < (v_max_students * 0.5) THEN
status:='Open, plenty of seats available';
ELSIF v_enrolled BETWEEN (v_max_students * 0.5) AND (v_max_students*0.8) THEN
status:='Filling up,limited seats';
ELSIF v_enrolled > (v_max_students*0.8) THEN 
status:='Almost full, enroll soon';
ELSIF v_enrolled>= v_max_students THEN
status:='FULL,enrollment closed';
END IF;
dbms_output.put_line('COURSE NAME: '|| v_course_name);
dbms_output.put_line('MAXIMUM CAPACITY: '|| v_max_students);
dbms_output.put_line('CURRENT ENROLLMENTS: '|| v_enrolled);
dbms_output.put_line('AVAILABILITY STATUS: '||status);

END;
/
--====================
--TASK C3:
--====================
/* Explanation: This program gets the complete student record using %ROWTYPE. It calculates the student's age from the date of birth and then uses IF and ELSIF to classify the student by age. Another IF statement checks the enrollment year to show whether the student belongs to the 2023 first-year cohort or another year. */
DECLARE 
v_students students%ROWTYPE; 
age NUMBER;
BEGIN
SELECT * INTO v_students FROM students WHERE student_id=1020;
age:= (TRUNC(MONTHS_BETWEEN(SYSDATE,v_students.date_of_birth)))/12;
IF age<18 THEN
dbms_output.put_line('Minor student, parental consent required');
ELSIF age BETWEEN 18 AND 25 THEN
dbms_output.put_line('Traditional Student Age');
ELSIF age>25 THEN 
dbms_output.put_line('Mature student, eligible for the evening program');
END IF;
IF (EXTRACT(YEAR FROM v_students.enrollment_date))=2023 THEN
dbms_output.put_line('First-year cohort (2023)');
ELSE 
dbms_output.put_line('Joined in ['||(EXTRACT(YEAR FROM v_students.enrollment_date))||']');

END IF;
END;
/
--==========================
--SECTION D:
--=========================
--TASK D1:
--==========================
/* Explanation: This program gets the student's score and stored grade from the enrollments table. CASE WHEN uses the score to calculate the grade. The calculated grade is then compared with the stored grade. If both grades are the same, the program displays "Grade match: YES"; otherwise it displays the stored and computed grades. */
DECLARE
v_score enrollments.score%TYPE;
v_grade_stored enrollments.grade%TYPE;
v_grade_computed varchar2(20);
BEGIN
SELECT score,grade INTO v_score,v_grade_stored FROM enrollments WHERE enrollment_id=5;
v_grade_computed:= CASE 
WHEN v_score>=90 THEN 'A' 
WHEN v_score>=80 AND v_score<=89.99 THEN 'B' 
WHEN v_score>=70 AND v_score<=79.99 THEN 'C'
WHEN v_score>=60 AND v_score<=69.99 THEN 'D'
WHEN v_score<60 THEN 'F'
WHEN v_score IS NULL THEN 'Not yet Graded'
END;
IF v_grade_stored=v_grade_computed THEN
dbms_output.put_line('Grade match: YES');
ELSE 
dbms_output.put_line('Grade match: NO (stored '||v_grade_stored||', computed ' ||v_grade_computed||')');
END IF;
END;
/
--====================
--TASK D2:
--====================
/* Explanation: %ROWTYPE is used to store the complete Computer Science department record in one variable. The first CASE assigns a building code according to the department name. The second CASE checks the budget and gives a funding status. The program then displays the department, building, and budget status. */
SET SERVEROUTPUT ON;
DECLARE
v_dept departments%ROWTYPE;
v_code VARCHAR2(50);
BEGIN
SELECT * INTO v_dept FROM departments WHERE department_name = 'Computer Science';
v_code := CASE v_dept.department_name
WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
ELSE 'BLD-GN | General Wing'
END;
DBMS_OUTPUT.PUT_LINE('Department: '|| v_dept.department_name);
DBMS_OUTPUT.PUT_LINE('Building: '|| v_code);
DBMS_OUTPUT.PUT_LINE('Budget status: '||CASE WHEN v_dept.budget > 600000 THEN 'Well Funded'
WHEN v_dept.budget >= 400000 THEN 'Adequately Funded' WHEN v_dept.budget<40000 THEN 'Underfunded' END);
END;
/
--========================
--TASK D3:
--=========================
/* Explanation: This program gets the complete employee record using %ROWTYPE. The first CASE gives the employee a rank based on the job title. LIKE is used to find job titles containing words such as Developer, Engineer, Admin, or Coordinator. A second CASE changes the rank number into a readable rank title. Finally, the IF statement checks whether the employee qualifies for promotion based on rank and salary. */
DECLARE
v_emp   employees%ROWTYPE;
v_rank  NUMBER;
v_title VARCHAR2(30);
BEGIN
SELECT * INTO v_emp FROM employees WHERE employee_id = 14;
v_rank := CASE WHEN v_emp.job_title = 'Full Professor'      THEN 1
WHEN v_emp.job_title = 'Associate Professor' THEN 2
WHEN v_emp.job_title = 'Assistant Professor' THEN 3
WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN 4
WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%'  THEN 5
ELSE 6 END;
v_title := CASE v_rank WHEN 1 THEN 'Senior Academic'
WHEN 2 THEN 'Mid Academic'
WHEN 3 THEN 'Junior Academic'
WHEN 4 THEN 'Technical Staff'
WHEN 5 THEN 'Administrative Staff'
ELSE 'General Staff' END;
DBMS_OUTPUT.PUT_LINE('Employee name: ' || v_emp.first_name || ' ' || v_emp.last_name);
DBMS_OUTPUT.PUT_LINE('Job title: '|| v_emp.job_title);
DBMS_OUTPUT.PUT_LINE('Rank: '|| v_rank);
DBMS_OUTPUT.PUT_LINE('Rank Title: '||v_title);
DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || v_emp.salary);

IF v_rank <= 2 AND v_emp.salary < 100000 THEN
    DBMS_OUTPUT.PUT_LINE('Promotion eligible');
ELSE
    DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
END IF;
END;
/
--===============================
--SECTION E
--===============================
--TASK E1:
--===============================
/* Explanation: This program uses a LOOP to process courses one by one, starting from course ID 101. It adds the credits of each course to get the total credits and calculates the tuition using the number of credits. EXIT WHEN stops the loop when the total credits reach at least 15. At the end, the program displays the total tuition and the average cost per credit. */
DECLARE
tuition NUMBER:=150000;
v_courses courses%ROWTYPE;
c_id NUMBER:=101;
tot_cred NUMBER:=0;
tot_tuition NUMBER:=0;
BEGIN 
LOOP 
SELECT * INTO v_courses FROM courses WHERE course_id=c_id;
tot_cred:=tot_cred + v_courses.credits;
c_id:=c_id+1;
tot_tuition:=tot_tuition+(tuition * v_courses.credits);
dbms_output.put_line('Added: '||v_courses.course_name||' ('||v_courses.credits||')
    | Total: '||v_courses.credits||' credits | RWF '||(tuition * v_courses.credits));
EXIT WHEN tot_cred>=15;
END LOOP;
dbms_output.put_line('Total tuition: '||tot_tuition||' Average cost per credit: '||(tot_tuition/tot_cred));
END;
/
--===============================
--TASK E2
--===============================
/* Explanation: This program uses a cursor to process employees in the Computer Science department one at a time. The cursor stores the employee ID, salary, first name, and last name. OPEN starts the cursor, FETCH gets each employee, and CLOSE ends the cursor. The WHILE loop continues while the cursor has found an employee. During the loop, the program counts employees, adds salaries, finds the highest-paid employee, and counts high and low earners. */
DECLARE 
CURSOR c_report IS SELECT employee_id,salary,first_name,last_name FROM employees WHERE department='Computer Science';
nbr_of_employees NUMBER:=0;
tot_salary NUMBER:=0;
v_employee_id employees.employee_id%TYPE;
v_salary employees.salary%TYPE;
v_first_name employees.first_name%TYPE;
v_last_name employees.last_name%TYPE;
high_earners NUMBER:=0;
low_earners NUMBER:=0;
highest_paid varchar2(100);
highest_salary NUMBER:=0;
BEGIN 
OPEN c_report;
FETCH c_report into v_employee_id,v_salary,v_first_name,v_last_name;
WHILE c_report%FOUND LOOP
nbr_of_employees:=nbr_of_employees+1;
tot_salary:=tot_salary + v_salary;
IF v_salary>highest_salary THEN
    highest_salary:=v_salary;
    highest_paid:=(v_first_name||' '||v_last_name);
END IF;
IF v_salary>75000 THEN 
high_earners:=high_earners+1;
ELSIF v_salary<65000 THEN
low_earners:=low_earners+1;
END IF;
FETCH c_report into v_employee_id,v_salary,v_first_name,v_last_name;
END LOOP;
CLOSE c_report;
dbms_output.put_line('==== Computer Science Salary Report =====');
dbms_output.put_line('Total Employees: '||nbr_of_employees);
dbms_output.put_line('Total Salary Bill: RWF '||tot_salary);
dbms_output.put_line('Average Salary: RWF '||(tot_salary/nbr_of_employees));
dbms_output.put_line('High Earners (>75k): '||high_earners);
dbms_output.put_line('Low Earners (<65k): '||low_earners);
dbms_output.put_line('Highest Paid: ['||highest_paid||'] - RWF '||highest_salary);
dbms_output.put_line('=========================================');
END;
/
--=============================
--TASK E3
--=============================
/* Explanation: The FOR loop goes through every student ID from 1001 to 1010, including both 1001 and 1010. For each student, the program gets the name, GPA, and number of enrollments. CASE WHEN then gives a GPA category and a course-load category. The result for each student is displayed, and the final count shows the number of students processed. */
SET SERVEROUTPUT ON;
DECLARE
v_student_name VARCHAR2(100);
v_gpa students.gpa%TYPE;
v_enr NUMBER;
stud_count NUMBER:=0;
v_label VARCHAR2(100);
v_load VARCHAR2(100);
BEGIN 
FOR i IN 1001..1010 LOOP
stud_count:=stud_count+1;
SELECT s.first_name||' '||s.last_name ,s.gpa,COUNT(e.enrollment_id) 
INTO v_student_name, v_gpa,v_enr FROM students s LEFT JOIN enrollments e ON s.student_id=e.student_id 
WHERE s.student_id=i GROUP BY s.first_name||' '||s.last_name ,s.gpa;
v_label := CASE WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude' WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
WHEN v_gpa >= 3.5 THEN 'Cum Laude' WHEN v_gpa >= 3.0 THEN 'Satisfactory' ELSE 'Probation' END;
v_load := CASE WHEN v_enr <= 1 THEN 'Under-enrolled' WHEN v_enr <= 3 THEN 'Normal Load' ELSE 'Full Load' END;
dbms_output.put_line('ID:'||i||' | '||v_student_name||' | GPA:'||v_gpa||' | '||v_label||' | '||v_load);
END LOOP;
dbms_output.put_line('Number of students: '||stud_count);
END;
/
--==========================
--SECTION F
--==========================
-- TASK F1
--==========================
/* Explanation: This program combines several PL/SQL concepts from the assignment. It gets an employee record, calculates years of service, checks the employee's service status, and assigns a pay grade based on salary. TO_CHAR is used to format the salary. The program also checks whether a salary raise is recommended. Finally, it loops through the employee's department colleagues to count them, find the highest salary, and count colleagues who earn more than the selected employee. */
--Category 1: 0-49999
--Category 2: 50000 to 59999
--Category 3: 60000 to 79999
--Category 4: 80000 to 99999
--Category 5: 100000+
DECLARE
v_emp employees%ROWTYPE;
v_emp2 employees%ROWTYPE;
years_of_service NUMBER;
pay_grade NUMBER;
emp_count NUMBER:=0;
highest_salary NUMBER:=0;
more_earners NUMBER:=0;
BEGIN
SELECT * INTO v_emp FROM employees WHERE employee_id=5;
dbms_output.put_line('=================================');
dbms_output.put_line('EMPLOYEE PROFILE REPORT');
dbms_output.put_line('AUCA Staff Records System');
dbms_output.put_line('=================================');
dbms_output.put_line('Employee: '||v_emp.first_name||' '||v_emp.last_name||' (ID: '||v_emp.employee_id||')');
dbms_output.put_line('Department: '||v_emp.department);
dbms_output.put_line('Job Title: '||v_emp.job_title);
years_of_service:=(MONTHS_BETWEEN(SYSDATE,v_emp.hire_date))/12;
dbms_output.put_line('Hire Date: '||v_emp.hire_date||' | Years of Service: '||ROUND(years_of_service,1));
IF years_of_service<2 THEN
 dbms_output.put_line('Service Status: Probationary');
ELSIF years_of_service BETWEEN 2 AND 5 THEN 
dbms_output.put_line('Service Status: Confirmed');
ELSIF years_of_service>5 THEN 
dbms_output.put_line('Service Status: Senior Staff');
END IF;
dbms_output.put_line('----------------------------------');
--Category 1: 0-49999
--Category 2: 50000 to 59999
--Category 3: 60000 to 79999
--Category 4: 80000 to 99999
--Category 5: 100000+
pay_grade:=CASE WHEN v_emp.salary<50000 THEN 1 WHEN v_emp.salary<=59999 THEN 2 WHEN v_emp.salary<=79999 THEN 3 
WHEN v_emp.salary<=99999 THEN 4 WHEN v_emp.salary>=100000 THEN 5 END;
dbms_output.put_line('Salary: RWF '||TO_CHAR(v_emp.salary,'999,999')||' Pay Grade: '||pay_grade);
IF years_of_service>3 AND v_emp.salary<85000 THEN 
dbms_output.put_line('Raise Status: Raise Recommended');
dbms_output.put_line('Proposed Salary: '||TO_CHAR((v_emp.salary * 1.10),'999,999'));
ELSE 
dbms_output.put_line('Raise Status: No raise due');
END IF;
dbms_output.put_line('----------------------------------');

FOR i IN (SELECT employee_id FROM employees WHERE department=v_emp.department AND employee_id<>v_emp.employee_id) LOOP
SELECT * INTO v_emp2 FROM employees WHERE employee_id=i.employee_id;
emp_count:=emp_count+1;
IF v_emp2.salary>highest_salary THEN 
highest_salary:=v_emp2.salary;

END IF;
IF v_emp2.salary>v_emp.salary THEN 
more_earners:=more_earners+1;
END IF;
END LOOP;
dbms_output.put_line('Dept. Colleagues: '||emp_count);
dbms_output.put_line('Dept. Highest Salary: RWF '||highest_salary);
dbms_output.put_line('Colleagues Earning More: '||more_earners);
dbms_output.put_line('===================================');
END;
/
--===========================
--SECTION G:
--===========================
--TASK G1:
--===========================
/* Explanation: This query produces the same type of salary report as the cursor program in Task E2, but it does it directly with SQL. COUNT gives the number of employees, SUM gives the total salary, AVG gives the average salary, and the conditional COUNT values give the number of high and low earners. DENSE_RANK with KEEP is used to get the name of the highest-paid employee, while MAX gets the highest salary. This SQL approach is shorter and makes summary calculations easier. */
SELECT COUNT(*) AS total_employees,
SUM(salary) AS total_salary_bill,
ROUND(AVG(salary), 2) AS avg_salary,
COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
MAX(first_name || ' ' || last_name)
KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid_name,
MAX(salary) AS highest_paid_salary
FROM employees WHERE department = 'Computer Science';




