# INSY 8311 – Database Development with PL/SQL
## Assignment 2 – PL/SQL Fundamentals
**Student Name:** Irakoze Nicole Promesse
**Student ID:** 29185

## 1. Overview

This assignment helped me practice the basic concepts of PL/SQL using the same database schema from the previous assignment. The main focus was on anonymous blocks, variables, `%TYPE`, `%ROWTYPE`, conditional statements, `CASE`, loops, cursors, and combining different PL/SQL concepts in one program.

I also used SQL queries to compare some of my PL/SQL results with normal SQL results.

Before running the PL/SQL blocks, I used:

```sql
SET SERVEROUTPUT ON;
```

This allowed me to see the output produced by `DBMS_OUTPUT.PUT_LINE`.

## 2. My Approach

I worked through the assignment section by section instead of writing everything at once.

For Section A, I first used normal SQL to summarize the departments and compare employees, salaries, and courses.

For Sections B and C, I practiced declaring variables, retrieving values from tables, and using `IF` conditions.

For Section D, I used both simple and searched `CASE` statements.

For Section E, I practiced the three different loop types required in the assignment:

* Basic `LOOP`
* `WHILE` loop
* Numeric `FOR` loop

For the `WHILE` loop, I used a cursor with `BULK COLLECT` to first load the Computer Science employees into a collection and then process them with the `WHILE` loop.

For Section F, I combined several concepts into one employee report. Finally, in Section G, I used a normal SQL query to cross-check the Computer Science employee statistics from Section E.


## 3. Section A – SQL Recap

Section A was mainly a review of SQL.

### A1(a)

I created a department summary showing:

* Department name
* Location
* Number of employees
* Total salary
* Average salary
* Number of courses

I used a `LEFT JOIN` for the employees so that departments without employees could still appear in the result.

For the course count, I used a correlated subquery. This helped avoid multiplying employee rows when courses were also involved in the query.

I also used `NVL` so that departments with no employees would show `0` instead of `NULL` for salary-related values.

### A1(b)

I used `GROUP BY` and `HAVING` to find departments where the total employee salary was greater than the department budget.

This section also helped me understand why joining employees and courses directly in the same grouped query can produce incorrect totals because the rows can be multiplied.

## 4. Section B – Variables and Row Types

Section B focused on declaring variables and retrieving information from the database.

### B1 – Variables

I declared variables for a course name, number of credits, date, and Boolean value.

The Boolean variable was used to determine whether the course was considered a heavy course based on its number of credits.

Since Oracle Boolean values cannot be printed directly using `DBMS_OUTPUT.PUT_LINE`, I converted the result to text before displaying it.

### B2 – `%TYPE` and `SELECT INTO`

I used `%TYPE` to declare variables based on the columns of the `COURSES` table.

I then used `SELECT INTO` to retrieve the information for course 110.

This showed me how `%TYPE` can make variables match the database column types without manually specifying every datatype.

### B3 – `%ROWTYPE`

For this part, I used `employees%ROWTYPE` to store the complete row for employee 22.

I then displayed information such as the employee's name, department, salary, hire year, and complete years of service.

## 5. Section C – Conditional Statements

Section C focused on using `IF`, `ELSIF`, and `ELSE`.

### C1 – Commission Checker

I checked whether an employee had a commission and handled the possible `NULL` values.

I also calculated the employee's potential total earnings using the salary and commission.

### C2 – Course Availability

I checked the number of students enrolled in course 103 and compared it with the maximum number of students allowed.

The program displays a different message depending on whether the course has enough space, is almost full, or is already full.

### C3 – Student Age and Enrollment Year

I calculated the age of student 1020 using the date of birth.

I also checked the student's enrollment year using conditional statements.

## 6. Section D – CASE Statements

Section D helped me practice both simple and searched `CASE` statements.

### D1 – Grade Classification

I used a searched `CASE` statement to determine the grade based on the enrollment score.

I also considered the possibility of a `NULL` score.

### D2 – Department Information

I used a simple `CASE` statement to assign a building code based on the department ID.

I also used a searched `CASE` statement to compare the department budget and classify its budget status.

### D3 – Employee Job Rank

I used a searched `CASE` statement to classify an employee's job title into a rank.

I then used an `IF` condition to determine whether the employee was eligible for promotion.

## 7. Section E – Loops

This section was one of the most useful parts for me because it gave me practical experience with different loop types.

### E1 – Basic LOOP

I started from course 101 and continued processing courses until the total number of credits reached at least 15.

I used:

```sql
LOOP
```

and:

```sql
EXIT WHEN
```

to control when the loop should stop.

### E2 – WHILE LOOP

For this part, I processed employees from the Computer Science department.

I used a cursor with `BULK COLLECT` to load the employee records into a collection. I then used a `WHILE` loop to process the collection one employee at a time.

During the loop, I calculated:

* Number of employees
* Total salary
* Average salary
* Highest salary
* Lowest salary
* Highest-paid employee

This helped me understand that a `WHILE` loop can be used together with a collection to process multiple database records.

### E3 – Numeric FOR LOOP

I used a numeric `FOR` loop to process student IDs from 1001 through 1010.

For each student, I counted the enrollments and used `CASE` statements to classify performance and course load.

At the end, I also counted how many students belonged to each category.

## 8. Section F – Combined Challenge

In Section F, I combined several PL/SQL concepts into one program using employee 5.

I used:

* `%ROWTYPE`
* `MONTHS_BETWEEN`
* `IF`
* `CASE`
* `FOR` loop
* `DBMS_OUTPUT`

First, I retrieved the employee information and calculated the employee's years of service.

I then used an `IF` statement to determine the employee's service status.

For the salary classification, I created five pay grades based on salary ranges. I also checked whether the employee qualified for a salary increase based on years of service and current salary.

Finally, I used a `FOR` loop to produce a department summary and then displayed the employee report.

## 9. Section G – SQL Cross-check

In Section G, I used a normal SQL query to calculate the Computer Science employee statistics again.

The query calculated values such as:

* Number of employees
* Total salary
* Average salary
* Highest salary
* Lowest salary
* Number of employees in the salary categories

I used this query to compare the results with the values produced in Section E2.

The purpose was to make sure that the PL/SQL calculations were giving the same results as the equivalent SQL calculations.


## 10. Testing Process

I ran the SQL blocks separately so that I could check the output of each section.

I made sure that `SERVEROUTPUT` was enabled before running the PL/SQL blocks.

For each block, I checked that:

1. The block compiled successfully.
2. The expected output was displayed.
3. The values came from the database rather than being unnecessarily hardcoded.
4. The loop stopped at the correct condition.
5. The calculations matched the database values.

I also checked the results from Section E2 against the SQL query in Section G.

For Section A, I used the department summary to help cross-check the salary statistics for the Computer Science department.

---

## 11. Challenges I Faced

One challenge was understanding the difference between the different loop types.

The basic `LOOP` continues until an `EXIT WHEN` condition is reached, while a `WHILE` loop continues as long as its condition is true. The numeric `FOR` loop was easier to follow because the starting and ending numbers are already defined.

Another challenge was understanding `%TYPE` and `%ROWTYPE. I learned that `%TYPE`is useful when I only need a variable based on one table column, while`%ROWTYPE` is useful when I need to work with a complete table row.

Handling `NULL` values was also important, especially when working with commissions and salary calculations.


## 12. Lessons Learned

From this assignment, I learned how PL/SQL can combine SQL statements with programming logic.

The main things I learned were:

* How to declare and initialize PL/SQL variables.
* How to use `%TYPE` and `%ROWTYPE`.
* How to use `SELECT INTO`.
* How to use `IF`, `ELSIF`, and `ELSE`.
* How to use simple and searched `CASE`.
* How to use basic, `WHILE`, and numeric `FOR` loops.
* How to use cursors and collections.
* How to calculate values inside PL/SQL blocks.
* How to display results using `DBMS_OUTPUT.PUT_LINE`.
* How to compare PL/SQL results with normal SQL results.

The loop section was especially useful because I could see how the same database data can be processed step by step using programming logic.

## 13. Final Check

Before completing the assignment, I checked that the SQL file contained all required sections from A to G and that each PL/SQL block had comments explaining what it was doing.

I also made sure that the output could be displayed using `DBMS_OUTPUT` and that the SQL cross-check in Section G could be compared with the PL/SQL results from Section E2.

The final Assignment 2 folder contains:

Assignment2/
│
├── Assignment2.sql
├── README.md
└── Assignment2_Report.pdf

This assignment gave me more practical understanding of PL/SQL, especially variables, conditions, `CASE` statements, loops, cursors, and working with database records.
