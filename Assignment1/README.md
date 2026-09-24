# Assignment 1 - PL/SQL

This is my Assignment 1 for PL/SQL. I wrote and tested the queries using the class schema in Oracle SQL Developer.

## Files

* `29185_irakoze_nicole_promesse_assignment1.sql` - SQL queries
* `29185_irakoze_nicole_promesse_assignment1.pdf` - report
* `README.md` - this file

## Section A - Filtering, Sorting, and Expressions

### A1 - Students with GPA 3.5 or higher

This query displays students whose GPA is 3.5 or higher, with the highest GPA first.

```sql
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;
```

### A2 - 4-credit Computer Science courses

This query shows Computer Science courses that have 4 credits.

```sql
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;
```

### A3 - GPA standing

This query uses CASE to give students a GPA standing.

```sql
SELECT first_name,
       last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;
```

### A4 - Students with email.com addresses

This query finds students with an `email.com` address who enrolled from January 1, 2024.

```sql
SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;
```

## Section B - Aggregation and Grouping

### B1 - Average salary by department

This query calculates the average salary for each department.

```sql
SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;
```

### B2 - Number of students in each course

This query counts the students enrolled in each course, including courses with no students.

```sql
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;
```

### B3 - Courses with more than 5 enrollments

This query shows courses that have more than 5 enrollments.

```sql
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.student_id) > 5;
```

### B4 - Average score for each student

This query calculates the average score for students who have scores.

```sql
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
GROUP BY s.first_name, s.last_name
HAVING COUNT(e.score) > 0;
```

### B5 - Highest, lowest, and average GPA

This query gives the highest, lowest, and average GPA in one result.

```sql
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       AVG(gpa) AS average_gpa
FROM students;
```

## Section C - Joins

### C1 - Student, course, and grade

This query joins the students, courses, and enrollments tables to show the student, course, and grade.

```sql
SELECT s.first_name || ' ' || s.last_name AS full_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id;
```

### C2 - Course and department budget

This query shows each course and the budget of its department.

```sql
SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;
```

### C3 - Employee and manager

This query shows each employee and their manager.

```sql
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;
```

### C4 - Students with no enrollments

This query finds students who are not enrolled in any course.

```sql
SELECT s.first_name || ' ' || s.last_name AS full_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;
```

### C5 - Department manager and employee count

This query shows the department, its manager, and the number of employees.

```sql
SELECT d.department_name,
       e.first_name || ' ' || e.last_name AS manager_name,
       COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e
    ON d.manager_id = e.employee_id
LEFT JOIN employees emp
    ON d.department_name = emp.department
GROUP BY d.department_name,
         e.first_name,
         e.last_name;
```

## Section D - Subqueries

### D1 - Students enrolled in CS202

This query uses a subquery to find students enrolled in CS202.

```sql
SELECT first_name || ' ' || last_name AS full_name
FROM students
WHERE student_id IN (
    SELECT student_id
    FROM enrollments
    WHERE course_id = 'CS202'
);
```

### D2 - Courses above the overall average score

This query finds courses whose average score is higher than the overall average score.

```sql
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);
```

### D3 - Highest paid employee in each department

This query finds the highest paid employee in each department.

```sql
SELECT first_name || ' ' || last_name AS full_name,
       salary,
       department
FROM employees e
WHERE salary = (
    SELECT MAX(salary)
    FROM employees
    WHERE department = e.department
);
```

### D4 - Courses with no enrollments

This query finds courses that have no enrollments.

```sql
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);
```

## Section E - Data Definition and Manipulation

### E1 - Add advisor to students

This adds an advisor ID to the students table and connects it to employees.

```sql
ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_student_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);
```

### E2 - 5% raise for Engineering

This query gives Engineering employees a 5% salary increase.

```sql
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';
```

### E3 - Delete low-score C enrollments

I first checked the records and then deleted the active enrollments with a C grade and a score below 73.

```sql
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
```

### E4 - Honor roll view

This creates a view for students with a GPA of 3.7 or higher.

```sql
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT *
FROM honor_roll;
```

## Section F - Bonus

### F1 - Rank students by GPA

This query ranks students by GPA within their enrollment date.

```sql
SELECT first_name || ' ' || last_name AS full_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS cohort_rank
FROM students
ORDER BY enrollment_date, cohort_rank;
```

I used `RANK()` so students with the same GPA get the same rank.

## Output Screenshots

I included some screenshots of the queries and their results from Oracle SQL Developer.

### A1

![A1 output](screenshots/a1_output.png)

### B1

![B1 output](screenshots/b1_output.png)

### C1

![C1 output](screenshots/c1_output.png)

### D1

![D1 output](screenshots/d1_output.png)

## How to Run

1. Open **Oracle SQL Developer**.
2. Connect to the class Oracle database using the provided class schema(lecture.sql).
3. Open `29185_irakoze_nicole_promesse_assignment1.sql`.
4. Make sure the SQL file is connected to the correct schema.
5. Run the queries in SQL Developer, preferably from Section A through Section F.
6. Check the results displayed in the Results panel after running each query.
7. For the statements in Section E, review the query before running because they modify the database.
8. Save the results or screenshots needed for the assignment report.

The SQL file contains the queries, and the PDF contains the report and selected output screenshots.