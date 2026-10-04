
# SQL Assignment 1: Filtering, Aggregation, Joins, Subqueries, DDL/DML and Window Functions

**Student:** Cyubahiro Ivan  
**Student ID:** 28314


## 1. Tasks

### Section A: Filtering, Sorting and Expressions

- **A1:** Select students with a GPA of 3.5 or higher, ordered from highest to lowest.
- **A2:** Retrieve Computer Science courses worth 4 credits.
- **A3:** Determine academic standing (Honors, Good or Probation) using `CASE`.
- **A4:** Find students with an `@email.com` address who enrolled in 2024 or later.

### Section B: Aggregation

- **B1:** Calculate the average salary per department.
- **B2:** Count enrollments per course, including courses with zero enrollments.
- **B3:** Find courses with more than 5 enrollments.
- **B4:** Calculate the average score per student.
- **B5:** Find the highest, lowest and average GPA.

### Section C: Joins

- **C1:** Retrieve student names, course names and grades using a three-table join.
- **C2:** Retrieve every course with its department's budget.
- **C3:** Display employees and their managers using a self-join.
- **C4:** Find students with no enrollments.
- **C5:** Display each department, its manager and its employee count.

### Section D: Subqueries

- **D1:** Find students enrolled in CS202.
- **D2:** Find courses whose average score is above the overall average, using the subquery logic in the SQL file.
- **D3:** Find the highest-paid employee or employees in each department.
- **D4:** Find courses with no enrollments.

### Section E: DDL and DML

- **E1:** Add an `advisor_id` column to the students table with a foreign key referencing employees.
- **E2:** Give Engineering employees a 5% salary increase.
- **E3:** Preview and then delete matching enrollment records.
- **E4:** Create the `honor_roll` view.

### Section F: Bonus

- **F1:** Rank students by GPA within their enrollment-date cohort using `RANK()` and `PARTITION BY`.

## 2. How to Run

1. Connect to the Oracle database containing the required tables: `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES` and `DEPARTMENTS`.
2. Open `28314_Cyubahiro_Ivan_assignment1.sql` in Oracle SQL Developer or SQL*Plus.
3. Execute the queries individually and in the order provided in the file.
4. Review the results against the explanations and screenshots in the PDF report.
5. Pay particular attention to Section E, which modifies the database structure and data through `ALTER TABLE`, `UPDATE`, `DELETE` and `CREATE VIEW`.

**Important:** Run the assignment against the intended database and understand the effects of the data-changing statements before executing them. The results may differ if the database contains different data.

## 3. Explanation of the structure:

- Each task has its own SQL query, labelled with its task ID and accompanied by a short comment explaining the technique used.
- Only the required columns are selected, and table aliases are used in multi-table queries to improve readability.

### Section A: 

- Used `WHERE` to filter rows and `ORDER BY ... DESC` to sort results from highest to lowest.
- Used `CASE` to determine academic standing directly in the query output.
- Used an explicit date format when converting date strings with `TO_DATE` to avoid depending on the session's default date format.

### Section B: 

- Used `GROUP BY` with aggregate functions such as `AVG`, `COUNT`, `MAX` and `MIN`.
- Used `HAVING` to filter groups based on aggregate conditions because `WHERE` filters rows before grouping.
- Used a `LEFT JOIN` and `COUNT(e.enrollment_id)` in B2 so that courses without enrollments display a count of zero.
- Used `HAVING COUNT(e.score) > 0` in B4 to exclude students who have no non-NULL scores.

### Section C: 

- Used an `INNER JOIN` in C1 to retrieve matching student, course and enrollment records.
- Used `LEFT JOIN` where rows needed to be preserved even when a related record was missing.
- Used `NVL` in C3 to display `'No Manager'` when an employee has no manager.
- Used the anti-join pattern (`LEFT JOIN ... WHERE right_key IS NULL`) in C4 to find students without enrollments.
- Used separate joins to the employees table in C5 for the department manager and employee count.

### Section D: 

- Used nested subqueries to filter records based on the results of another query.
- Used the subquery logic defined in the SQL file to compare course averages with the overall average in D2.
- Used a correlated subquery in D3 to compare employee salaries with the highest salary in the same department.
- Used a subquery in D4 to identify courses without enrollments.

### Section E: 

- Added the advisor column and foreign key constraint in separate `ALTER TABLE` statements.
- Included a `WHERE` clause in the salary update to restrict the raise to the intended employees.
- Ran a `SELECT` statement with the same filtering condition before the deletion to inspect the affected records.
- Created the view using `CREATE OR REPLACE VIEW` and queried it afterward to verify the result.

### Section F: 

- Used `RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC)` to rank students independently within each enrollment-date cohort.





## 4. Challenges Faced

- Understanding why `COUNT(*)` and `COUNT(column)` produce different results when counting enrollments for courses with no matching records.
- Choosing the appropriate join type in Section C, especially in C5, where the manager and employee count require separate joins to the employees table.
- Understanding correlated and uncorrelated subqueries and ensuring that references to outer-query columns use the correct aliases.
- Handling GPA ranges in A3. The range `BETWEEN 3.0 AND 3.69` assumes GPAs are stored with one decimal place. A value such as 3.695 could fall outside the intended categories, so continuous thresholds such as `WHEN gpa >= 3.0` may be more reliable.