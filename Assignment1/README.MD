# INSY 8311 - SQL Mastery Assignment 1

**Student Name:** Eric Kayihura  
**Student ID:** 29719
**Branch Name:** 29719_eric_kayihura_assignment1  
**Environment:** Oracle Database 21c (XEPDB1) on Windows, Oracle SQL Developer  
**Schema:** lecturer  

## 1. Environment Verification
Before executing my queries, I verified the initial state of the database tables to ensure they matched the assignment baseline. I ran `SELECT COUNT(*)` on each table and confirmed:
* STUDENTS table contained exactly 50 rows.
* COURSES table contained exactly 15 rows.
* EMPLOYEES table contained exactly 40 rows.
* DEPARTMENTS table contained exactly 6 rows.
* ENROLLMENTS table contained approximately 90 rows.

## 2. Query Testing and Observations

### Section A: Filtering, Sorting, and Expressions
I ran standard `WHERE` filters and `CASE` expressions. To verify Task A3, I specifically looked at the output for students with GPAs on the boundaries (like 3.69 and 3.70). I observed that the `CASE` statement correctly assigned 'Honors' to 3.70 and 'Good' to 3.69 without mixing up the categories.

### Section B: Aggregation and Grouping
I used `GROUP BY` and aggregate functions. For Task B2, I used a `LEFT JOIN` instead of an `INNER JOIN` to ensure courses with no students were still counted. I confirmed in the result grid that empty courses showed a total enrollment count of 0 instead of disappearing from the results.

### Section C: Joins
I joined multiple tables using inner, outer, and self-joins. For Task C3, I checked the highest executive record that has a NULL manager_id. The query successfully displayed 'No Manager' for this record instead of leaving a blank cell, proving the `CASE` logic worked within the self-join.

### Section D: Subqueries
I used nested and correlated subqueries. In Task D4, I used a `NOT IN` subquery to find courses with no enrollments. I explicitly added `WHERE course_id IS NOT NULL` inside the subquery; I observed that doing this successfully filtered out the empty courses without SQL's three-valued logic breaking the outer query.

### Section E: Data Definition & Manipulation
* **DDL & DML (E1 & E2):** I altered the table structure to add the `advisor_id` foreign key. Afterwards, I ran an `UPDATE` on the Engineering department. I verified this by running a `SELECT` on the department's salaries before and after to confirm the 5% raise applied correctly.
* **Deletion Protocol (E3):** Before running the `DELETE` statement, I ran a `SELECT` query using the exact same `WHERE` clause (`status = 'Active' AND grade = 'C' AND score < 73`). The `SELECT` query isolated the exact target rows. When I executed the `DELETE`, the system confirmed that the exact same number of rows were removed.

### Section F: Bonus
I used the `DENSE_RANK()` window function partitioned by `enrollment_date`. I observed the ranking numbers resetting back to 1 every time the query reached a new enrollment date cohort, while keeping all individual student data uncollapsed.

## 3. Git Workflow
* I cloned the class repository directly to my local machine.
* I created and worked entirely on my dedicated feature branch.
* I committed my work incrementally as I completed the sections.
* I pushed the branch directly to the remote repository without merging into `main` or opening a pull request.