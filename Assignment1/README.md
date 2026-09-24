# How I operated on assignment with sql commands what results looked like

This document provides a summary of the operations performed during **Assignment 1: SQL Mastery**, outlining the implementation methodology, execution workflow, and expected query results across all assignment sections.

---

## Overview & Database Setup

All operations were executed against the Oracle Database instance (`XEPDB1`) using the standard dataset schema consisting of five core tables:
* **`STUDENTS`**: Contains student details, GPA, and enrollment date.
* **`COURSES`**: Contains course details, department names, credits, and instructor information.
* **`ENROLLMENTS`**: Tracks student course enrollments, grades, and numeric scores.
* **`EMPLOYEES`**: Stores employee names, department affiliations, salaries, and manager relationships.
* **`DEPARTMENTS`**: Tracks department names, budgets, and assigned department managers.

---

## Section A: Filtering, Sorting, and Expressions

### A1. Top Performing Students (GPA ≥ 3.5)
* **SQL Operations**: Applied a `WHERE` clause to filter `gpa >= 3.5` and sorted results in descending order using `ORDER BY gpa DESC`.
* **Expected Result**: A table listing `first_name`, `last_name`, and `email` for high-performing students, starting from the highest GPA down to 3.5.

### A2. 4-Credit Computer Science Courses
* **SQL Operations**: Combined filtering criteria with `WHERE department = 'Computer Science' AND credits = 4`.
* **Expected Result**: Specific columns (`course_name`, `course_code`, `instructor`) showing only 4-credit courses under the Computer Science department.

### A3. Academic Standing Classification
* **SQL Operations**: Evaluated student GPAs using conditional logic (`CASE WHEN gpa >= 3.7 THEN 'Honors' ... END AS standing`).
* **Expected Result**: Full list of students alongside a calculated `standing` column displaying `'Honors'`, `'Good'`, or `'Probation'`.

### A4. Email Domain & Date Filtering
* **SQL Operations**: Pattern matched the domain with `LIKE '%@email.com'` and filtered date criteria using `enrollment_date >= DATE '2024-01-01'`.
* **Expected Result**: Student names and enrollment dates for matching email domain holders enrolled on or after January 1, 2024.

---

## Section B: Aggregation and Grouping

### B1. Department Average Salary
* **SQL Operations**: Used `AVG(salary)` grouped by `department` with `ROUND(..., 2)` and ordered by average salary descending.
* **Expected Result**: Each department paired with its average employee salary rounded to 2 decimal places.

### B2. Course Enrollment Counts
* **SQL Operations**: Utilized a `LEFT JOIN` between `COURSES` and `ENROLLMENTS` with `COUNT(e.student_id)` to retain courses with zero enrollments.
* **Expected Result**: A list of all course names alongside their respective total enrollment count.

### B3. Courses with High Enrollment
* **SQL Operations**: Aggregated enrollment totals per course and filtered grouped records using `HAVING COUNT(e.student_id) > 5`.
* **Expected Result**: Only course names and counts for courses exceeding 5 enrolled students.

### B4. Student Average Scores
* **SQL Operations**: Joined `STUDENTS` and `ENROLLMENTS`, computed `ROUND(AVG(e.score), 1)`, and ensured non-NULL scores using `HAVING COUNT(e.score) > 0`.
* **Expected Result**: Student full names with their overall average enrollment score rounded to 1 decimal place.

### B5. Global GPA Metrics
* **SQL Operations**: Computed summary stats across all students using `MAX(gpa)`, `MIN(gpa)`, and `ROUND(AVG(gpa), 2)` in a single query.
* **Expected Result**: A single-row summary table showing `HIGHEST_GPA`, `LOWEST_GPA`, and `AVERAGE_GPA`.

---

## Section C: Joins

### C1. Complete Enrollment Roster
* **SQL Operations**: Performed `INNER JOIN` operations linking `STUDENTS`, `ENROLLMENTS`, and `COURSES` on foreign keys.
* **Expected Result**: Rows showing student full name, course name, and assigned letter grade.

### C2. Department Budgets per Course
* **SQL Operations**: Joined `COURSES` with `DEPARTMENTS` using a `LEFT JOIN` on department name.
* **Expected Result**: All courses listed alongside their corresponding department budgets, including courses without matching budget entries.

### C3. Employee Manager Relationships
* **SQL Operations**: Performed a self-join on `EMPLOYEES` (`e.manager_id = m.employee_id`) wrapped with `COALESCE` to display `'No Manager'` for unassigned entries.
* **Expected Result**: Employee names matched with their manager's full name or `'No Manager'`.

### C4. Unenrolled Students
* **SQL Operations**: Joined `STUDENTS` with `ENROLLMENTS` via `LEFT JOIN` and isolated missing records using `WHERE e.student_id IS NULL`.
* **Expected Result**: First and last names of students who have not enrolled in any course.

### C5. Department Summary Report
* **SQL Operations**: Linked `DEPARTMENTS` to `EMPLOYEES` for manager retrieval and aggregated employee count via a secondary `LEFT JOIN` grouped by department.
* **Expected Result**: Department name, manager name, and total headcount per department.

---

## Section D: Subqueries

### D1. PL/SQL Course Students
* **SQL Operations**: Used nested subqueries to look up `course_id` for code `'CS202'` and matched `student_id` in `ENROLLMENTS` using `IN`.
* **Expected Result**: Names of students enrolled specifically in "PL/SQL Programming".

### D2. Above-Average Scoring Courses
* **SQL Operations**: Implemented a correlated subquery to calculate per-course average score and compared it to global average score across all enrollments.
* **Expected Result**: Course names whose average student score exceeds the overall database average score.

### D3. Highest Departmental Earners
* **SQL Operations**: Selected employees whose salary matches a correlated subquery finding `MAX(salary)` for their specific department.
* **Expected Result**: Employee details showing top earner(s) per department.

### D4. Courses without Enrollments
* **SQL Operations**: Used `WHERE course_id NOT IN (SELECT course_id FROM enrollments)`.
* **Expected Result**: Names of courses that currently have zero student registrations.

---

## Section E: Data Definition & Manipulation

### E1. Table Alteration & Foreign Key
* **SQL Operations**: Executed `ALTER TABLE students ADD advisor_id NUMBER;` followed by `ALTER TABLE students ADD CONSTRAINT fk_students_advisor FOREIGN KEY (advisor_id) REFERENCES employees(employee_id);`.
* **Expected Result**: Structural update confirming new column `ADVISOR_ID` added with foreign key constraint.

### E2. Engineering Salary Adjustment
* **SQL Operations**: Executed `UPDATE employees SET salary = salary * 1.05 WHERE department = 'Engineering';`.
* **Expected Result**: Row update confirmation applying a 5% salary increase to all Engineering department employees.

### E3. Conditional Deletion
* **SQL Operations**: Verified target records with `SELECT * FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;` prior to running `DELETE` with identical conditions.
* **Expected Result**: Target rows identified and safely removed from `ENROLLMENTS` table.

### E4. Honor Roll View Creation
* **SQL Operations**: Created view using `CREATE VIEW honor_roll AS SELECT ... WHERE gpa >= 3.7 ORDER BY gpa DESC;` and queried via `SELECT * FROM honor_roll;`.
* **Expected Result**: Virtual table populated with students having GPAs of 3.7 or higher sorted in descending order.

---

## Section F: Bonus 

### F1. Cohort GPA Ranking
* **SQL Operations**: Applied `RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC)`.
* **Expected Result**: Student names, enrollment dates, GPAs, and their calculated rank within their specific enrollment date cohort.
