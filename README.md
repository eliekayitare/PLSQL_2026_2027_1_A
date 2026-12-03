
## Assignment 3: Cursors and Advanced Data Processing


* **Names:** Umutoniwase Justine
* **ID:** 28782
* **Branch:** `28782_umutoniwase_justine_assignment3`


## 1. Overview & Objectives

In Assignment 2, every PL/SQL block I wrote read a single row using `SELECT INTO`. For Assignment 3, I focused on cursors, which allow a PL/SQL program to process multiple rows from a query. Across the tasks in `28782_umutoniwase_justine_assignment3.sql`, I implemented:

* Plain SQL aggregation and ranking alongside basic PL/SQL loops (`Section A`)
* Implicit cursor attributes (`SQL%FOUND`, `SQL%NOTFOUND`, `SQL%ROWCOUNT`, and `SQL%ISOPEN`) (`Section B`)
* Explicit cursors using `OPEN`, `FETCH`, and `CLOSE` with `%ROWTYPE` records and cursor attributes (`Section C`)
* Cursor `FOR` loops and parameterized cursors (`Section D`)
* Cursor variables using `SYS_REFCURSOR` for dynamic runtime queries (`Section E`)
* Row-level locking and positioned updates using `FOR UPDATE` and `WHERE CURRENT OF` (`Section F`)
* A combined reporting challenge bringing explicit cursors, parameterized cursor `FOR` loops, and multi-pass calculations together (`Section G`)

---

## 2. Database Schema & Environment Notes

I completed and tested all tasks in **Oracle SQL Developer** while connected as the `lecturer` user to the `XEPDB1` database. The schema consists of five tables: `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS`.

Before writing the blocks, I checked the schema structure and kept the following details in mind:

* **Full Names:** `STUDENTS` and `EMPLOYEES` store names in two separate columns (`first_name` and `last_name`), so I built full names using `first_name || ' ' || last_name`.
* **Department Joins:** `EMPLOYEES` links to `DEPARTMENTS` by department name (`employees.department = departments.department_name`), rather than by a numeric department ID.
* **Course Departments:** `COURSES` stores the department name in `COURSES.department`, which I used to filter for `Mathematics` and `Computer Science` courses.
* **Console Output:** I ran `SET SERVEROUTPUT ON` before executing the PL/SQL blocks so all `DBMS_OUTPUT.PUT_LINE` messages appear in the Script Output panel.
* **Dataset Size:** While the setup guide expected 75 rows in `ENROLLMENTS`, the `XEPDB1` database instance I worked on contained 70 enrollment rows, so my outputs reflect those 70 rows.

---

## 3. How to Run the Script

1. Open **Oracle SQL Developer** and connect to the `XEPDB1` database as the `lecturer` user.
2. Enable script output before running any PL/SQL blocks:
   ```sql
   SET SERVEROUTPUT ON;
   ```
3. Open `28782_umutoniwase_justine_assignment3.sql` and run each task block individually (or section by section).
4. **Note on DML Tasks (`B1`, `B2`, `F1`):** All `UPDATE` and `DELETE` blocks end with `ROLLBACK` so the lab data remains unchanged for subsequent tasks.
5. **Note on Task `E1`:** SQL Developer will prompt for the `&report_type` substitution variable. Run the block four times using `HONOURS`, `PROBATION`, `NEW_INTAKE`, and an invalid value (such as `DEANS_LIST`).

---

## 4. Summary of Tasks Implemented

### Section A: Recap of Previous Chapters

* **Task A1 — SQL Recap: Top Students by Average Score**
  * I wrote a plain SQL query (no PL/SQL) joining `STUDENTS` and `ENROLLMENTS` where `score IS NOT NULL` so every listed student has at least one graded course.
  * I grouped by student to calculate graded course count (`COUNT`), average score (`ROUND(AVG(e.score), 1)`), and highest score (`MAX`), filtered for averages `>= 85` using `HAVING`, and ranked students with `RANK() OVER (ORDER BY avg(e.score) DESC)`.
* **Task A2 — PL/SQL Fundamentals: Course Fill Rate (No Cursors)**
  * Following the Chapter 2 approach without cursors, I used a numeric `FOR` loop over course IDs `101` through `115`.
  * On each iteration, one `SELECT INTO` fetched `course_code`, `credits`, and `max_students` into `%TYPE` variables, and a second `SELECT INTO` counted enrolled students—resulting in 30 separate queries for 15 courses.
  * I calculated `enrolled / max_students * 100`, assigned `Low Demand` (`< 20%`), `Moderate Demand` (`20%` to `< 50%`), or `High Demand` (`>= 50%`) using a `CASE` expression, and tracked totals per category with `IF` counters.

### Section B: Implicit Cursors

* **Task B1 — Implicit Cursor: `SQL%ROWCOUNT` and `SQL%FOUND`**
  * I ran a single `UPDATE` setting `status = 'Completed'` for all graded enrollments (`score IS NOT NULL`) in `Mathematics` courses using a subquery on `COURSES.department`.
  * Immediately after the `UPDATE` (and before `ROLLBACK`), I checked `SQL%FOUND` and printed `SQL%ROWCOUNT` so the attributes captured the `UPDATE` statement rather than the `ROLLBACK`.
* **Task B2 — Implicit Cursor: `SQL%NOTFOUND`**
  * Using `%TYPE` variables (`v_student_id` and `v_course_id`), I executed a `DELETE` on `ENROLLMENTS` and checked `SQL%NOTFOUND` to report whether a matching row was removed.
  * I tested two runs: **Run 1** (`student_id = 1050`, `course_id = 999`, which does not exist) and **Run 2** (`student_id = 1050`, `course_id = 105`, which exists), rolling back after each run.
  * I observed that `SQL%ISOPEN` is always `FALSE` for implicit cursors because Oracle opens and closes them automatically as soon as the DML statement completes.

### Section C: Explicit Cursors and Cursor Attributes

* **Task C1 — Explicit Cursor with `OPEN-FETCH-CLOSE`**
  * I declared an explicit cursor `c_cohort` for students enrolled on `2024-09-01` ordered by `gpa DESC`, fetching rows into a `c_cohort%ROWTYPE` record (`r_student`).
  * Inside a basic `LOOP` with `EXIT WHEN c_cohort%NOTFOUND`, I numbered each student and summed non-null GPAs to compute the cohort average manually (`v_total_gpa / v_gpa_count`) without using `AVG`.
  * I added an `EXCEPTION` handler checking `c_cohort%ISOPEN` to close the cursor if a runtime error occurred.
* **Task C2 — Explicit Cursor Attributes (`%ISOPEN`, `%ROWCOUNT`)**
  * I defined an explicit cursor `c_salaries` over `EMPLOYEES` ordered by `salary DESC NULLS LAST` (so employees without salaries appear at the bottom).
  * I checked `c_salaries%ISOPEN` before `OPEN`, after `OPEN`, and after `CLOSE`, and used `c_salaries%ROWCOUNT` both to number output lines and to exit after 5 rows (`EXIT WHEN c_salaries%ROWCOUNT = 5`).
  * After exiting the loop, `%ROWCOUNT` equaled `5` rather than `40` (the total rows in `EMPLOYEES`), confirming it tracks rows fetched rather than total table rows.

### Section D: Cursor `FOR` Loops and Cursors with Parameters

* **Task D1 — Cursor with a Parameter and Cursor `FOR` Loop: Course Roster**
  * I created a parameterized cursor `c_roster(p_course_id)` ordered by `e.score DESC NULLS LAST, s.last_name`.
  * An outer cursor `FOR` loop iterated over courses `101`, `103`, and `110`, while an inner cursor `FOR` loop passed each `course_id` into `c_roster` to list students (printing `'Not graded'` for `NULL` scores) and compute each course's graded average.
* **Task D2 — Nested Cursors with Two Parameters: Staff Above Department Average**
  * An outer cursor `FOR` loop stepped through the six departments in `DEPARTMENTS`.
  * For each department, an aggregate `SELECT INTO` calculated `AVG(salary)` and `COUNT(*)`. If staff existed, an inner cursor `FOR` loop called `c_staff(r_dept.department_name, v_avg_salary)` to print employees earning above their department average and by how much, while maintaining a total count across all departments.

### Section E: Cursor Variables

* **Task E1 — Cursor Variable (`SYS_REFCURSOR`): One Cursor, Three Reports**
  * I declared one `SYS_REFCURSOR` (`v_cursor`) and read `&report_type` to open it dynamically for one of three queries returning matching columns:
    * `HONOURS`: `gpa >= 3.7` ordered by `gpa DESC, student_id`
    * `PROBATION`: `gpa < 3.0` ordered by `gpa ASC, student_id`
    * `NEW_INTAKE`: `enrollment_date >= DATE '2024-09-01'` ordered by `enrollment_date DESC, student_id`
  * For unrecognized inputs, the block prints `'Unknown report type'` without opening the cursor. Checking `v_cursor%ISOPEN` skips the shared `FETCH` loop when unopened and prints `v_cursor%ROWCOUNT` before closing when opened.

### Section F: `FOR UPDATE` and `WHERE CURRENT OF`

* **Task F1 — `FOR UPDATE` and `WHERE CURRENT OF`: Score Curve for Course 101**
  * I declared `c_curve` with `FOR UPDATE OF score, grade` to select graded enrollments in course `101` with `score < 80` and lock those rows upon opening.
  * Inside a cursor `FOR` loop, I added 3 points capped at 100 (`LEAST(r_enr.score + 3, 100)`), recalculated the letter grade (`90+ A`, `80–89.99 B`, `70–79.99 C`, `60–69.99 D`, `< 60 F`), and updated the row with `UPDATE enrollments ... WHERE CURRENT OF c_curve`.
  * Locking with `FOR UPDATE` prevents lost updates from concurrent sessions between reading and updating, and the locks are released when `ROLLBACK` (or `COMMIT`) ends the transaction.

### Section G: Combined Challenge

* **Task G1 — Computer Science Course Performance Report**
  * I combined an explicit outer cursor (`c_cs_courses` over `Computer Science` courses ordered by `course_code`) with a parameterized inner cursor `c_course_enrollments(p_course_id)` processed in two `FOR` loop passes per course without aggregate SQL queries:
    * **Pass 1:** Counted enrolled and graded students and found the minimum, maximum, and sum of scores to calculate the course average.
    * **Pass 2:** Listed every student scoring below that calculated course average.
  * I classified each course using `CASE` (`Strong` for `>= 85`, `Satisfactory` for `75–84.99`, `Needs Attention` for `< 75`, or `No results yet`) and printed an overall summary showing courses processed, the highest-scoring course, and total below-average students found.

---

## 5. Key Lessons Learned

* **`SELECT INTO` vs. Cursors:** `SELECT INTO` only handles one row at a time (requiring 30 queries for 15 courses in Task A2), whereas cursors process multi-row result sets cleanly from a single query.
* **Timing of Implicit Cursor Attributes:** `SQL%FOUND`, `SQL%NOTFOUND`, and `SQL%ROWCOUNT` describe only the most recent SQL statement and must be read before statements like `ROLLBACK` overwrite them.
* **Explicit Control vs. Cursor `FOR` Loops:** Explicit cursors let you stop early (such as stopping at 5 rows with `%ROWCOUNT` in Task C2), while cursor `FOR` loops reduce boilerplate and automatically close cursors.
* **Dynamic Queries with `SYS_REFCURSOR`:** A single cursor variable can run different queries chosen at runtime as long as they share the same `SELECT` column structure.
* **Concurrency Protection with `FOR UPDATE`:** Locking rows at cursor open prevents another session from modifying or deleting them before `WHERE CURRENT OF` completes.
* **Handling `NULL` Values in Oracle:** Because Oracle places `NULL` values first in `DESC` sorts, `NULLS LAST` was necessary in Tasks C2, D1, and G1, alongside explicit `IS NOT NULL` checks during average calculations.

---

## 6. Challenges Faced & How I Resolved Them

* **Discovering Schema Column Names:** Since the prompt did not list column definitions, I queried `USER_TAB_COLUMNS` first and found that names are split into `first_name` and `last_name` and that `EMPLOYEES` joins to `DEPARTMENTS` by `department_name`.
* **`ORA-01481` Format Error in Task C1:** I initially used `TO_CHAR(..., 'fm0.0#')` for GPA formatting, which threw `ORA-01481 (invalid number format model)` because `#` is invalid there. My `EXCEPTION` handler caught the error and closed the cursor; I fixed it by printing the numeric GPA directly and using `ROUND` for the average.
* **Row Count Difference from Setup Guide:** My `XEPDB1` environment had 70 enrollment rows instead of the 75 mentioned in the guide, so I verified my results against the actual database state.
* **Two-Pass Average Filtering in Task G1:** Because a course's average is unknown until all its scores are read, I looped through the parameterized inner cursor twice—first to compute the average and second to list below-average students.
* **Multi-Case Testing in Task E1:** I used the `&report_type` substitution variable so I could test all four report scenarios without editing the PL/SQL block between runs.

---

## 7. Conclusion

Completing this assignment clarified when each cursor mechanism fits best: implicit cursors for single DML statements, explicit cursors when manual fetch control is needed, cursor `FOR` loops with parameters for clean reusable iteration, `SYS_REFCURSOR` for runtime query selection, and `FOR UPDATE` with `WHERE CURRENT OF` for safe row-by-row updates. Task G1 demonstrated how these techniques combine into a complete multi-level report.
