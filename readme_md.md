# INSY 8311 – Database Development with PL/SQL
## Assignment 3: Cursors and Advanced Data Processing

**Student:** AHISHAKIYE Levis  
**Student ID:** 27972  
**Institution:** Adventist University of Central Africa (AUCA)  
**Database Environment:** Oracle Database (`XEPDB1` pluggable database)

---

## 1. Repository & Folder Structure

Following the submission guidelines, all work is contained within the `Assignment3` folder on the dedicated assignment branch (`student_id1_student_id2_assignment3`):

```text
Assignment3/
├── README.md                                  # Setup, execution steps, and required task explanations
├── <branch_name>.sql                          # Combined PL/SQL & SQL script containing all tasks (A1–G1)
└── <branch_name>.pdf                          # Full execution report with screenshots, approach, and lessons learned
```

*(Note: During development and modular testing, tasks were verified individually as `01_A1.sql` through `09_D2.sql` plus `E1`–`G1` before consolidating into the final submission script.)*

---

## 2. Prerequisites & Environment Setup

1. **Oracle Database Instance:** Ensure Oracle Database XE (`XEPDB1`) is running and accessible via SQL*Plus, SQLcl, or Oracle SQL Developer.
2. **Database Schema:** Connect as the course schema user (`lecturer` or configured lab user) containing the pre-populated lab tables:
   - `STUDENTS` (50 rows)
   - `COURSES` (15 rows)
   - `ENROLLMENTS` (75 rows)
   - `EMPLOYEES` (40 rows)
   - `DEPARTMENTS` (6 rows)

---

## 3. How to Run the SQL/PL/SQL Scripts

### Option A: Using SQL*Plus or SQLcl (Command Line)
1. Open your terminal and navigate to the `Assignment3` directory:
   ```bash
   cd Assignment3
   ```
2. Connect to your `XEPDB1` database instance:
   ```bash
   sqlplus lecturer/<your_password>@localhost:1521/XEPDB1
   ```
3. Enable server output so `DBMS_OUTPUT.PUT_LINE` results display properly:
   ```sql
   SET SERVEROUTPUT ON SIZE UNLIMITED;
   SET LINESIZE 200;
   ```
4. Execute the main `.sql` file (or individual test scripts):
   ```sql
   @27972_assignment3.sql
   ```

### Option B: Using Oracle SQL Developer
1. Open Oracle SQL Developer and connect to your `XEPDB1` connection.
2. Open the `.sql` file via **File > Open**.
3. Open the **Dbms Output** panel (**View > Dbms Output**), click the green `+` icon, and select your active connection.
4. Click **Run Script (F5)** to execute all blocks sequentially.

> **Data Integrity Note:** All DML tasks (`B1`, `B2`, and `F1`) end with a `ROLLBACK;` statement so that running the script leaves the base dataset untouched for subsequent tests.

---

## 4. Required Written Answers (Section A)

### Task A1: Number of Students Returned
- **Query Result:** `[INSERT EXACT COUNT AFTER RUNNING ON YOUR XEPDB1 INSTANCE, e.g., X students]`
- **Explanation:** The query filters for graded enrollments (`score IS NOT NULL`), groups by student, applies `HAVING ROUND(AVG(e.score), 1) >= 85`, and orders the output using `RANK() OVER (ORDER BY ROUND(AVG(e.score), 1) DESC)`.

### Task A2: Query Execution Efficiency & Cursor Alternative
- **Why this approach runs multiple queries:** Because a numeric `FOR` loop iterates over `course_id` values (`101..115`) without a cursor, PL/SQL has to execute separate `SELECT INTO` statements inside the loop body for every single iteration (one query to fetch course details and one `COUNT(*)` query for enrollments—resulting in 30 context switches/queries for 15 courses).
- **More efficient cursor alternative:** An **explicit cursor** (or **cursor `FOR` loop**) built on a single joined SQL query (`COURSES` `LEFT JOIN` `ENROLLMENTS` grouped by course) would fetch all 15 courses and their enrollment counts in one database pass, eliminating repeated `SELECT INTO` context switches.

---

## 5. Summary of Implemented Tasks

| Task | Concept Covered | Key Implementation Details |
| :--- | :--- | :--- |
| **A1** | SQL Aggregation & Window Functions | Joins `STUDENTS` and `ENROLLMENTS`, filters averages $\ge 85$, ranks via `RANK()`. |
| **A2** | PL/SQL Fundamentals (No Cursors) | Numeric `FOR` loop (`101..115`), `%TYPE` variables, `CASE` demand labeling, `IF` counters. |
| **B1** | Implicit Cursor (`SQL%FOUND`, `SQL%ROWCOUNT`) | Updates Mathematics graded enrollments to `'Completed'`, checks attributes, ends with `ROLLBACK`. |
| **B2** | Implicit Cursor (`SQL%NOTFOUND`) | Deletes specific student/course enrollment across two test runs (`1050/999` and `1050/105`), ends with `ROLLBACK`. |
| **C1** | Explicit Cursor & `%ROWTYPE` | `OPEN`, `FETCH`, `CLOSE` loop over the `2024-09-01` cohort; calculates average GPA manually inside the loop. |
| **C2** | Cursor Attributes (`%ISOPEN`, `%ROWCOUNT`) | Tracks cursor open/closed states and caps output at the top 5 earners using `%ROWCOUNT`. |
| **D1** | Parameterized Cursor & Cursor `FOR` Loop | Takes `p_course_id` (`101`, `103`, `110`) to print student rosters, ungraded handling, and course averages. |
| **D2** | Nested Loops & Two-Parameter Cursor | Outer loop over `DEPARTMENTS`; inner cursor `(p_department, p_min_salary)` lists staff earning above department average. |
| **E1** | Cursor Variables (`SYS_REFCURSOR`) | Dynamically opens one cursor variable across `'HONOURS'`, `'PROBATION'`, `'NEW_INTAKE'`, and invalid report cases. |
| **F1** | `FOR UPDATE` & `WHERE CURRENT OF` | Locks course `101` rows with `score < 80`, applies +3 curve (capped at 100), recalculates grade, and rolls back. |
| **G1** | Combined Challenge | Explicit outer cursor over Computer Science courses + parameterized inner cursor computing min, max, avg, and below-average students. |