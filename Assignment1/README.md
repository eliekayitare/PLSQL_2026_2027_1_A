# SQL Assignment — Notes & Report

The SQL queries for this assignment are contained in `assignment.sql`.
They are organized in the same order as the tasks and labelled using
their task IDs (`--A1:`, `--A2:`, etc.).

**Environment:** Oracle SQL Developer  
**Tables:** `students`, `courses`, `enrollments`, `employees`, `departments`

---

## Section A — Filtering, Sorting & Expressions

### A1 — Students with GPA >= 3.5

- **Approach:** Used `WHERE` to filter the GPA and `ORDER BY` to display
  the highest GPA first.
- **What I observed:** 25 students were returned, with the results
  arranged from the highest GPA to the lowest.

### A2 — Computer Science courses worth 4 credits

- **Approach:** Used two conditions with `AND` to filter the department
  and number of credits.
- **What I observed:** Only Computer Science courses worth 4 credits
  were displayed.

### A3 — Academic standing using CASE

- **Approach:** Used a `CASE` expression to assign an academic standing
  based on each student's GPA.
- **What I observed:** Each student was given a corresponding standing.

### A4 — Students using @email.com

- **Approach:** Used `LIKE` to identify email addresses ending in
  `@email.com` and filtered by enrollment date.
- **What I observed:** The matching students were returned in enrollment
  date order.

---

## Section B — Aggregation

### B1 — Average salary per department

- **Approach:** Used `GROUP BY` and `AVG()` to calculate the average
  salary for each department.
- **What I observed:** Each department with employees appeared with its
  calculated average salary.

### B2 — Enrollment count per course

- **Approach:** Used a `LEFT JOIN` and `COUNT()` so that courses with no
  enrollments would still appear.
- **What I observed:** Courses without enrollments were displayed with
  a count of 0.

### B3 — Courses with more than 5 enrollments

- **Approach:** Used `GROUP BY` together with `HAVING COUNT(*) > 5`.
- **What I observed:** Only courses with more than five enrollments were
  returned.

### B4 — Average score per student

- **Approach:** Used `AVG()` to calculate the average score for each
  student.
- **What I observed:** Students with recorded scores were shown with
  their average score.

### B5 — Highest, lowest and average GPA

- **Approach:** Used `MAX()`, `MIN()` and `AVG()` on the GPA column.
- **What I observed:** One result row was produced containing the
  highest, lowest and average GPA.

---

## Section C — Joins

### C1 — Student, course and grade

- **Approach:** Used an `INNER JOIN` between students, enrollments and
  courses.
- **What I observed:** The result displayed the student name, course
  name and grade for each enrollment.

### C2 — Courses and department budget

- **Approach:** Used a `LEFT JOIN` beginning with the courses table.
- **What I observed:** All courses were retained, including courses
  without a matching department.

### C3 — Employee and manager

- **Approach:** Used a self-join on the employees table and `NVL()` for
  employees without managers.
- **What I observed:** Employees were displayed together with their
  manager, while top-level employees showed `No Manager`.

### C4 — Students without enrollments

- **Approach:** Used a `LEFT JOIN` followed by a `NULL` check to identify
  students without enrollments.
- **What I observed:** Students who had no enrollment records were
  returned.

### C5 — Department manager and employee count

- **Approach:** Used `LEFT JOIN` operations and `GROUP BY` to combine
  department, manager and employee information.
- **What I observed:** Each department was displayed together with its
  manager and number of employees.

---

## Section D — Subqueries

### D1 — Students enrolled in CS202

- **Approach:** Used nested subqueries to find the course and then the
  students enrolled in it.
- **What I observed:** The students enrolled in CS202 were returned.

### D2 — Courses above the overall average

- **Approach:** Compared each course's average score with the overall
  average using a subquery.
- **What I observed:** Only courses with an average above the overall
  average were displayed.

### D3 — Highest-paid employee per department

- **Approach:** Used a correlated subquery with `MAX(salary)`.
- **What I observed:** The highest-paid employee or employees in each
  department were returned.

### D4 — Courses with no enrollments

- **Approach:** Used `NOT IN` to find courses that do not appear in the
  enrollment records.
- **What I observed:** Courses that have never had an enrollment were
  displayed.

---

## Section E — DDL & DML

### E1 — Add advisor ID

- **Approach:** Added the `advisor_id` column and then created its foreign
  key constraint.
- **What I observed:** Both changes were successfully applied.

### E2 — 5% Engineering salary increase

- **Approach:** Used `UPDATE` to increase Engineering salaries by 5%.
- **What I observed:** Only employees belonging to Engineering were
  affected.

### E3 — Delete matching enrollments

- **Approach:** First used `SELECT` to preview the records, then used
  `DELETE` with the same condition.
- **What I observed:** The number of deleted rows matched the records
  identified during the preview.

### E4 — Honor roll view

- **Approach:** Created an `honor_roll` view containing students meeting
  the required GPA condition.
- **What I observed:** The view returned the expected high-GPA students.

---

## Section F — Bonus

### F1 — Rank students by GPA

- **Approach:** Used the `RANK()` window function with `PARTITION BY`
  enrollment date and ordered the GPA from highest to lowest.
- **What I observed:** 50 students were ranked within their respective
  enrollment-date groups.

---

## Conclusion

The assignment demonstrates the use of SQL filtering, sorting,
expressions, aggregation, joins, subqueries, DDL, DML and window
functions in Oracle SQL Developer.

The queries are available in `assignment.sql` and follow the same task
order used throughout this report.


