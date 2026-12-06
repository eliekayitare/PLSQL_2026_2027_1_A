# Assignment 1 Testing Process — GAJU Belyse (28915)

### Section A: 
1. **A1**: Used `SELECT` with `WHERE gpa >= 3.5`. During testing, I temporarily added the `gpa` column and `ORDER BY gpa DESC` to confirm the descending order.
2. **A2**: Tested filtering on both `department = 'Computer Science'` and `credits = 4` simultaneously to confirm exact matches.
3. **A3**: Tested the `CASE` statement output across all rows. Added a `gpa` column during testing to confirm that `Honors`, `Good`, and `Probation` match the intended GPA ranges.
4. **A4**: Verified that emails match `%email.com` and enrollment dates are on or after `2024-01-01`. Sorting by enrollment date confirms chronological order.

### Section B: 
1. **B1**: Verified department groupings against the distinct departments in `employees`. Using `LEFT JOIN` preserved departments even if no employees were attached, yielding a NULL average salary for empty departments.
2. **B2**: Tested `LEFT JOIN` vs `INNER JOIN` to ensure courses without enrollments still appeared with a student count of zero.
3. **B3**: Added `HAVING COUNT(en.enrollment_id) > 5` to filter out courses with 5 or fewer enrolled students.
4. **B4**: Tested with and without the `HAVING` condition to check for NULL scores and verified that average calculations and rounding worked as expected.
5. **B5**: Used `LEFT JOIN` so that all students were included, even those with no enrollments. Verified `MIN`, `MAX`, and `ROUND(AVG(...), 1)` on sample records.

### Section C:
1. **C1**: Joined `enrollments`, `students`, and `courses`. Verified that total returned rows matched the number of records in the `enrollments` table.
2. **C2**: Verified that each course is listed alongside its department budget, using `LEFT JOIN` to handle missing department budget entries safely.
3. **C3**: Self-joined `employees` to pair employees with their manager. Concatenating two NULL values resulted in a space (`' '`), so I nested `NULLIF` inside `NVL` to reliably return `'No Manager'`.
4. **C4**: Filtered using `LEFT JOIN` and `WHERE en.enrollment_id IS NULL` to list only students who have zero enrollments.
5. **C5**: Joined `departments` with `employees` twice (once for managers, once for departmental employees) and verified employee counts per department.

### Section D: 
1. **D1**: Tested subqueries by comparing the output with an equivalent `JOIN` query to confirm identical results without hardcoding IDs.
2. **D2**: Compared course average scores against overall enrollment average using correlated subqueries.
3. **D3**: Verified that the inner query identifies the maximum salary per department and successfully selects matching employee records.
4. **D4**: Checked courses with no enrollments using `NOT IN`. Returns zero rows when all courses have active enrollments.

### Section E: 
1. **E1**: Verified schema change by checking table description and confirming the `advisor_id` foreign key constraint linking to `employees(employee_id)`.
2. **E2**: Tested salary update for Engineering department employees and verified a 5% increase in their records.
3. **E3**: Previewed records matching active status, grade 'C', and score < 73 using `SELECT` prior to executing the `DELETE`.
4. **E4**: Created `honor_roll` view and queried `SELECT * FROM honor_roll` to confirm correct view creation.

### Section F: 
1. **F1**: Verified window function `RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC)` to ensure rankings reset per enrollment date cohort and sort correctly by GPA.