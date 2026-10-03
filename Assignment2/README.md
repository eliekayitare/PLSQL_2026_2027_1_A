# Assignment 2 – PL/SQL Fundamentals

**Student ID:** 20253SEN015
**Student Name:** MUTWARE Shammah
**Course:** INSY 8311 – Database Development with PL/SQL
**Assignment:** Assignment 2 – PL/SQL Fundamentals (Variables, Conditions and Loops)

## 1. Introduction

This assignment was completed to practice the fundamentals of PL/SQL using the lecturer schema in Oracle Database.

The work involved SQL queries and PL/SQL anonymous blocks using the STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, and DEPARTMENTS tables.

The main topics covered were variables, SELECT INTO, `%TYPE`, `%ROWTYPE`, IF statements, CASE statements, loops, and SQL aggregate functions.

## 2. My Approach

I started by reading each question and identifying whether it required a normal SQL query or a PL/SQL anonymous block.

For Section A, I used SQL queries with joins, aggregate functions, GROUP BY, HAVING, and subqueries to retrieve and summarize the required information.

For the PL/SQL sections, I followed the requirements of each question by:

* Declaring variables with the required data types.
* Using `%TYPE` when storing values from table columns.
* Using `%ROWTYPE` when working with complete employee records.
* Using SELECT INTO to retrieve records from the database.
* Using IF, ELSIF, and ELSE for conditional decisions.
* Using CASE statements for grading, funding, ranking, and performance classification.
* Using LOOP, WHILE LOOP, and FOR LOOP to process records.
* Using `DBMS_OUTPUT.PUT_LINE` to display the results.

For the final SQL question, I used SQL aggregate functions to calculate the Computer Science employee information and compared it with the PL/SQL result from E2.

## 3. Testing Process

I tested my SQL queries and PL/SQL blocks in Oracle SQL Developer using the lecturer schema in the XEPDB1 database.

Before running the PL/SQL blocks, I enabled server output using:

```sql
SET SERVEROUTPUT ON;
```

I executed the questions one block at a time and checked the results displayed by `DBMS_OUTPUT.PUT_LINE`.

For the questions that retrieved information from specific records, I checked that the selected IDs returned the expected records.

For the loop exercises, I checked that the loops processed the required records according to the conditions given in the questions.

I also compared the results of E2 and G1 because both were used to obtain the Computer Science employee salary information using different approaches.

The outputs from my testing were captured and included in the PDF report.

## 4. Lessons Learned

Through this assignment, I learned how to:

* Declare and use PL/SQL variables.
* Use `%TYPE` to match a variable with a database column data type.
* Use `%ROWTYPE` to store a complete row.
* Retrieve database values using SELECT INTO.
* Use IF, ELSIF, and ELSE statements.
* Use simple CASE and searched CASE statements.
* Use basic LOOP, WHILE LOOP, and FOR LOOP.
* Display results using `DBMS_OUTPUT.PUT_LINE`.
* Use aggregate functions such as COUNT, SUM, and AVG.
* Use GROUP BY and HAVING in SQL.
* Compare SQL and PL/SQL approaches to solving a database problem.

## 5. Challenges Encountered

One challenge was understanding when to use normal SQL and when to use a PL/SQL block.

Another challenge was making sure that the variables had the correct data types and that SELECT INTO statements used the correct table columns.

I also had to pay attention to the conditions in the IF and CASE statements and make sure that the loops processed the records correctly.

Testing each section separately helped me identify errors and correct them before completing the final report.

## 6. Verification of Results

I verified the results by running the SQL queries and PL/SQL blocks in the Oracle environment.

I checked that the required records were retrieved, the calculations were performed, and the required messages were displayed.

For E2 and G1, I compared the Computer Science employee results from the PL/SQL WHILE loop with the SQL aggregate query to verify the results.

The screenshots in the PDF report show the outputs obtained during testing.

## 7. Conclusion

This assignment improved my practical understanding of PL/SQL fundamentals.

I gained experience using variables, `%TYPE`, `%ROWTYPE`, SELECT INTO, conditions, CASE statements, and different types of loops.

I also learned how SQL and PL/SQL can be used together to retrieve, process, calculate, and display information from a database.
