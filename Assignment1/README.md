# Assignment 1: Core SQL Mastery

- **Student ID:** 26591
- **Student Name:** RUTARO NGABONZIZA Didace
- **Database Schema:** STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS
- **Target Database:** Oracle Database (XEPDB1)
- **SQL Script:** `26591_rutaro_ngabonziza_didace_assignment1.sql`

---

## SECTION A: Filtering, Sorting, and Expressions (15 pts)

### A1: Students with GPA of 3.5 or higher

**Query**

```sql
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;
```

**Explanation**

Filters students whose GPA is at least 3.5 and sorts the result by GPA in descending order, so the top performers appear first.

### A2: Computer Science courses with 4 credits

**Query**

```sql
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;
```

**Explanation**

Returns the course name, course code, and instructor for every course that belongs to the Computer Science department and carries exactly 4 credits.

### A3: Student standing categories using CASE

**Query**

```sql
SELECT
    first_name || ' ' || last_name AS full_name,
    gpa,
    CASE
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 AND gpa <= 3.69 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM students;
```

**Explanation**

Builds a derived column called `standing` using a CASE expression: GPA 3.7+ maps to `Honors`, GPA between 3.0 and 3.69 maps to `Good`, and anything below maps to `Probation`.

### A4: Students with email.com domain enrolled in 2024

**Query**

```sql
SELECT
    first_name || ' ' || last_name AS full_name,
    enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= TO_DATE('2024-01-01', 'YYYY-MM-DD')
ORDER BY enrollment_date ASC;
```

**Explanation**

Uses the `LIKE` pattern to keep only emails ending in `@email.com` and a date comparison to keep students enrolled on or after 1-Jan-2024, ordered by enrollment date.

---

## SECTION B: Aggregation and Grouping (20 pts)

### B1: Average salary per department

**Query**

```sql
SELECT
    d.department_name,
    ROUND(AVG(e.salary), 2) AS avg_salary
FROM departments d
JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name
ORDER BY avg_salary DESC;
```

**Explanation**

Joins DEPARTMENTS with EMPLOYEES, groups by department, and calculates the average salary rounded to two decimals, ordered from highest to lowest.

### B2: Total enrollment count per course (including zero enrollments)

**Query**

```sql
SELECT
    c.course_name,
    COUNT(e.enrollment_id) AS total_enrolled
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY total_enrolled DESC;
```

**Explanation**

A LEFT JOIN guarantees that courses with no enrollments still appear with a count of 0 instead of being dropped from the result.

### B3: Courses with more than 5 enrollments

**Query**

```sql
SELECT
    c.course_name,
    COUNT(e.enrollment_id) AS total_enrolled
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;
```

**Explanation**

Uses HAVING to filter grouped results, returning only courses whose total enrollment count is greater than 5.

### B4: Average score per student for non-null scores

**Query**

```sql
SELECT
    s.first_name || ' ' || s.last_name AS full_name,
    ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;
```

**Explanation**

Excludes NULL scores before aggregating, then computes each student's average enrollment score rounded to one decimal place.

### B5: Highest, lowest, and average GPA

**Query**

```sql
SELECT
    MAX(gpa) AS highest_gpa,
    MIN(gpa) AS lowest_gpa,
    ROUND(AVG(gpa), 2) AS average_gpa
FROM students;
```

**Explanation**

Applies MAX, MIN, and AVG aggregate functions in a single query to summarize GPA distribution across all students.

---

## SECTION C: Joins (25 pts)

### C1: Students, courses, and grades with INNER JOIN

**Query**

```sql
SELECT
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_name,
    e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;
```

**Explanation**

Connects ENROLLMENTS to STUDENTS and COURSES so each enrollment row shows the student's full name, course, and grade.

### C2: Courses with department budget (LEFT JOIN)

**Query**

```sql
SELECT
    c.course_name,
    c.course_code,
    c.department,
    d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;
```

**Explanation**

Keeps every course even when no department budget matches; budget shows NULL for such rows.

### C3: Employees with their manager (SELF JOIN)

**Query**

```sql
SELECT
    e.first_name || ' ' || e.last_name AS employee_name,
    NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;
```

**Explanation**

A self join pairs each employee with their manager. NVL substitutes the text `No Manager` when an employee has no manager.

### C4: Students with no enrollments

**Query**

```sql
SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    s.email
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;
```

**Explanation**

A LEFT JOIN plus a NULL filter on `enrollment_id` exposes students who are not enrolled in any course, without using a subquery.

### C5: Department overview with manager and employee count

**Query**

```sql
SELECT
    d.department_name,
    NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
    COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_id, d.department_name, m.first_name, m.last_name;
```

**Explanation**

Joins DEPARTMENTS twice: once to resolve the manager and once to count all employees per department.

---

## SECTION D: Subqueries (20 pts)

### D1: Students enrolled in PL/SQL Programming (CS202)

**Query**

```sql
SELECT first_name || ' ' || last_name AS full_name
FROM students
WHERE student_id IN (
    SELECT student_id
    FROM enrollments
    WHERE course_id IN (
        SELECT course_id
        FROM courses
        WHERE course_code = 'CS202'
    )
);
```

**Explanation**

Uses nested IN subqueries to reach students through ENROLLMENTS -> COURSES, resolving the CS202 course indirectly.

### D2: Courses above the overall average score

**Query**

```sql
SELECT c.course_id, c.course_name
FROM courses c
WHERE (
    SELECT AVG(score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);
```

**Explanation**

A correlated subquery computes each course's average score and compares it to the global average from all enrollments.

### D3: Highest paid employee(s) per department

**Query**

```sql
SELECT e.employee_id, e.first_name || ' ' || e.last_name AS full_name, e.department, e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(salary)
    FROM employees emp
    WHERE emp.department = e.department
);
```

**Explanation**

A correlated subquery matches each employee's salary against the maximum salary inside their own department.

### D4: Courses with zero enrollments

**Query**

```sql
SELECT course_code, course_name
FROM courses
WHERE course_id NOT IN (
    SELECT DISTINCT course_id
    FROM enrollments
    WHERE course_id IS NOT NULL
);
```

**Explanation**

Selects courses whose IDs never appear in the enrollments table; filtering NULL course IDs avoids unexpected `NOT IN` behavior.

---

## SECTION E: Data Definition & Manipulation (15 pts)

### E1: Add advisor_id column referencing EMPLOYEES

**Query**

```sql
ALTER TABLE students
ADD advisor_id NUMBER CONSTRAINT fk_students_advisor REFERENCES employees(employee_id);
```

**Explanation**

Adds a nullable `advisor_id` column to STUDENTS with a foreign key constraint pointing at `employees.employee_id`.

### E2: 5% salary increase for Engineering

**Query**

```sql
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';
```

**Explanation**

Raises every Engineering employee's salary by 5 percent.

### E3: Delete low-scoring active 'C' enrollments

**Verification query**

```sql
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
```

**Execution**

```sql
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
```

**Explanation**

Previewed the matching rows first, then deleted enrollments that are active, graded `C`, and scored below 73.

### E4: Honor roll view

**Query**

```sql
CREATE OR REPLACE VIEW honor_roll AS
SELECT
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7;

SELECT * FROM honor_roll ORDER BY gpa DESC;
```

**Explanation**

Creates a reusable view exposing students with GPA 3.7 or higher, then verifies it with a select that keeps the sort. Oracle does not allow an ORDER BY inside a view definition, so the ordering is applied to the verification query instead.

---

## SECTION F: Bonus (5 pts Extra Credit)

### F1: Rank students by GPA within enrollment cohort

**Query**

```sql
SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students
ORDER BY enrollment_date, cohort_rank;
```

**Explanation**

Uses DENSE_RANK with a window function, partitioning students by enrollment date so each cohort gets its own 1-based GPA ranking without gaps.
<img width="1913" height="1077" alt="image" src="https://github.com/user-attachments/assets/16223055-671c-482e-b387-0ff3fbec036c" />
