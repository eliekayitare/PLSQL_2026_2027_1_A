



## 1. Testing Process

I tested the SQL statements in Oracle SQL Developer.

For the SELECT statements, I executed each query separately and checked that:

- the query executed without an Oracle error;
- the requested columns were displayed;
- filtering conditions produced the intended records;
- sorting was applied where required;
- aggregate queries returned grouped results correctly;
- joins returned the required related records;
- subqueries produced results based on the database data.

For the data-changing statements, I checked the affected data carefully before applying the changes.

For E3, I first executed the equivalent SELECT statement to identify the enrollments with:

- `status = 'Active'`
- `grade = 'C'`
- `score < 73`

I then used the DELETE statement with the same conditions.

For E4, I created the `honor_roll` view and used a SELECT statement to check the students whose GPA was at least 3.7.

## 2. Sections Tested

### Section A
I tested A1–A4 for filtering, sorting, string concatenation, date filtering, and CASE expressions.

### Section B
I tested B1–B5 for `AVG`, `COUNT`, `MAX`, `MIN`, `GROUP BY`, `HAVING`, and rounding.

### Section C
I tested C1–C5 for inner joins, left joins, self-joins, missing-side filtering, and multiple joins.

### Section D
I tested D1–D4 for nested and correlated subqueries and `IN`/`NOT IN`.

### Section E
I tested the ALTER TABLE, UPDATE, DELETE, and CREATE VIEW statements.

### Section F
I tested the `RANK()` window function with `PARTITION BY enrollment_date`.

## 3. Important SQL Concepts Used

### WHERE
Used to filter rows before grouping.

### ORDER BY
Used to arrange results, including descending GPA and enrollment counts.

### GROUP BY
Used to create groups for aggregate calculations.

### HAVING
Used to filter grouped results, such as courses having more than five enrollments.

### JOIN
Used to combine related tables.

### LEFT JOIN
Used when rows from the left table must still appear even when no matching row exists.

### SELF JOIN
Used in C3 to match employees with other employee rows representing their managers.

### SUBQUERY
Used when the result of one query is needed by another query.

### CORRELATED SUBQUERY
Used when the inner query refers to a value from the current row of the outer query.

### CASE
Used to classify students according to GPA.

### WINDOW FUNCTION
`RANK()` was used to rank students within each enrollment-date cohort.

## 4. Data Modification Safety

The statements in Section E can change the database.

The UPDATE in E2 increases Engineering employee salaries by 5%.

The DELETE in E3 removes records matching the specified conditions. I therefore checked the SELECT result before executing the DELETE.

The E1 statement adds the `advisor_id` foreign-key column to `STUDENTS`.

