# Assignment 1 - SQL Mastery

**Student:** ISHIMWE Melissa  
**ID:** 28478  
**Course:** INSY 8311 - Database Development with PL/SQL  
**Database:** XEPDB1, user: lecturer  

---

# SECTION A: Filtering, Sorting, and Expressions

### A1: Students with GPA of 3.5 or higher

**Query**

```sql
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;
```

**Testing Results**

The query returned 28 rows from the students table. The results were ordered from highest to lowest GPA. Emma Davis and Kate Thomas appeared at the top both with GPA of 3.9. Only students meeting the GPA condition were returned.

---

### A2: Courses in Computer Science department with 4 credits

**Query**

```sql
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science' AND credits = 4;
```

**Testing Results**

The query returned 4 rows: Database Management Systems, Data Structures, Algorithms, and Operating Systems. All had credits = 4 and belonged to Computer Science department.

---

### A3: Student standing using CASE

**Query**

```sql
SELECT first_name, last_name,
  CASE
    WHEN gpa >= 3.7 THEN 'Honors'
    WHEN gpa >= 3.0 THEN 'Good'
    ELSE 'Probation'
  END AS standing
FROM students;
```

**Testing Results**

All 50 rows from the students table were returned with a new column called standing. Students like Grace Wilson (3.7) showed Honors. Students like Noah Lee (3.0) showed Good. Students like Paul Thompson (2.7) showed Probation.

---

### A4: Students with email.com domain enrolled on or after 01-JAN-2024

**Query**

```sql
SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;
```

**Testing Results**

The query returned students who enrolled in January 2024 and September 2024 cohorts. All 50 students have the email.com domain so the filter was mainly on enrollment_date. Results were sorted by enrollment date ascending.

---

# SECTION B: Aggregation and Grouping

### B1: Average salary per department ordered by highest first

**Query**

```sql
SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;
```

**Testing Results**

6 rows were returned matching the 6 departments. Computer Science had the highest average salary. Psychology had the lowest. The AVG was rounded to 2 decimal places as required.

---

### B2: Enrollment count per course including courses with zero enrollments

**Query**

```sql
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;
```

**Testing Results**

All 15 courses appeared in the result because of the LEFT JOIN. Introduction to Programming had the most enrollments. Courses with no students showed a count of 0. Ordering was descending by count.

---

### B3: Courses with more than 5 enrollments using HAVING

**Query**

```sql
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5;
```

**Testing Results**

Only courses with more than 5 students were returned. Courses like English Composition and Linear Algebra were excluded because they had fewer enrollments.

---

### B4: Average score per student with at least one non-NULL score

**Query**

```sql
SELECT s.first_name, s.last_name,
  ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name;
```

**Testing Results**

Students who had only NULL scores were excluded from results. The average was rounded to 1 decimal place. The result showed each student's name and their average score across their enrolled courses.

---

### B5: Highest, lowest, and average GPA across all students

**Query**

```sql
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;
```

**Testing Results**

One row was returned with 3 columns. HIGHEST_GPA was 3.9, LOWEST_GPA was 2.7, and AVERAGE_GPA was 3.38.

---

# SECTION C: Joins

### C1: All enrollments with student full name, course name, and grade

**Query**

```sql
SELECT s.first_name || ' ' || s.last_name AS full_name,
       c.course_name,
       e.grade
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
JOIN courses c ON e.course_id = c.course_id;
```

**Testing Results**

The query returned all enrollment rows. Each row showed the student full name, the course they are enrolled in, and the grade they received. The inner join made sure only students with actual enrollments appeared.

---

### C2: Every course with its department budget

**Query**

```sql
SELECT c.course_name, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;
```

**Testing Results**

All 15 courses appeared. English Composition showed NULL for budget because the English department had no matching row in the departments table. The LEFT JOIN ensured no course was excluded.

---

### C3: Each employee with their manager name

**Query**

```sql
SELECT e.first_name || ' ' || e.last_name AS employee,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;
```

**Testing Results**

All 40 employees were returned. Employees at the top of the hierarchy like Amy Professor showed No Manager. The self join matched each employee's manager_id to the employee_id of another row in the same table.

---

### C4: Students with no enrollments at all

**Query**

```sql
SELECT s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;
```

**Testing Results**

No rows were returned which means all 50 students have at least one enrollment. The LEFT JOIN brought in all students then the WHERE clause filtered to only those with no matching enrollment row.

---

### C5: Each department with manager name and employee count

**Query**

```sql
SELECT d.department_name,
       e.first_name || ' ' || e.last_name AS manager,
       COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e ON d.manager_id = e.employee_id
LEFT JOIN employees emp ON d.department_name = emp.department
GROUP BY d.department_name, e.first_name, e.last_name;
```

**Testing Results**

6 rows were returned, one per department. Each row showed the department name, the manager's full name, and the total number of employees in that department.

---

# SECTION D: Subqueries

### D1: Students enrolled in PL/SQL Programming using a subquery

**Query**

```sql
SELECT first_name, last_name
FROM students
WHERE student_id IN (
  SELECT student_id FROM enrollments
  WHERE course_id = (
    SELECT course_id FROM courses WHERE course_code = 'CS202'
  )
);
```

**Testing Results**

The innermost query found the course_id for CS202. The middle query found all student_ids enrolled in it. The outer query returned their names. Several students were returned who were enrolled in PL/SQL Programming.

---

### D2: Courses with average score above the overall average

**Query**

```sql
SELECT course_name
FROM courses c
WHERE (
  SELECT AVG(score) FROM enrollments e WHERE e.course_id = c.course_id
) > (
  SELECT AVG(score) FROM enrollments
);
```

**Testing Results**

The correlated subquery ran once per course row. It compared each course average to the overall average. Courses that performed above average were returned.

---

### D3: Employee with highest salary in their own department

**Query**

```sql
SELECT first_name, last_name, department, salary
FROM employees e
WHERE salary = (
  SELECT MAX(salary) FROM employees m WHERE m.department = e.department
);
```

**Testing Results**

The correlated subquery found the max salary within each department. Employees whose salary matched that max were returned. Each department had at least one top earner in the results.

---

### D4: Courses that have never had an enrollment

**Query**

```sql
SELECT course_name
FROM courses
WHERE course_id NOT IN (
  SELECT course_id FROM enrollments
);
```

**Testing Results**

The subquery returned all course_ids that appear in the enrollments table. Courses whose id was NOT in that list were returned. These are courses that no student has ever enrolled in.

---

# SECTION E: Data Definition and Manipulation

### E1: Add advisor_id column to students table

**Query**

```sql
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);
```

**Testing Results**

The statement ran without error. The new column advisor_id appeared in the students table structure. It accepts NULL by default since no value was specified for existing rows.

---

### E2: Raise salary by 5% for Engineering department employees

**Query**

```sql
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';
```

**Testing Results**

Before running the UPDATE I did a SELECT to confirm which employees are in Engineering. After running it the salaries of those employees increased by 5%. For example an employee with salary 72000 became 75600.

---

### E3: Delete enrollments with status Active, grade C, and score below 73

**Query to confirm first**

```sql
SELECT * FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;
```

**Results of SELECT**

The SELECT returned rows that matched the condition. I verified the rows looked correct before deleting.

**Delete query**

```sql
DELETE FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;
```

**Testing Results**

The DELETE removed the same rows the SELECT had returned. When I ran the SELECT again after the DELETE, no rows came back confirming the data was removed.

---

### E4: Create honor_roll view

**Query**

```sql
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT * FROM honor_roll;
```

**Testing Results**

The view was created successfully. Running SELECT * FROM honor_roll returned 17 students with GPA 3.7 and above, ordered from highest to lowest GPA.

---

# SECTION F: Bonus

### F1: Rank students by GPA within their enrollment cohort

**Query**

```sql
SELECT first_name || ' ' || last_name AS full_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students;
```

**Testing Results**

All 50 students were returned with a rank column. Students who enrolled on the same date were grouped together by PARTITION BY. Within each group students were ranked from highest to lowest GPA. The student with the highest GPA in each cohort got rank 1.
