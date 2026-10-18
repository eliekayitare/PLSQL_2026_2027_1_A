# Assignment 3 - Cursors and Advanced Data Processing

**Course:** INSY 8311 - Database Development with PL/SQL
**Institution:** Adventist University of Central Africa (AUCA), Department of Information Technology

## Students

| Name | Student ID |
|------|-----------|
| Mahamat Adam Hassan | 27667 |
| NZIZA IAN | 29188 |

## Files

| File | Description |
|------|-------------|
| `Mahamat_27667_NZIZA_29188_assigment3.sql` | PL/SQL solutions for all 10 exercises |
| `README.md` | This document |

## Database used

The lab schema created by the lecturer's setup script (Oracle, SQL Developer):

- `STUDENTS` (student_id, first_name, last_name, email, phone, date_of_birth, enrollment_date, gpa, status)
- `COURSES` (course_id, course_name, course_code, credits, instructor, department, max_students, semester)
- `ENROLLMENTS` (enrollment_id, student_id, course_id, enrollment_date, grade, score, status)
- `EMPLOYEES` (employee_id, first_name, last_name, email, phone, hire_date, job_title, salary, commission_pct, department, manager_id)
- `DEPARTMENTS` (department_id, department_name, manager_id, location, budget)

`EMPLOYEES.department` holds the department name, so it is joined to `DEPARTMENTS.department_name`.

## How to run

1. Run the lecturer's lab setup script first, so the five tables exist.
2. Open `Mahamat_27667_NZIZA_29188_assigment3.sql` in SQL Developer.
3. Run `SET SERVEROUTPUT ON;` once per session.
4. Select one block at a time (from `DECLARE` or `BEGIN` to the closing `/`) and press **F5** (Run Script).
5. Read the results in the **Script Output** or **DBMS Output** panel.

Exercises 2 and 8 update data and end with `COMMIT`. Run them once, or use `ROLLBACK;` afterwards if you want to restore the original values.

## Summary of the exercises

| # | Topic | Approach |
|---|-------|----------|
| 1 | Basic explicit cursor | `OPEN` - `FETCH` - `CLOSE` on Computer Science courses, with `%NOTFOUND` exit |
| 2 | Implicit cursor attributes | `UPDATE` on course 110 enrollments, result shown with `SQL%ROWCOUNT` |
| 3 | `%ROWTYPE` | Cursor on students with GPA below 3.0, fetching whole rows |
| 4 | Cursor with parameter | Courses and scores of students 1001, 1002 and 1003 |
| 5 | Multiple parameters | Enrollments within a minimum and maximum score range |
| 6 | `REF CURSOR` | Choice variable selects between two queries on `STUDENTS` |
| 7 | Nested cursors | Courses (outer cursor) with enrolled students (inner cursor with parameter) |
| 8 | `FOR UPDATE` / `CURRENT OF` | 12% raise for the Psychology department, salaries shown before and after |
| 9 | Cursor with `JOIN` | Employees earning over $75,000 with their department location |
| 10 | Complete application | Course performance report: min, max, average score and students below average |

## Notes

- `NULL` scores (courses still in progress) are shown as "Not graded" and are ignored by `MIN`, `MAX` and `AVG`.
- Every explicit cursor is closed after use.
- Exercise 6 can be tested with both options by changing `v_choice` to `1` or `2`.
