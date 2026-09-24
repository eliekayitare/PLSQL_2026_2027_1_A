# Assignment 1: Core SQL Mastery

- **Student ID:** 26591
- **Student Name:** RUTARO NGABONZIZA Didace
- **Database Schema:** STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS
- **Target Database:** Oracle Database (XEPDB1)
- **SQL Script:** `26591_rutaro_ngabonziza_didace_assignment1.sql`
- **Report:** `26591_rutaro_ngabonziza_didace_assignment1_report.pdf`

---

## How to Run the SQL Queries

### 1. Prerequisites

- Oracle Database (XE 21c or later) with the pluggable database **XEPDB1** running.
- A SQL client: **Oracle SQL Developer** or **SQL\*Plus** (both come free with Oracle).
- A database user that owns (or can query and modify) the five tables: `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES` and `DEPARTMENTS`.

> The script does **not** create the tables or insert data. Load the course schema and sample data first, otherwise every query will fail with `ORA-00942: table or view does not exist`.

### 2. Get the files

Switch to the branch `26591_rutaro_ngabonziza_didace_assignment1` and open the `Assignment1` folder:

```bash
git checkout 26591_rutaro_ngabonziza_didace_assignment1
cd Assignment1
```

### 3. Connect to the database

**SQL Developer**

1. Click **+ (New Connection)**.
2. Enter your username and password.
3. Set Hostname `localhost`, Port `1521`, and choose **Service name** `XEPDB1`.
4. Click **Test**, then **Connect**.

**SQL\*Plus**

```bash
sqlplus your_user/your_password@localhost:1521/XEPDB1
```

### 4. Check that the tables exist

```sql
SELECT table_name
FROM user_tables
WHERE table_name IN ('STUDENTS', 'COURSES', 'ENROLLMENTS', 'EMPLOYEES', 'DEPARTMENTS');
```

All five table names should appear in the result.

### 5. Run the script

**SQL Developer:** open `26591_rutaro_ngabonziza_didace_assignment1.sql` with **File > Open** and press **F5 (Run Script)** to run every query. To run a single query, put the cursor on it and press **Ctrl + Enter**. The results appear in the **Script Output** or **Query Result** tab.

**SQL\*Plus:** from the `Assignment1` folder, run:

```sql
@26591_rutaro_ngabonziza_didace_assignment1.sql
```

The queries run in order: Section A, B, C and D only read data. Section E changes the database. Section F reads data.

### 6. Section E warnings

- **E1** adds the `advisor_id` column. Running it a second time fails with `ORA-01430: column being added already exists in table`. That error is expected on a re-run.
- **E2** (`UPDATE`) and **E3** (`DELETE`) change data. The script has no explicit `COMMIT`. However, **E4 (`CREATE VIEW`) is DDL, and Oracle commits automatically before any DDL**. So when you run the whole script with F5 or `@`, the E2 and E3 changes become permanent.
- To test E2 and E3 without keeping the changes, run them one at a time with **Ctrl + Enter**, look at the result, and then undo them *before* running E4:

```sql
ROLLBACK;  -- undo the E2 salary raise and the E3 deletion
```

- Running E2 again raises the Engineering salaries by another 5%. Rerun the full script only on fresh data.

- To undo E1 and E4 and restore the original structure:

```sql
ALTER TABLE students DROP COLUMN advisor_id;
DROP VIEW honor_roll;
```

---

## SECTION A: Filtering, Sorting, and Expressions 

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

## SECTION B: Aggregation and Grouping 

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

## SECTION C: Joins 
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

## SECTION D: Subqueries 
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

## SECTION E: Data Definition & Manipulation 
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

## SECTION F: Bonus 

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

---

## Screenshot

<img width="1913" height="1077" alt="image" src="https://github.com/user-attachments/assets/16223055-671c-482e-b387-0ff3fbec036c" />
