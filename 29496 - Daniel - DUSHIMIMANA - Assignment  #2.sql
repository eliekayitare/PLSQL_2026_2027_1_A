---------------------------------------------------------------

NAMES: DUSHIMIMANA DANIEL
ID: 29496
EMAIL: danieldushimimana96@gmail.com
COURSE: Database development with PL/SQL
COURSE CODE: INSY 8311
GROUP: A
DATE: 4 October 2026

---------- ASSIGNMENT#2------------------------------------------



--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK A1: SQL Recap 
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ----------------------------------------------------     

--- (a) ---

SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS num_employees,
    COALESCE(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(COALESCE(AVG(e.salary), 0), 2) AS avg_salary,
    (
        SELECT COUNT(*)
        FROM COURSES c
        WHERE c.department = d.department_name
    ) AS num_courses
FROM DEPARTMENTS d
LEFT JOIN EMPLOYEES e
    ON d.department_name = e.department
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

----------------------------------------------------------
----------------------------------------------------------
EXPLANATION:

I created a SQL query that combines information from the departments,
employees, and courses tables to produce a department summary. 
The report shows each departments name, location, number of employees, 
total salary bill, average salary, and the number of courses offered. 
I used a LEFT JOIN so that departments with no employees still appear in the results,
and a subquery to count the number of courses for each department.
The results are sorted by total salary bill from highest to lowest,
making it easy to see which departments have the largest staff and salary budgets


--------------------------------------------------------------
--------------------------------------------------------------


---- b) ----

SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM DEPARTMENTS d
LEFT JOIN EMPLOYEES e
    ON d.department_name = e.department
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;


---------------------------------------------------------------
---------------------------------------------------------------
EXPLANATIONS

I grouped employees by department and calculated each departments total salary.
Then I compared the total salary with the departments budget 
and displayed only the departments whose total salary was higher than their budget,
along with how much they were over budget.

 

--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK B1:  Variables and DBMS_OUTPUT 
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ----------------------------------------------------     



SET SERVEROUTPUT ON;

DECLARE
   v_course_name    VARCHAR2(100) := 'Database Management Systems';
   v_credits        NUMBER(1) := 4;
   v_semester_start DATE := DATE '2024-09-01';
   v_is_heavy       BOOLEAN;
   
BEGIN
   IF v_credits >= 3 THEN
      v_is_heavy := TRUE;
   ELSE
      v_is_heavy := FALSE;
   END IF;
   
   DBMS_OUTPUT.PUT_LINE('====================================');
   DBMS_OUTPUT.PUT_LINE('COURSE INFORMATION');
   DBMS_OUTPUT.PUT_LINE('====================================');
   DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
   DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
   DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));
   DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || CASE WHEN v_is_heavy THEN 'TRUE' ELSE 'FALSE' END);
   DBMS_OUTPUT.PUT_LINE('====================================');
   
END;
/



---------------------------------------------------------------------------------------------------
---------------------------------------------------------------------------------------------------

EXPLANATIONS

This PL/SQL block declares and initializes variables for a course name,
number of credits, semester start date, and a TRUE/FALSE check to decide whether the course is considered heavy.
It then evaluates the credits: since the value is 4, which is 3 or more, the Boolean variable is set to TRUE,
and the block prints the course information in a clear format, including the course name,
credits, semester start date in a readable format, and the status Heavy Course: TRUE.
The program ends successfully after displaying the output.




--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK B2:  Variables and DBMS_OUTPUT 
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ----------------------------------------------------   



SET SERVEROUTPUT ON;

DECLARE
   v_course_name    COURSES.course_name%TYPE;
   v_instructor     COURSES.instructor%TYPE;
   v_credits        COURSES.credits%TYPE;
   v_max_students   COURSES.max_students%TYPE;
   
BEGIN
   SELECT course_name, instructor, credits, max_students
     INTO v_course_name, v_instructor, v_credits, v_max_students
     FROM COURSES
    WHERE course_id = 110;
    
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('COURSE INFORMATION (Course ID: 110)');
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
   DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
   DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
   DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);
   DBMS_OUTPUT.PUT_LINE('=====================================');
   
   IF v_max_students <= 25 THEN
      DBMS_OUTPUT.PUT_LINE(' Limited seats available!');
   END IF;
   
EXCEPTION
   WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: Course ID 110 not found in the database!');
   WHEN TOO_MANY_ROWS THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: Multiple courses found for ID 110!');
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/


----------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------
EXPLANATION

This PL/SQL block declares variables using the types of the columns in the COURSES table,
then retrieves the details for course ID 110 using a SELECT INTO statement. It stores the course name,
instructor, credits, and maximum number of students into these variables, and then prints them in a clear format.
Because the course has a maximum student count of 20, which is 25 or fewer, 
the block also prints the message Limited seats available! to show that the course has limited capacity. 
This is a simple way to fetch data from the database and display it in a readable output for the user.





--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK B3:  Variables and DBMS_OUTPUT 
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ----------------------------------------------------   

 

 SET SERVEROUTPUT ON;

DECLARE
   v_employee EMPLOYEES%ROWTYPE;
   v_hire_year NUMBER;
   v_current_year NUMBER;
   v_years_worked NUMBER;

BEGIN
   SELECT *
     INTO v_employee
     FROM EMPLOYEES
    WHERE employee_id = 22;

   v_hire_year := EXTRACT(YEAR FROM v_employee.hire_date);
   v_current_year := EXTRACT(YEAR FROM SYSDATE);
   v_years_worked := v_current_year - v_hire_year;

   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('EMPLOYEE INFORMATION & SERVICE YEARS');
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
   DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
   DBMS_OUTPUT.PUT_LINE('Salary: $' || v_employee.salary);
   DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked || ' years');
   DBMS_OUTPUT.PUT_LINE('=====================================');

EXCEPTION
   WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: Employee ID 22 not found in the database!');
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/


-------------------------------------------------------------------------------------
-------------------------------------------------------------------------------------

EXPLANATIONS

This code was designed to retrieve and display information about a specific employee
from the EMPLOYEES table, then calculate how long they have worked at the university.
It uses a %ROWTYPE variable to fetch the whole employee row for a selected employee ID, 
extracts the hire year from the hire_date column, and subtracts it from
the current year to get the number of complete years worked.
The output shows the employees full name, department, salary, hire year,
and the calculated years of service, which in this example is 6 years for Sophie Admin.
The purpose of the code is to query employee records from the database and
present important staff information in a clean, readable format for quick review.



--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK C1:   IF / ELSIF / ELSE Conditions
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ----------------------------------------------------   

 

SET SERVEROUTPUT ON;

DECLARE
   v_employee EMPLOYEES%ROWTYPE;
   v_total_earnings NUMBER;
   v_message VARCHAR2(150);
   
BEGIN
   SELECT *
     INTO v_employee
     FROM EMPLOYEES
    WHERE employee_id = 1;
    
   IF v_employee.commission_pct IS NOT NULL AND v_employee.salary > 80000 THEN
      v_message := 'High-value manager with commission';
   ELSIF v_employee.commission_pct IS NOT NULL AND v_employee.salary <= 80000 THEN
      v_message := 'Manager with commission, standard tier';
   ELSIF v_employee.commission_pct IS NULL AND v_employee.salary > 90000 THEN
      v_message := 'Senior employee, consider adding a commission incentive';
   ELSE
      v_message := 'Standard employee profile';
   END IF;
   
   v_total_earnings := v_employee.salary + (v_employee.salary * NVL(v_employee.commission_pct, 0));
   
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('EMPLOYEE COMMISSION CHECKER');
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Employee ID: ' || v_employee.employee_id);
   DBMS_OUTPUT.PUT_LINE('Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
   DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
   DBMS_OUTPUT.PUT_LINE('Salary: $' || v_employee.salary);
   DBMS_OUTPUT.PUT_LINE('Commission %: ' || NVL(TO_CHAR(v_employee.commission_pct * 100), 'None') || '%');
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Status: ' || v_message);
   DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: $' || ROUND(v_total_earnings, 2));
   DBMS_OUTPUT.PUT_LINE('=====================================');
   
EXCEPTION
   WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: Employee ID 1 not found in the database!');
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/

----------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------

EXPLANATIONS

This code fetches employee ID 1 from the database and checks whether the employee has commission and
whether their salary is high. Because John Manager earns 95,000 and has a commission percentage,
the program selects the first condition and prints: High-value manager with commission.
It also calculates total potential earnings as salary plus commission, which gives 89,
250 in this example. The purpose of the block is to evaluate the employees pay and
commission status using IF/ELSIF/ELSE logic and display a clear message and total earnings.


--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK C2:   IF / ELSIF / ELSE Conditions
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ----------------------------------------------------   


 

SET SERVEROUTPUT ON;

DECLARE
   v_course COURSES%ROWTYPE;
   v_enrolled_count NUMBER;
   v_availability_status VARCHAR2(100);
   
BEGIN
   SELECT *
     INTO v_course
     FROM COURSES
    WHERE course_id = 103;
    
   SELECT COUNT(*)
     INTO v_enrolled_count
     FROM ENROLLMENTS
    WHERE course_id = 103;
    
   IF v_enrolled_count < v_course.max_students * 0.5 THEN
      v_availability_status := 'Open, plenty of seats available';
   ELSIF v_enrolled_count >= v_course.max_students * 0.5 
         AND v_enrolled_count <= v_course.max_students * 0.8 THEN
      v_availability_status := 'Filling up, limited seats';
   ELSIF v_enrolled_count > v_course.max_students * 0.8 
         AND v_enrolled_count < v_course.max_students THEN
      v_availability_status := 'Almost full, enroll soon';
   ELSIF v_enrolled_count >= v_course.max_students THEN
      v_availability_status := 'FULL, enrollment closed';
   END IF;
   
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('COURSE AVAILABILITY CHECK');
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Course ID: ' || v_course.course_id);
   DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course.course_name);
   DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_course.max_students || ' students');
   DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled_count || ' students');
   DBMS_OUTPUT.PUT_LINE('Enrollment Rate: ' || 
      ROUND((v_enrolled_count / v_course.max_students) * 100, 2) || '%');
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_availability_status);
   DBMS_OUTPUT.PUT_LINE('=====================================');
   
EXCEPTION
   WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: Course ID 103 not found in the database!');
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/

 
 ----------------------------------------------------------------------------------------
 ----------------------------------------------------------------------------------------
 
 EXPLANATION
This PL/SQL block fetches course 103 from the COURSES table,
counts how many students are enrolled in it from the ENROLLMENTS table, 
and then checks the enrollment level against the course capacity.
It uses IF/ELSIF logic to decide whether the course is open, filling up, almost full, or full.
The output then displays the course name, maximum capacity, current enrollment, 
and a status message such as Filling up, limited seats or FULL,
enrollment closed, depending on how full the course is.


--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK C3:   IF / ELSIF / ELSE Conditions
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ----------------------------------------------------   

  
 
SET SERVEROUTPUT ON;

DECLARE
   v_student STUDENTS%ROWTYPE;
   v_age NUMBER;
   v_status VARCHAR2(100);
   v_enrollment_note VARCHAR2(100);

BEGIN
   SELECT *
     INTO v_student
     FROM STUDENTS
    WHERE student_id = 1020;

   v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);

   IF v_age < 18 THEN
      v_status := 'Minor student, parental consent required';
   ELSIF v_age >= 18 AND v_age <= 25 THEN
      v_status := 'Traditional student age';
   ELSIF v_age > 25 THEN
      v_status := 'Mature student, eligible for the evening program';
   END IF;

   IF EXTRACT(YEAR FROM v_student.enrollment_date) = 2023 THEN
      v_enrollment_note := 'First-year cohort (2023)';
   ELSE
      v_enrollment_note := 'Joined in ' || EXTRACT(YEAR FROM v_student.enrollment_date);
   END IF;

   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('STUDENT AGE CHECK REPORT');
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Student ID: ' || v_student.student_id);
   DBMS_OUTPUT.PUT_LINE('Name: ' || v_student.first_name || ' ' || v_student.last_name);
   DBMS_OUTPUT.PUT_LINE('Date of Birth: ' || TO_CHAR(v_student.date_of_birth, 'DD-MON-YYYY'));
   DBMS_OUTPUT.PUT_LINE('Age: ' || v_age || ' years');
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Age Category: ' || v_status);
   DBMS_OUTPUT.PUT_LINE('Enrollment Status: ' || v_enrollment_note);
   DBMS_OUTPUT.PUT_LINE('=====================================');

EXCEPTION
   WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: Student ID 1020 not found in the database!');
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/

-----------------------------------------------------------------------------------------------
-----------------------------------------------------------------------------------------------

EXPLANATIONS

This PL/SQL block fetches student 1020 from the STUDENTS table,
calculates the students age from the date_of_birth using MONTHS_BETWEEN and TRUNC,
and then classifies the student as minor, traditional-age, or mature based on age.
It also checks the enrollment year and
prints whether the student is in the first-year cohort of 2023 or joined in another year. 
The output shows the students name, date of birth, age, age category, and enrollment status,
making it easy to understand the students profile at a glance.


--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK D1: CASE Statements and Expressions
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ----------------------------------------------------  
 
 
 SET SERVEROUTPUT ON;

DECLARE
   v_enrollment ENROLLMENTS%ROWTYPE;
   v_computed_grade VARCHAR2(20);
   v_grade_match VARCHAR2(150);
   
BEGIN
   SELECT *
     INTO v_enrollment
     FROM ENROLLMENTS
    WHERE enrollment_id = 81;   -- use an existing ID from the table
    
   v_computed_grade := CASE
      WHEN v_enrollment.score IS NULL THEN 'Not yet graded'
      WHEN v_enrollment.score >= 90 THEN 'A'
      WHEN v_enrollment.score >= 80 THEN 'B'
      WHEN v_enrollment.score >= 70 THEN 'C'
      WHEN v_enrollment.score >= 60 THEN 'D'
      ELSE 'F'
   END;
   
   IF v_computed_grade = v_enrollment.grade THEN
      v_grade_match := 'Grade match: YES';
   ELSE
      v_grade_match := 'Grade match: NO (stored ' || v_enrollment.grade || 
                       ', computed ' || v_computed_grade || ')';
   END IF;
   
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('SCORE TO GRADE CONVERSION REPORT');
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Enrollment ID: ' || v_enrollment.enrollment_id);
   DBMS_OUTPUT.PUT_LINE('Course ID: ' || v_enrollment.course_id);
   DBMS_OUTPUT.PUT_LINE('Score: ' || v_enrollment.score);
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_enrollment.grade);
   DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE(v_grade_match);
   DBMS_OUTPUT.PUT_LINE('=====================================');
   
EXCEPTION
   WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: Enrollment ID 81 not found in the database!');
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/

----------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------
EXPLANATIONS
This block is checking the grade of a specific enrollment record from the ENROLLMENTS table. 
It fetches the row for a chosen enrollment ID, reads the stored score and grade,
and then uses a CASE statement to calculate the correct letter grade from the score based on the grading rules.
It compares the computed grade with the grade already stored in the database and prints whether they match.
If the score is NULL, it treats it as Not yet graded; if the score is 90 or above, it gives an A,
and so on down the scale. The purpose is to verify whether the stored grade is correct by
recalculating it from the score and reporting any mismatch.



--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK D2: CASE Statements and Expressions
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ----------------------------------------------------  
 

SET SERVEROUTPUT ON;

DECLARE
   v_department DEPARTMENTS%ROWTYPE;
   v_building_code VARCHAR2(50);
   v_budget_status VARCHAR2(30);
   
BEGIN
   SELECT *
     INTO v_department
     FROM DEPARTMENTS
    WHERE department_name = 'Computer Science';
    
   v_building_code := CASE v_department.department_name
      WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
      WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
      WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
      WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
      WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
      ELSE 'BLD-GN | General Wing'
   END;
   
   v_budget_status := CASE
      WHEN v_department.budget > 600000 THEN 'Well Funded'
      WHEN v_department.budget >= 400000 AND v_department.budget <= 600000 THEN 'Adequately Funded'
      WHEN v_department.budget < 400000 THEN 'Underfunded'
      ELSE 'Unknown'
   END;
   
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('DEPARTMENT BUILDING CODE REPORT');
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Department Name: ' || v_department.department_name);
   DBMS_OUTPUT.PUT_LINE('Location: ' || v_department.location);
   DBMS_OUTPUT.PUT_LINE('Budget: $' || TO_CHAR(v_department.budget, '999,999,999'));
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
   DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
   DBMS_OUTPUT.PUT_LINE('=====================================');
   
EXCEPTION
   WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: Computer Science department not found in the database!');
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/


----------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------
EXPLANATIONS

This block fetches the Computer Science record from the DEPARTMENTS table and
assigns it a building code using a simple CASE statement based on the department name.
It then evaluates the departments budget with a nested CASE expression to
determine whether it is well funded, adequately funded, or underfunded.
The output shows the department name, location, budget, assigned building code,
and budget status, making it easy to see how the department is categorized based on both its identity and funding level.





--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK D3: CASE Statements and Expressions
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ---------------------------------------------------- 
 

 SET SERVEROUTPUT ON;

DECLARE
   v_employee EMPLOYEES%ROWTYPE;
   v_rank NUMBER;
   v_rank_title VARCHAR2(30);
   v_promotion_status VARCHAR2(50);
   
BEGIN
   SELECT *
     INTO v_employee
     FROM EMPLOYEES
    WHERE employee_id = 14;
    
   v_rank := CASE
      WHEN v_employee.job_title = 'Full Professor' THEN 1
      WHEN v_employee.job_title = 'Associate Professor' THEN 2
      WHEN v_employee.job_title = 'Assistant Professor' THEN 3
      WHEN v_employee.job_title LIKE '%Developer%' OR v_employee.job_title LIKE '%Engineer%' THEN 4
      WHEN v_employee.job_title LIKE '%Admin%' OR v_employee.job_title LIKE '%Coordinator%' THEN 5
      ELSE 6
   END;
   
   v_rank_title := CASE
      WHEN v_employee.job_title = 'Full Professor' THEN 'Senior Academic'
      WHEN v_employee.job_title = 'Associate Professor' THEN 'Mid Academic'
      WHEN v_employee.job_title = 'Assistant Professor' THEN 'Junior Academic'
      WHEN v_employee.job_title LIKE '%Developer%' OR v_employee.job_title LIKE '%Engineer%' THEN 'Technical Staff'
      WHEN v_employee.job_title LIKE '%Admin%' OR v_employee.job_title LIKE '%Coordinator%' THEN 'Administrative Staff'
      ELSE 'General Staff'
   END;
   
   IF v_rank <= 2 AND v_employee.salary < 100000 THEN
      v_promotion_status := 'Promotion eligible';
   ELSE
      v_promotion_status := 'Not eligible for promotion yet';
   END IF;
   
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('JOB TITLE RANK REPORT');
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Employee ID: ' || v_employee.employee_id);
   DBMS_OUTPUT.PUT_LINE('Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
   DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
   DBMS_OUTPUT.PUT_LINE('Salary: $' || TO_CHAR(v_employee.salary, '999,999,999'));
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank);
   DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('Promotion Status: ' || v_promotion_status);
   DBMS_OUTPUT.PUT_LINE('=====================================');
   
EXCEPTION
   WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: Employee ID 14 not found in the database!');
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/

-------------------------------------------------------------------------------------------------
-------------------------------------------------------------------------------------------------

EXPLANATIONS
I fetch employee number 14 from the EMPLOYEES table,
use a CASE statement to assign a rank number and title based on the job title,
and then check whether the employee is promotion eligible by comparing the rank and salary. 
The corrected code uses the actual column names FIRST_NAME and LAST_NAME, which is why the earlier error occurred,
and it prints the employees name, job title, salary, rank number, rank title, and promotion status in a clear output. 
The result shows the employees classification and whether they qualify for promotion based on the rules:
rank 1 or 2 with salary below 100,000 means eligible, otherwise not eligible


--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK E1: Loops
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ---------------------------------------------------- 
 

SET SERVEROUTPUT ON;

DECLARE
   v_course COURSES%ROWTYPE;
   v_course_id NUMBER := 101;
   v_total_credits NUMBER := 0;
   v_total_tuition NUMBER := 0;
   v_tuition_rate NUMBER := 150000;
   v_course_tuition NUMBER;
   v_avg_cost_per_credit NUMBER;
   
BEGIN
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('TUITION FEE CALCULATOR');
   DBMS_OUTPUT.PUT_LINE('Rate: RWF ' || v_tuition_rate || ' per credit');
   DBMS_OUTPUT.PUT_LINE('=====================================');
   
   LOOP
      SELECT *
        INTO v_course
        FROM COURSES
       WHERE course_id = v_course_id;
       
      v_course_tuition := v_course.credits * v_tuition_rate;
      
      v_total_credits := v_total_credits + v_course.credits;
      v_total_tuition := v_total_tuition + v_course_tuition;
      
      DBMS_OUTPUT.PUT_LINE('Added: ' || v_course.course_name || ' (' || v_course.credits || 
                           ') | Total: ' || v_total_credits || ' credits | RWF ' || 
                           TO_CHAR(v_total_tuition, '999,999,999'));
      
      v_course_id := v_course_id + 1;
      
      EXIT WHEN v_total_credits >= 15;
      
   END LOOP;
   
   v_avg_cost_per_credit := v_total_tuition / v_total_credits;
   
   DBMS_OUTPUT.PUT_LINE('=====================================');
   DBMS_OUTPUT.PUT_LINE('FINAL TOTALS:');
   DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits);
   DBMS_OUTPUT.PUT_LINE('Total Tuition: RWF ' || TO_CHAR(v_total_tuition, '999,999,999'));
   DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || TO_CHAR(v_avg_cost_per_credit, '999,999'));
   DBMS_OUTPUT.PUT_LINE('=====================================');
   
EXCEPTION
   WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: Course not found. Reached end of available courses.');
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/

-----------------------------------------------------------------------------------------------------------
-----------------------------------------------------------------------------------------------------------
EXPLANATION
This PL/SQL block uses a basic LOOP to add courses starting from course_id 101,
one by one, until the total credit count reaches at least 15. For each course,
it fetches the course name and credits, calculates the tuition as credits  RWF 150,000,
adds it to the running total, and prints a line showing the course added, the updated total credits,
and the accumulated tuition. After the loop stops, it prints the final total credits, total tuition,
and the average cost per credit, making it easy to see the total cost of the selected courses.


--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK E2: Loops
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ---------------------------------------------------- 

 
 SET SERVEROUTPUT ON;

DECLARE
   -- Explicit cursor for Computer Science employees
   CURSOR emp_cursor IS
      SELECT employee_id, first_name, last_name, salary
        FROM EMPLOYEES
       WHERE department = 'Computer Science'
       ORDER BY employee_id;
   
   -- Cursor variables
   v_employee_id NUMBER;
   v_first_name VARCHAR2(50);
   v_last_name VARCHAR2(50);
   v_salary NUMBER;
   
   -- Tracking variables
   v_total_salary NUMBER := 0;
   v_employee_count NUMBER := 0;
   v_high_earners NUMBER := 0;
   v_low_earners NUMBER := 0;
   v_highest_salary NUMBER := 0;
   v_highest_name VARCHAR2(100);
   v_avg_salary NUMBER;
   
BEGIN
   -- Open cursor
   OPEN emp_cursor;
   
   -- WHILE loop to process each employee
   WHILE emp_cursor%FOUND OR emp_cursor%ROWCOUNT = 0 LOOP
      -- Fetch next employee
      FETCH emp_cursor INTO v_employee_id, v_first_name, v_last_name, v_salary;
      
      -- Exit if no more rows
      EXIT WHEN emp_cursor%NOTFOUND;
      
      -- Add to total salary
      v_total_salary := v_total_salary + v_salary;
      v_employee_count := v_employee_count + 1;
      
      -- Count high earners (salary > 75,000)
      IF v_salary > 75000 THEN
         v_high_earners := v_high_earners + 1;
      END IF;
      
      -- Count low earners (salary < 65,000)
      IF v_salary < 65000 THEN
         v_low_earners := v_low_earners + 1;
      END IF;
      
      -- Track highest paid employee
      IF v_salary > v_highest_salary THEN
         v_highest_salary := v_salary;
         v_highest_name := v_first_name || ' ' || v_last_name;
      END IF;
      
   END LOOP;
   
   -- Close cursor
   CLOSE emp_cursor;
   
   -- Calculate average salary
   IF v_employee_count > 0 THEN
      v_avg_salary := v_total_salary / v_employee_count;
   ELSE
      v_avg_salary := 0;
   END IF;
   
   -- Print department salary report
   DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
   DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_employee_count);
   DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, '999,999,999'));
   DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_avg_salary, '999,999,999'));
   DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
   DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
   DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' || TO_CHAR(v_highest_salary, '999,999,999'));
   DBMS_OUTPUT.PUT_LINE('==========================================');
   
EXCEPTION
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
      IF emp_cursor%ISOPEN THEN
         CLOSE emp_cursor;
      END IF;
END;
/

----------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------
EXPLANATIONS

This PL/SQL block uses a WHILE loop with an explicit cursor to process every employee assigned 
to the Computer Science department, summing their salaries,
counting those above 75,000 and below 65,000, and tracking the highest-paid employee. 
It opens the cursor, fetches each employee one by one, updates the running totals,
and stops when there are no more rows to read, 
then closes the cursor and calculates the average salary before printing the final report.
This is different from A1(a), which likely dealt with a single department row and a single summary value,
while this question goes deeper by iterating through all employees in that department 
and calculating totals from multiple records. In other words, A1(a) is a department-level summary,
whereas this question is an employee-level aggregation that produces the full salary report for Computer Science.


--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK E3: Loops
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ---------------------------------------------------- 

 

 
 SET SERVEROUTPUT ON;

DECLARE
   v_first_name VARCHAR2(50);
   v_last_name VARCHAR2(50);
   v_gpa NUMBER;
   v_enrollment_count NUMBER;
   v_performance_label VARCHAR2(30);
   v_course_load_label VARCHAR2(30);

   v_total_students NUMBER := 0;
   v_summa_count NUMBER := 0;
   v_magna_count NUMBER := 0;
   v_cum_count NUMBER := 0;
   v_satisfactory_count NUMBER := 0;
   v_probation_count NUMBER := 0;

BEGIN
   DBMS_OUTPUT.PUT_LINE('==========================================');
   DBMS_OUTPUT.PUT_LINE('ACADEMIC PERFORMANCE TABLE');
   DBMS_OUTPUT.PUT_LINE('==========================================');

   FOR v_student_id IN 1001..1010 LOOP
      BEGIN
         SELECT first_name, last_name, gpa
           INTO v_first_name, v_last_name, v_gpa
           FROM STUDENTS
          WHERE student_id = v_student_id;

         SELECT COUNT(*)
           INTO v_enrollment_count
           FROM ENROLLMENTS
          WHERE student_id = v_student_id;

         v_performance_label := CASE
            WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
            WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
            WHEN v_gpa >= 3.5 THEN 'Cum Laude'
            WHEN v_gpa >= 3.0 THEN 'Satisfactory'
            ELSE 'Probation'
         END;

         v_course_load_label := CASE
            WHEN v_enrollment_count <= 1 THEN 'Under-enrolled'
            WHEN v_enrollment_count <= 3 THEN 'Normal Load'
            ELSE 'Full Load'
         END;

         CASE v_performance_label
            WHEN 'Summa Cum Laude' THEN v_summa_count := v_summa_count + 1;
            WHEN 'Magna Cum Laude' THEN v_magna_count := v_magna_count + 1;
            WHEN 'Cum Laude' THEN v_cum_count := v_cum_count + 1;
            WHEN 'Satisfactory' THEN v_satisfactory_count := v_satisfactory_count + 1;
            WHEN 'Probation' THEN v_probation_count := v_probation_count + 1;
         END CASE;

         v_total_students := v_total_students + 1;

         DBMS_OUTPUT.PUT_LINE('ID:' || v_student_id || ' | ' || v_first_name || ' ' || v_last_name || 
                              ' | GPA:' || v_gpa || ' | ' || v_performance_label || 
                              ' | ' || v_course_load_label);

      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            NULL;
      END;

   END LOOP;

   DBMS_OUTPUT.PUT_LINE('==========================================');
   DBMS_OUTPUT.PUT_LINE('SUMMARY STATISTICS');
   DBMS_OUTPUT.PUT_LINE('==========================================');
   DBMS_OUTPUT.PUT_LINE('Total Students: ' || v_total_students);
   DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa_count);
   DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna_count);
   DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_count);
   DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory_count);
   DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation_count);
   DBMS_OUTPUT.PUT_LINE('==========================================');

EXCEPTION
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/


-------------------------------------------------------------------------------------
-------------------------------------------------------------------------------------
EXPLANATIONS

This PL/SQL block uses a numeric FOR loop over student IDs 1001 to 1010 to build the academic performance table.
For each ID, it fetches the student's first name, last name and GPA from the STUDENTS table,
then counts their rows in the ENROLLMENTS table .

 
--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK F1:  Combined Challenge 
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ---------------------------------------------------- 

SET SERVEROUTPUT ON;

DECLARE
   v_emp            employees%ROWTYPE;
   v_years          NUMBER;
   v_service_status VARCHAR2(20);
   v_pay_grade      NUMBER;
   v_raise_status   VARCHAR2(20);
   v_proposed       VARCHAR2(20);
   v_colleagues     NUMBER := 0;
   v_dept_high      NUMBER := 0;
   v_earn_more      NUMBER := 0;
BEGIN
   -- STEP 1: Profile
   SELECT * INTO v_emp FROM employees WHERE employee_id = 5;

   v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

   IF v_years < 2 THEN
      v_service_status := 'Probationary';
   ELSIF v_years <= 5 THEN
      v_service_status := 'Confirmed';
   ELSE
      v_service_status := 'Senior Staff';
   END IF;

   -- STEP 2: Salary analysis
   -- Pay grade ranges (RWF): 
   --   Grade 1: below 50,000      Grade 2: 50,000 - 69,999
   --   Grade 3: 70,000 - 89,999   Grade 4: 90,000 - 119,999
   --   Grade 5: 120,000 and above
   v_pay_grade := CASE
      WHEN v_emp.salary < 50000  THEN 1
      WHEN v_emp.salary < 70000  THEN 2
      WHEN v_emp.salary < 90000  THEN 3
      WHEN v_emp.salary < 120000 THEN 4
      ELSE 5
   END;

   IF v_years > 3 AND v_emp.salary < 85000 THEN
      v_raise_status := 'Raise recommended';
      v_proposed     := TO_CHAR(v_emp.salary * 1.10, 'FM999,999');
   ELSE
      v_raise_status := 'No raise due';
      v_proposed     := 'N/A';
   END IF;

   -- STEP 3: Department summary
   FOR r IN (SELECT salary
               FROM employees
              WHERE department = v_emp.department
                AND employee_id <> v_emp.employee_id) LOOP
      v_colleagues := v_colleagues + 1;
      IF r.salary > v_dept_high THEN
         v_dept_high := r.salary;
      END IF;
      IF r.salary > v_emp.salary THEN
         v_earn_more := v_earn_more + 1;
      END IF;
   END LOOP;

   -- STEP 4: Report
   DBMS_OUTPUT.PUT_LINE('========================================');
   DBMS_OUTPUT.PUT_LINE('        EMPLOYEE PROFILE REPORT');
   DBMS_OUTPUT.PUT_LINE('        AUCA Staff Records System');
   DBMS_OUTPUT.PUT_LINE('========================================');
   DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name ||
                        ' (ID: ' || v_emp.employee_id || ')');
   DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
   DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
   DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
                        ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
   DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
   DBMS_OUTPUT.PUT_LINE('----------------------------------------');
   DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999') ||
                        ' | Pay Grade: ' || v_pay_grade);
   DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
   DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || v_proposed);
   DBMS_OUTPUT.PUT_LINE('----------------------------------------');
   DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
   DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_high, 'FM999,999'));
   DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
   DBMS_OUTPUT.PUT_LINE('========================================');

EXCEPTION
   WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('Employee 5 not found.');
END;
/



--------------------------------------------------------------------------------------------------------
--------------------------------------------------------------------------------------------------------
EXPLANATION
The block fetches Tom's whole row into a %ROWTYPE record and computes his years of service with MONTHS_BETWEEN(SYSDATE,
hire_date) / 12, then classifies it with IF/ELSIF/ELSE. A CASE maps his salary to a pay grade using the ranges in the comment.
An IF then checks the raise rule (over 3 years of service and salary below 85,000)
and computes a proposed salary of salary * 1.10. A FOR loop over his department colleagues (excluding him) counts them,
tracks the highest salary, and counts how many earn more than Tom. Finally,
DBMS_OUTPUT prints the report, with TO_CHAR adding thousands separators to the salaries.

--   ----------------------------------------------------
     ----------------------------------------------------
--     TASK G1:  SQL
--     Student: DUSHIMIMANA  Daniel | ID: 29496
     ----------------------------------------------------
--   ---------------------------------------------------
 

SELECT COUNT(*)                                     AS total_employees,
       SUM(salary)                                  AS total_salary_bill,
       ROUND(AVG(salary))                           AS average_salary,
       COUNT(CASE WHEN salary > 75000 THEN 1 END)   AS high_earners,
       COUNT(CASE WHEN salary < 65000 THEN 1 END)   AS low_earners,
       MAX(first_name || ' ' || last_name)
          KEEP (DENSE_RANK FIRST
                ORDER BY salary DESC, employee_id) AS highest_paid_name,
       MAX(salary)                                  AS highest_salary
FROM   employees
WHERE  department = 'Computer Science';

---------------------------------------------------------------------------------------------
---------------------------------------------------------------------------------------------
EXPLANATIONS 
The query makes one pass over the Computer Science rows: COUNT,
SUM and AVG replace the running totals your loop keeps in v_employee_count, 
v_total_salary and v_avg_salary, and COUNT(CASE ...) replaces the two IF counters,
because CASE returns NULL for non-matching rows and COUNT ignores NULLs. 
KEEP (DENSE_RANK FIRST ORDER BY salary DESC, employee_id) picks the highest-paid employee,
with the employee_id tie-break matching your cursor, which keeps the first employee when salaries tie.
ROUND(AVG(salary)) matches the whole-number average your TO_CHAR prints. 
The only differences are that the SQL returns plain numbers instead of text formatted with "RWF" and thousands separators,
and that for an empty department it returns NULL for the average where E2 prints 0 (use NVL(..., 0) to match)



----------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------