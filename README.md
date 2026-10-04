PL/SQL Assignment README.MD 

steps that should use to run  sql queries.
1.Install the required software
I uses Oracle SQL syntax. An Oracle database,
I used an Oracle-compatible SQL tool such as Oracle SQL Developer. Before running the file, make sure that Oracle Database is installed or that you have access to  Oracle database server.
2.Connect to the database
3.Open Oracle SQL Developer.
4.Create a new database connection.
5.Enter the username, password, hostname, port number, and service name provided by the instructor or university.
6.Test the connection.
7.Click  Connect  after the test is successful.
8.Check that the required tables exist
The SQL queries need the following tables:
students
courses
enrollments
employees
departments
Before running the assignment, check that the tables exist by running:
sql
SELECT table_name
FROM user_tables;
The database must also contain the columns used in the assignment. For example:
students: student_id, first_name, last_name, email, gpa, enrollment_date
courses: course_id, course_name, course_code, department, instructor, credits
enrollments: student_id, course_id, score, grade, status
employees: employee_id, first_name, last_name, department, salary, manager_id
departments: department_name, budget, manager_id
4.Open the SQL file
·  Open Oracle SQL Developer.
·  Select Open.
·  Locate and open assignment2.sql.
A1(a) - Department Summary
This query displays every department, including departments with no employees or courses. It uses a LEFT JOIN for employees and a correlated subquery to count courses.
A1(b) - Departments Over Budget
This query uses GROUP BY and HAVING to display only departments where the total salary bill is greater than the department budget.
Why not join EMPLOYEES and COURSES directly?
Joining EMPLOYEES and COURSES in the same query can create multiple rows for the same employee because each employee may be matched with multiple courses. This causes aggregate functions such as COUNT and SUM to count duplicated rows and produce incorrect results.
B1 - Variables
An anonymous PL/SQL block is used to declare variables, initialize them, and print their values using DBMS_OUTPUT.
The Boolean value is converted to text before printing because DBMS_OUTPUT.PUT_LINE cannot directly print a Boolean.
B2 - Course Information
SELECT INTO and %TYPE variables are used to retrieve the course name, instructor, credits, and maximum number of students for course ID 110. The block also checks whether the course has 25 or fewer seats.
B3 - Employee Information
An employees%ROWTYPE variable is used to store the complete row for employee ID 22. The block prints the employee's name, department, salary, hire year, and calculates the complete years worked at the university.
C1 - Employee Commission Checker
Uses conditional statements to classify an employee based on salary and commission status.
C2 - Course Availability Check
Checks the number of enrolled students against the course capacity and displays the appropriate availability message.
C3 - Student Age Check
Calculates the student's age and uses IF / ELSIF / ELSE to classify the student.
D1 - Score to Grade
Uses a searched CASE statement to convert a numerical score into a letter grade and compares it with the stored grade.
D2 - Department Building Codes
Uses CASE to assign a building code and determine the department's funding status.
D3 - Job Title Rank
Uses CASE to assign a rank number and title based on the employee's job title.
E1 - Tuition Fee Calculator
Uses a basic LOOP to add courses until the total number of credits reaches at least 15.
E2 - Department Salary Report
Uses a WHILE loop to process Computer Science employees and calculate the total salary, average salary, high earners, low earners, and highest-paid employee.
E3 - Academic Performance Table
Uses a numeric FOR loop to process students from ID 1001 to 1010 and assign performance and course-load labels.
F1 - Employee Profile Report
This anonymous block combines %ROWTYPE, calculations, IF / ELSIF / ELSE, CASE, and FOR loops to produce a complete employee profile report.
G1 - Salary Report Query
A plain SQL query is used to produce the same figures as the E2 PL/SQL report. The SQL result is compared with the E2 result to verify the calculations.
