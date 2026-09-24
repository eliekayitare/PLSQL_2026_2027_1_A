INSY 8311 – Assignment 1: SQL Mastery

Student Name: Rawan Omer Bakheet Ahmed
Student ID: 28526
Group : A
1. Requirements

Before running the queries, make sure that:

Oracle Database is installed and running.

The XEPDB1 database is available.

You are connected to the correct Oracle user/schema.

The following tables already exist:

STUDENTS

COURSES

ENROLLMENTS

EMPLOYEES

DEPARTMENTS

The assignment data has already been inserted into the tables.

Oracle SQL Developer is open.

2. How to Connect

Open Oracle SQL Developer.

Open the connection used for the assignment.

Make sure the connection is using XEPDB1.

Connect to the schema containing the five assignment tables.

Open the .sql file.

3. How to Run the Queries

The SQL file is divided into Sections A–F. Each question has a comment before its SQL code. Run the questions one at a time so that the result of each query can be checked.

Section A – Filtering, Sorting and Expressions

A1 – Students with GPA 3.5 or higher

Find the comment -- A1 in the SQL file.

Place the cursor inside the A1 query.

Click Run Statement (▶) or press Ctrl + Enter.

Check the results in the results table.

Confirm that the output contains first name, last name, and email and that the GPA condition and descending order are correct.

A2 – Computer Science courses with 4 credits

Find -- A2.

Select/run only the A2 query.

Check the results.

Confirm that the courses belong to Computer Science and have 4 credits.

A3 – Student standing using CASE

Find -- A3.

Run the A3 query.

Check the standing column.

Confirm that students are classified as Honors, Good, or Probation according to their GPA.

A4 – Students with email.com and enrollment date from 2024

Find -- A4.

Run the query.

Check the student name and enrollment date.

Confirm that the email domain and date conditions are applied and that the results are sorted by enrollment date.

Section B – Aggregation and Grouping

B1 – Average salary by department

Find -- B1.

Run the query.

Check the department names and average salaries.

Confirm that the average salary is rounded to two decimal places and ordered from highest to lowest.

B2 – Number of students in each course

Find -- B2.

Run the query.

Check the course names and enrollment counts.

Confirm that courses with zero enrollments are also displayed.

B3 – Courses with more than 5 enrollments

Find -- B3.

Run the query.

Check the course names and enrollment counts.

Confirm that only courses with more than 5 enrollments are shown.

B4 – Average score for each student

Find -- B4.

Run the query.

Check the student full names and average scores.

Confirm that the averages are rounded to one decimal place and that students without a non-NULL score are not included.

B5 – Highest, lowest and average GPA

Find -- B5.

Run the query.

Check the three labeled columns.

Confirm that the highest, lowest, and average GPA are returned in one result.

Section C – Joins

C1 – Student, course and grade

Find -- C1.

Run the query.

Check the student full name, course name, and grade.

Confirm that the query returns the enrollment records using the required inner joins.

C2 – Courses and department budget

Find -- C2.

Run the query.

Check the course names and department budgets.

Confirm that every course is included, even when there is no matching department budget.

C3 – Employees and managers

Find -- C3.

Run the query.

Check the employee and manager names.

Confirm that employees without managers show No Manager.

C4 – Students with no enrollments

Find -- C4.

Run the query.

Check the student names returned.

Confirm that these students do not have any enrollment.

C5 – Departments, managers and employee count

Find -- C5.

Run the query.

Check the department name, manager name, and employee count.

Confirm that there is one row for each department.

Section D – Subqueries

D1 – Students enrolled in PL/SQL Programming

Find -- D1.

Run the query.

Check the student names.

Confirm that the students returned are enrolled in PL/SQL Programming / course code CS202.

D2 – Courses with average score above the overall average

Find -- D2.

Run the query.

Check the courses returned.

Confirm that their average enrollment score is above the overall average score.

D3 – Highest-paid employee in each department

Find -- D3.

Run the query.

Check the employee names and salaries.

Confirm that the employees returned have the highest salary in their own department.

D4 – Courses with no enrollments

Find -- D4.

Run the query.

Check the course names.

Confirm that the courses returned have never appeared in the ENROLLMENTS table.

Section E – Data Definition and Manipulation

Important: Section E contains statements that change the database. Run these carefully and do not repeat them unnecessarily.

E1 – Add advisor_id

Find -- E1.

Run the ALTER TABLE statement.

Check that the statement completes successfully.

Do not run it again if the advisor_id column has already been added.

You can check the column with:

DESC STUDENTS;

E2 – Increase Engineering salaries by 5%

Find -- E2.

First run the checking SELECT statement included before the UPDATE.

Check which employees will be affected.

Run the UPDATE statement.

Run the verification SELECT after the UPDATE.

Compare the old and new salaries.

Do not run the UPDATE repeatedly because each execution increases the salary again.

E3 – Delete selected enrollments

Find -- E3.

First run the SELECT statement provided before the DELETE.

Check the rows that match:

Status = Active

Grade = C

Score below 73

If the rows are the intended rows, run the DELETE statement.

Run the verification SELECT after the DELETE.

Check that the selected rows were removed.

Do not run the DELETE repeatedly.

E4 – Create and check the honor_roll view

Find -- E4.

Run the CREATE VIEW statement.

Make sure Oracle reports that the view was created successfully.

Run:

SELECT * FROM honor_roll;

Check that the view contains students with GPA 3.7 or above.

If the view already exists, do not create it again without first handling the existing view.

Section F – Bonus

F1 – Rank students by GPA within enrollment date

Find -- F1.

Run the query.

Check the student name, enrollment date, GPA, and rank.

Confirm that the ranking is calculated within each enrollment-date cohort.

For Sections A–D and F, the queries are mainly SELECT statements, so they can normally be tested without changing the stored data.

For Section E, follow the instructions carefully because ALTER TABLE, UPDATE, DELETE, and CREATE VIEW can change the database structure or data.

4. Checking the Tables

If you want to check that the required tables exist, run:

SELECT table_name
FROM user_tables
ORDER BY table_name;

The assignment tables should be listed.

5. Checking Query Results

After running each query:

Read the result shown by Oracle SQL Developer.

Check that the required columns are present.

Check that the filtering condition is correct.

Check sorting, grouping, or joins when required.

Compare the result with the question in the assignment.

6. Important Notes

Run each query separately while testing.

Make sure you are connected to the correct schema.

Do not run UPDATE or DELETE statements repeatedly.

Do not run the E1 ALTER TABLE statement repeatedly.

Check the SELECT statement before running the related DELETE.

Save the SQL file after making any changes.