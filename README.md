===========================================
PL/SQL Assignment2
Student: MUGISHA INTWALI PRINCE | ID: 20253SEN036
===========================================

SECTION A
TASK A1: SQL Recap 

a) This quetion aked as to find every department in DEPARTMENTS, show the department name, location, number of employees, total salary bill, average salary (rounded to 2 decimal places) and the number of courses the department offers. Match EMPLOYEES.department and 
COURSES.department to DEPARTMENTS.department_name. Departments with no 
employees or no courses must still appear, showing 0. Use a LEFT JOIN for the employees 
and a correlated subquery for the course count, and order the result by total salary bill, highest first.

b) for this one we had to use GROUP BY and HAVING, and list only the departments whose total salary bill is greater than their budget, showing department name, budget, total salary bill and the amount over budget.

Joining EMPLOYEES and COURSES to DEPARTMENTS in the same query can create multiple rows for the same department because each employee can be matched with each course in that department. This causes the rows to multiply, resulting in incorrect counts for employees and courses unless you use techniques such as COUNT(DISTINCT ...) or separate aggregations.

SECTION B
TASK B1:

In this quetion we were asked to write an anonymous block that declares and initializes the following variables, then prints all four values in a formatted way that was shown.
To print the boolean way a challenge but i overcame it by using a nested case inside the DBMS_OUTPUT.PUT_LINE block

TASK B2:

In this task we had to Use SELECT INTO and variables declared with %TYPE so that the valiables will automatically take the matching attribute datatype, and fetch the course name, instructor, credits and max_students of course_id 110 (Machine Learning) and print them. If the course has 25 or fewer seats (max_students), also print 'Limited seats available!'.

the only challenge was to figure out how to use the %type keyward which we managed to do thanks to different resouces on the internet.

TASK B3:
In this task we had to declare a variable of type employees%ROWTYPE and fetch the full row for 
employee_id 22 (Amy, Full Professor) into it. Print her full name, department, salary and hire year 
(use EXTRACT(YEAR FROM hire_date)). Then calculate and print how many complete years 
she has worked at the university

The challeng was to figure out how to use the %ROWTYPE but we figured out that it is a datatype that stores the whole row at once and individual clls can be retrieved like this " v_employee.FIRST_NAME  ".

SECTION C

TASK C1:

For this quetion we had to design an employee commition checker by fetching the employee_id 1 (John Manager). Using IF/ELSIF/ELSE, print exactly one of the following messages:
1. commission_pct IS NOT NULL and salary > 80,000: 'High-value manager with commission'
2. commission_pct IS NOT NULL and salary <= 80,000: 'Manager with commission, standard tier'
3. commission_pct IS NULL and salary > 90,000: 'Senior employee, consider adding a commission incentive'
4. otherwise: 'Standard employee profile'

to make the work and code easier i use the %rowtype to pull the whole row at once applyed the conditions and the codee is running as expected.

TASK C2:

In this task of course availablity check i had to fetch course_id 103 (PL/SQL Programming) and count the students enrolled in it using the ENROLLMENTS table. Then use IF/ELSIF to decide its availability:
1. enrolled < max_students * 0.5: 'Open, plenty of seats available'
2. enrolled between max_students * 0.5 and max_students * 0.8: 'Filling up, limited seats'
3. enrolled above max_students * 0.8 but below max_students: 'Almost full, enroll soon'
4. enrolled >= max_students: 'FULL, enrollment closed'
And then print the course name, maximum capacity, current enrollment and availability status.
Using the if statement i managed to print the required output and the code is compiling as expected.

TASK C3:

This quetion was about finding the students age by fetching student_id 1020 (Tom Clark) and calculate his age in whole years with TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12). 
I had to use IF/ELSIF/ELSE to print 'Minor student, parental consent required' if he is under 18, 'Traditional student age' if he is 18 to 25, and 'Mature student, eligible for the evening program' if he is over 25. In a separate IF, add the note 'First-year cohort (2023)' if his enrollment_date is in 2023, and 'Joined in [year]' otherwise.

To achieve this i used the if statement to check the age range and the %rowtyp to simplfy the row retrieval process, the code is good and running  


SECTIN D

TASK D1:

This task was about score grade conversion, where we had to Score to fetch the score and stored grade of enrollment_id 5. we had to use a searched CASE statement to convert the score to a letter grade: 90 and above 'A', 80 to 89.99 'B', 70 to 79.99 'C', 60 to 69.99 'D', below 60 'F', and 'Not yet graded' if the score is NULL. Compare your computed grade with the stored grade and print either 'Grade match: YES' or 'Grade match: 
NO.
To achieve this i used the case statements to detemine the grades and the code is running as expected.

TASK D2:

This task was for find the department building code and printing the fund status, to achieve this i fetch the Computer Science row from DEPARTMENTS. Use a simple CASE on department_name to assign a building code: 'Computer Science' 'BLD-CS | ICT Wing', 'Mathematics' 'BLD-MT | Science Wing', 'Business' 'BLD-BS | 
Commerce Wing', 'Engineering' 'BLD-EN | Technical Wing', 'Psychology' 'BLD-PS | Humanities Wing', any other 'BLD-GN | General Wing'. Then use a CASE expression inside the assignment or the PUT_LINE to print the budget status: above 600,000 'Well Funded', 400,000 to 600,000 'Adequately Funded', below 400,000 'Underfunded'.

TASK D3:

In this we had to determin the job title rank, to achieve that we had to fetch employee_id 14 (Nina, Assistant Professor). Use a searched CASE on job_title to assign a rank number and rank title:
• 'Full Professor': Rank 1, 'Senior Academic'
• 'Associate Professor': Rank 2, 'Mid Academic'
• 'Assistant Professor': Rank 3, 'Junior Academic'
• any title containing 'Developer' or 'Engineer': Rank 4, 'Technical Staff'
• any title containing 'Admin' or 'Coordinator': Rank 5, 'Administrative Staff'
• anything else: Rank 6, 'General Staff'
Print the employee name, job title, rank number, rank title and salary. Then use an IF to print 'Promotion eligible' if the rank is 2 or better and the salary is below 100,000, and 'Not eligible for promotion yet' otherwise. 

The challenge was that we didi not know how exctly the job title was writen  to over come that i used the LIKE keyward and search for some key words like %engineer% or %admin%. 

SECTIN E

TASK E1:

In this task we had to make a tuition calculator by assuming tuition of RWF 150,000 per credit. 
Using a basic LOOP (LOOP ... EXIT WHEN ... END LOOP), add courses one at a time in course_id order starting from 101, fetching each course's name and credits from COURSES. Keep a running total of credits and tuition and exit when the total reaches 15 credits or more. For each iteration print a line like the one below, and after the loop print the final total and the average cost per credit.

using the loop statement was the challenge but i have been able to fihure out how to use it and i also used the %type statement to make my valiables mutch the type of the attributes in the relation.

TASK E2:

In this ask we were asked to make areport of the department budget that aligns with the report in the A1 quetion like this:
========== Computer science salary report =======
Total Employees: X
Total Salary Bill: RWF X
Average Salary: RWF X
High Earners (>75k): X
Low Earners (<65k): X
Highest Paid: [Name] - RWF X
=================================================
using the while loop i fetched and calculate the data and desplayed it as requested.

TASK E3:

In this task we had to make an academic performance table using a for loop to achieve this i also used the %type on some valiables and case statements for determing the enrollment status. the output is well structed like this:
ID:1001 | Alice Johnson | GPA:3.8 | Magna Cum Laude | Full Load
ID:1002 | Bob Smith | GPA:3.2 | Satisfactory | Normal Load

SECTION F

In this task  ihadto make an employe reposrt by writing a single anonymous block that produces an employee profile report for employee_id 5 (Tom Engineer). The block had combine the concepts from Sections B to E and the final print had to be like this:
========================================
EMPLOYEE PROFILE REPORT
AUCA Staff Records System
========================================
Employee: Tom Engineer (ID: 5)
Department: Computer Science
Job Title: Software Engineer
Hire Date: 15-SEP-19 | Years of Service: X.X
Service Status: X
----------------------------------------
Salary: RWF 80,000 | Pay Grade: X
Raise Status: X
Proposed Salary: RWF X
----------------------------------------
Dept. Colleagues: X
Dept. Highest Salary: RWF X
Colleagues Earning More: X
========================================

SECTION G

The task was for making an output that is similar to that of E2 but using plain SQL query