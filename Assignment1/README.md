steps that should use to run  sql queries.
Install the required software
I uses Oracle SQL syntax. An Oracle database,
I used an Oracle-compatible SQL tool such as Oracle SQL Developer. Before running the file, make sure that Oracle Database is installed or that you have access to  Oracle database server.
Connect to the database
Open Oracle SQL Developer.
Create a new database connection.
Enter the username, password, hostname, port number, and service name provided by the instructor or university.
Test the connection.
Click  Connect  after the test is successful.
Check that the required tables exist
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
·  Locate and open assignment1.sql.


Run the read-only queries
Sections A, B, C, D, and F contain queries that read data without changing the tables.
1.Highlight one SQL query.
2.Click the Run Statement button or press Ctrl + Enter.
3.View the result in the results panel.
4.Check that the output matches the purpose of the task.
5.Take a screenshot showing both the query and its output for the PDF report.
running Section E   changes the database:
E1 adds a column and foreign key constraint.
E2 updates employee salaries.
E3 deletes enrolment records.
E4 creates a view.
Save changes if required
If the database uses transactions and the instructor requires changes to be saved, run:
COMMIT;
Do this only after checking that the updates and deletions are correct.
If a mistake is found before committing, use:
ROLLBACK;