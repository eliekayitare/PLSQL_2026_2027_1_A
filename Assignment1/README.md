# # INSY 8311 – Assignment 1: SQL Mastery | README

**Name:** Cedrick Rukundo
**Student ID:** 27946
**Course:** Database Development with PL/SQL
**Group:** A
**Branch:** 27946_cedrick_rukundo_assignment1

## Environment

I completed this assignment using Oracle Database 21c XE and Oracle SQL Developer, following the
course installation guide. All queries were written and run against the `lecturer` schema inside
the `XEPDB1` pluggable database. Before starting the tasks, I confirmed the schema was loaded
correctly by counting the rows in every table:

**| Table       | Rows |**
  | STUDENTS    | 50 |
  | COURSES     | 15 |
  | ENROLLMENTS | 75 |
  | EMPLOYEES   | 40 |
  | DEPARTMENTS | 6 |

All the queries below were written and tested inside a single worksheet connected to the
`lecturer` connection in SQL Developer, and saved into `27946_cedrick_rukundo_assignment1.sql`.
The full set of results, with screenshots, is in `27946_cedrick_rukundo_assignment1.pdf`.

## How I tested each query

For every task I ran the query with Ctrl+Enter in SQL Developer, read the row count and the
values in the **Query Result** panel, and compared them against what the task was actually
asking for before moving to the next one. Where a task could produce an empty result (C4 and D4),
I treated "no rows selected" as a valid, checked answer rather than an error, since the data
genuinely has no student without an enrollment and no course without one either.

For the two tasks in Section E that change data (E2 the UPDATE and E3 the DELETE), I ran a
SELECT first to see exactly which rows would be affected, only ran the UPDATE/DELETE after
confirming that, and then queried again afterward to check the change actually took effect.

### Section A – Filtering, Sorting, and Expressions

- **A1** – Students with GPA ≥ 3.5, ordered highest to lowest: returned 25 rows, from 3.9 down to
  3.5.
- **A2** – 4-credit Computer Science courses: returned 5 rows (CS201, CS301, CS401, CS404, CS501).
- **A3** – Student standing using CASE: returned all 50 students with an Honors/Good/Probation
  label; I checked a few boundary cases by hand (3.9 → Honors, 2.9 → Probation).
- **A4** – Students on the email.com domain enrolled on/after 1 Jan 2024, sorted by enrollment
  date: returned 25 rows, earliest date first.

### Section B – Aggregation and Grouping

- **B1** – Average salary per department: returned 5 departments (English has no employees so it
  is excluded), Mathematics highest at 82500, Business lowest at 57444.44.
- **B2** – Enrollment count per course, including zero-enrollment courses: returned all 15
  courses; the lowest count in the data turned out to be 2, not 0.
- **B3** – Courses with more than 5 enrollments (HAVING): returned 5 of the 15 courses, which I
  cross-checked against the B2 counts.
- **B4** – Average score per student, graded enrollments only: returned 50 rows, meaning every
  student has at least one graded enrollment.
- **B5** – Highest, lowest and average GPA in one row: 3.9 / 2.7 / 3.39.

### Section C – Joins

- **C1** – Inner join across STUDENTS, ENROLLMENTS and COURSES: returned 75 rows, matching the
  total enrollment count; a few rows show a blank grade for ungraded enrollments.
- **C2** – Left join from COURSES to DEPARTMENTS for budgets: returned all 15 courses, each with a
  budget value.
- **C3** – Self-join on EMPLOYEES for manager names: returned all 40 employees; those with no
  manager (John Manager, Emma Coordinator, David Professor and others) show "No Manager" instead
  of a blank.
- **C4** – Students with no enrollments, using a join instead of a subquery: returned no rows,
  confirming all 50 students have at least one enrollment.
- **C5** – Departments with manager name and employee count: returned 6 rows, one per department;
  English shows "No Manager" and 0 employees.

### Section D – Subqueries

- **D1** – Students enrolled in PL/SQL Programming (CS202), using nested subqueries with no
  hardcoded IDs: returned 10 names.
- **D2** – Courses with an average score above the overall average, using a correlated subquery:
  returned 9 of the 15 courses.
- **D3** – Highest-paid employee per department, using a correlated subquery: returned 5 rows, one
  per department that has staff; no salary ties occurred in this data.
- **D4** – Courses with zero enrollments, using NOT IN: returned no rows, which agrees with the
  minimum count of 2 I saw in B2.

### Section E – Data Definition and Manipulation

- **E1** – Added `advisor_id NUMBER REFERENCES employees(employee_id)` to STUDENTS. Confirmed with
  `user_tab_columns` that the column exists with the right data type.
- **E2** – Raised Engineering salaries by 5%. Selected the 6 Engineering employees before and
  after the UPDATE; SQL Developer reported "6 rows updated" and every salary increased by exactly
  5%.
- **E3** – Deleted Active enrollments with grade 'C' and score below 73. The confirming SELECT
  found 5 matching rows; the DELETE reported "5 rows deleted"; a repeat of the same SELECT
  afterward returned 0 rows.
- **E4** – Created the `honor_roll` view for students with GPA ≥ 3.7. `SELECT * FROM honor_roll`
  returned 17 rows, sorted from the highest GPA down.

### Section F – Bonus

- **F1** – Ranked students by GPA within their enrollment-date cohort using `RANK() OVER
  (PARTITION BY enrollment_date ORDER BY gpa DESC)`: returned all 50 students. I checked the
  01-SEP-24 cohort by hand and confirmed tied GPAs share a rank and the next rank number skips
  ahead, which is how RANK() is supposed to behave.

## Files in this submission

- `27946_cedrick_rukundo_assignment1.sql` – every query, each preceded by a comment explaining
  what it does.
- `27946_cedrick_rukundo_assignment1.pdf` – this same set of queries together with the actual
  results and screenshots from SQL Developer for each one.
- `README.md` – this file.
