# PL/SQL Assignment 3
## Database Development with PL/SQL — INSY 8311

## 1. Assignment Tasks

### Section A: SQL Queries and Course Analysis

**A1 — Student Performance Analysis**

Identifies students whose average graded-course score is at least 85. The query displays each student's name, number of graded courses, average score, highest score, and rank based on average score.

**A2 — Course Fill Rate and Demand Analysis**

Processes courses using a numeric `FOR` loop. It calculates enrollment counts and fill rates, classifies demand as low, moderate, or high, and displays totals for each demand category.

### Section B: Data Manipulation

**B1 — Updating Enrollment Status**

Updates enrollment records for students with graded enrollments in Mathematics courses. The script checks the affected rows and uses `ROLLBACK` to undo the test update.

**B2 — Deleting Enrollment Records**

Tests deletion conditions for specified student and course IDs. It checks whether a matching enrollment was found and tests the behavior of SQL cursor attributes.

### Section C: Explicit Cursors

**C1 — Student Enrollment Cursor**

Uses an explicit cursor to retrieve students enrolled on the specified date. It displays student information and calculates summary statistics.

**C2 — Employee Salary Cursor**

Uses an explicit cursor ordered by salary to display highly paid employees. It demonstrates cursor attributes, including `%ISOPEN` and `%ROWCOUNT`.

### Section D: Parameterized Cursors

**D1 — Course Enrollment Reports**

Uses a parameterized cursor to retrieve student enrollment information for selected courses. It displays student names, scores, grades, and course-level statistics.

**D2 — Department Employee Analysis**

Processes departments and uses a parameterized cursor to identify employees earning above their department's average salary. It displays salary differences and handles departments without qualifying employees.

### Section E: Dynamic Cursors

**E1 — Student Reports Using `SYS_REFCURSOR`**

Uses a dynamic cursor to generate reports based on the selected report type, including honours students, students on probation, and new-intake students.

### Section F: Cursor-Based Updates

**F1 — Updating Student Scores and Grades**

Uses a cursor declared with `FOR UPDATE` to identify qualifying enrollment records. It increases eligible scores, limits scores to a maximum of 100, recalculates grades, and uses `WHERE CURRENT OF` to update the current cursor row. Test changes should be rolled back where specified.

### Section G: Advanced Cursor Processing

**G1 — Computer Science Course Performance Analysis**

Combines course and enrollment cursors to analyze Computer Science courses. It calculates enrollment statistics, identifies course performance categories, lists students performing below their course average, and summarizes the results.


## 2. Testing and Results



### A1 — Student Performance Analysis

The query executed successfully and returned **28 rows**. It displayed students whose average graded-course score was at least 85, including their names, number of graded courses, average scores, highest scores, and rankings.

### A2 — Course Fill Rate and Demand Analysis

The PL/SQL block executed successfully and processed **15 courses**.

| Demand category | Number of courses |
|---|---:|
| Low Demand | 11 |
| Moderate Demand | 4 |
| High Demand | 0 |
| **Total courses processed** | **15** |

The program used these demand thresholds:

- **Low Demand:** Fill rate below 20%.
- **Moderate Demand:** Fill rate from 20% up to, but not including, 50%.
- **High Demand:** Fill rate of 50% or more.

The output confirmed that the PL/SQL procedure completed successfully.

### B1 — Updating Enrollment Status

The update statement marked **8 enrollments as Completed**. The transaction was then rolled back successfully, as confirmed by the message `Changes rolled back`.

This test demonstrated how to update enrollment records and undo test changes using `ROLLBACK`.

### B2 — Testing Enrollment Deletion

Two deletion scenarios were tested:

- **Run 1:** No enrollment was found for student ID `1050` and course ID `999`. The program reported that no enrollment was found.
- **Run 2:** The enrollment for student ID `1050` and course ID `105` was removed successfully.

### C1 — Explicit Cursor with OPEN, FETCH, and CLOSE

The explicit cursor retrieved one student enrolled on the specified date:

- **Student:** Emma Davis
- **Student ID:** 1005
- **Email:** emma.d@email.com
- **GPA:** 3.9

This test demonstrated retrieving a record using an explicit cursor.

### C2 — Cursor Attributes

The procedure completed successfully and demonstrated cursor status and row-count attributes. The output confirmed that the cursor was opened and subsequently closed, and it reported **5 rows fetched**.

The employee records visible in the supplied output were:

| Employee | Salary |
|---|---:|
| Amy Professor | 102,000 |
| Tina Professor | 98,000 |
| David Professor | 95,000 |
| Laura Professor | 91,000 |

### D1 — Parameterized Cursor: Course Roster

The parameterized cursor generated roster reports for three courses:

| Course | Number of students | Number graded | Average score |
|---|---:|---:|---:|
| Introduction to Programming | 10 | 10 | 82.5 |
| PL/SQL Programming | 10 | 8 | 86.1 |
| Machine Learning | 2 | 2 | 93.8 |

The reports displayed student names, scores, and grades where available. They also identified students whose scores were not graded. The procedure completed successfully.

### D2 — Employees Above Department Average Salary

The procedure completed successfully and reported **22 employees** earning above their department's average salary.

The output included employees in the Business, Computer Science, Engineering, Mathematics, and Psychology departments. For each qualifying employee, it displayed the salary and the amount by which that salary exceeded the department average.

The English department had no staff, and the program displayed `No staff in this department`.

This test demonstrated department-based processing, salary comparisons, and handling a department without staff.

### E1 — Reports Using SYS_REFCURSOR

The supplied output for one report executed successfully and returned **17 rows**. Displayed student IDs, names, GPAs, and enrollment dates. The listed students had GPAs from 3.7 to 3.9, consistent with the honours report condition of GPA greater than or equal to 3.7.


### F1 — Cursor-Based Score and Grade Updates

**Results:**

| Student ID | Original Score | Updated Score | Original Grade | Updated Grade |
|---|---:|---:|---|---|
| 1008 | 78.5 | 81.5 | B | B |
| 1040 | 72.5 | 75.5 | C | C |
| 1046 | 75 | 78 | C | C |

- Total enrollments curved: 3
- Execution status: The PL/SQL procedure completed successfully.
### G1: Computer Science Course Performance Analysis

**Results:**
- Courses processed: 10
- Highest average course: CS501 – Machine Learning, with an average of 93.8
- Total students listed below their course averages: 26
- Performance labels included **Satisfactory** and **Strong**.
- The PL/SQL procedure completed successfully.

This task helped me practice using cursors to process course records, calculate performance statistics, classify course performance, and identify students scoring below their course averages.



