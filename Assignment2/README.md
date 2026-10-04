# Assignment 2: PL/SQL Fundamentals

**Student:** Yves Rene Ishimwe Murasira
**Student ID:** 26656
**Course:** INSY 8311 - Database Development with PL/SQL (AUCA)
**Files:**

| File | Purpose |
|------|---------|
| `26656_yves_rene_ishimwe_murasira_assignment2.sql` | All tasks (A1 to G1) in one script |
| `26656_yves_rene_ishimwe_murasira_assignment2_report.pdf` | Every query/block with a screenshot of its output, plus the E2 vs G1 side-by-side comparison |
| `README.md` | This file |

---

## 1. How to run the queries

**Prerequisites**

- Oracle Database XE with the pluggable database `XEPDB1` running.
- The lecturer schema already loaded with the tables `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES` and `DEPARTMENTS` (the same schema used in Assignment 1). The tasks read employees 1, 5, 14 and 22, courses 101 to 110 and 103, students 1001 to 1010 and 1020, and enrollment 5, so those rows must exist.
- Oracle SQL Developer (or SQL*Plus) and Git.

**Steps**

1. Clone the class repository and switch to the assignment branch:
   ```bash
   git clone <class-repository-url>
   cd <repository-folder>
   git checkout 26656_yves_rene_ishimwe_murasira_assignment2
   ```
2. Open Oracle SQL Developer and create or open a connection to the lecturer user on `XEPDB1` (host `localhost`, port `1521`, service name `XEPDB1`). In SQL*Plus the equivalent is:
   ```bash
   sqlplus <lecturer_user>/<password>@//localhost:1521/XEPDB1
   ```
3. Open `26656_yves_rene_ishimwe_murasira_assignment2.sql`.
4. Make sure output printing is on. The first line of the script already runs `SET SERVEROUTPUT ON;`. In SQL Developer, also open **View > DBMS Output** and click the green **+** to attach the connection if you want to see output in that panel.
5. Run the whole script with **Run Script (F5)**. In SQL*Plus use `@26656_yves_rene_ishimwe_murasira_assignment2.sql`.
6. To run a single task, highlight just that task (from its `-- TASK` comment through its closing `/` for PL/SQL blocks, or through the final `;` for plain queries) and press **F5**.
7. Read the results:
   - Tasks **A1** and **G1** are plain `SELECT` statements; their results appear in the Script Output / query result.
   - Tasks **B1 to F1** are anonymous PL/SQL blocks; their results appear through `DBMS_OUTPUT` in the Script Output or DBMS Output panel.
8. Tasks B3, C3 and F1 compute years of service or age from `SYSDATE`, so those figures change with the day you run them. Take screenshots on the day you submit.
9. Commit and push:
   ```bash
   git add .
   git commit -m "Assignment 2 - 26656"
   git push origin 26656_yves_rene_ishimwe_murasira_assignment2
   ```

---

## 2. Approach used for each question

**A1 (SQL recap).**
(a) I built the department summary from `DEPARTMENTS` with a `LEFT JOIN` to `EMPLOYEES`, so departments with no employees still appear, using `COUNT`, `SUM` and `AVG` with `NVL` to turn empty results into 0. I counted courses with a correlated subquery instead of a second join (see Section 5). (b) I joined departments to employees, grouped salaries per department, and used `HAVING SUM(salary) > budget` to keep only departments whose salary bill exceeds their budget.

**B1 (variables and DBMS_OUTPUT).** I declared one variable of each required type. `DBMS_OUTPUT.PUT_LINE` cannot print a `BOOLEAN`, so I converted it to the text `'TRUE'` or `'FALSE'` with an `IF` before printing.

**B2 (SELECT INTO with %TYPE).** I declared every variable with `%TYPE` against its source column so the types always match the table, fetched course 110 with `SELECT INTO`, and used a simple `IF` on `max_students` for the limited-seats warning.

**B3 (%ROWTYPE).** I held the whole row of employee 22 in one `employees%ROWTYPE` variable, then derived the hire year with `EXTRACT` and the years of service with `MONTHS_BETWEEN`.

**C1 (commission checker).** I fetched employee 1 with `%ROWTYPE` and used one `IF / ELSIF / ELSE` chain, with the conditions in the order given by the task, so only one message prints. Total potential earnings use `NVL` so a `NULL` commission counts as 0.

**C2 (course availability).** I fetched course 103, counted its enrollments with a separate `SELECT COUNT(*)`, and classified availability with `IF / ELSIF` using percentages of `max_students` instead of hard-coded seat numbers.

**C3 (student age check).** I fetched student 1020, calculated age in whole years with `TRUNC(MONTHS_BETWEEN(...) / 12)`, classified it with one `IF / ELSIF / ELSE`, and used a second, independent `IF` for the enrollment cohort.

**D1 (score to grade).** I fetched the score and stored grade for enrollment 5, handled `NULL` first so the `CASE` branches only run on real scores, converted the score to a letter with a searched `CASE`, and compared the computed grade with the stored one.

**D2 (department building codes).** I fetched the Computer Science row with `%ROWTYPE`, used a simple `CASE` on the department name for the building code, and a `CASE` expression assigned straight into a variable for the budget status.

**D3 (job title rank).** I fetched employee 14 and used a searched `CASE` on `job_title` (with `LIKE` for titles containing Developer, Engineer, Admin or Coordinator) to set the rank number and title together, then an `IF` for promotion eligibility.

**E1 (basic LOOP, tuition).** I used a basic `LOOP` starting at course 101, fetching one course per pass, adding credits and tuition, and leaving with `EXIT WHEN` once total credits reach 15. Because a basic loop has no counter, I increment the course id myself.

**E2 (WHILE loop, salary report).** I opened an explicit cursor over Computer Science employees, fetched the first row, and looped with `WHILE c_emp%FOUND`, fetching the next row at the end of each pass. Inside the loop I accumulate totals, count high and low earners and track the highest-paid employee, then print the formatted report.

**E3 (FOR loop, academic table).** I used a numeric `FOR` loop over student ids 1001 to 1010, fetched each student's name, GPA and enrollment count, assigned a performance label and a course-load label with two independent `CASE` statements, printed one row per student, and tallied the totals per label after the loop.

**F1 (combined challenge).** Step 1 fetches employee 5 and classifies service length with `IF / ELSIF / ELSE`. Step 2 assigns a pay grade with a `CASE` over five salary bands and flags a raise with a combined `IF`. Step 3 loops over same-department colleagues with a cursor `FOR` loop to count them, find the department's top salary and count who earns more. Step 4 prints the report with `TO_CHAR` thousands separators.

**G1 (SQL equivalent of E2).** I reproduced the E2 report in one `SELECT`: conditional `SUM(CASE WHEN ... THEN 1 ELSE 0 END)` counts the high and low earners, and two scalar subqueries return the highest-paid name and salary. The PDF report shows the E2 and G1 outputs side by side.

---

## 3. What I learned

<!-- EDIT: rewrite this section in your own words so it reflects what you personally learned while running the tasks. -->

- Joining two child tables to the same parent in one query multiplies rows and silently inflates every `COUNT` and `SUM`. Aggregating each child separately (for example in a subquery) fixes it.
- `DBMS_OUTPUT` cannot print a `BOOLEAN`, so it has to be converted to text first.
- `%TYPE` and `%ROWTYPE` keep PL/SQL variables in step with the table definition, which removes guesswork about data types and lengths.
- `NULL` needs deliberate handling: `IS NULL` checks in `IF` conditions, and `NVL` in arithmetic, otherwise a missing commission or score breaks the result.
- The order of branches in an `IF / ELSIF` chain matters, because the first true condition wins.
- A `CASE` statement in PL/SQL raises an error if no branch matches and there is no `ELSE`, so I always included one.
- The three loop styles suit different situations: basic `LOOP` with `EXIT WHEN` when the stop condition is inside the loop, `WHILE` when it is checked before each pass (with the explicit cursor fetch pattern), and `FOR` when the range is known.
- A single SQL statement (G1) can often replace a PL/SQL cursor loop (E2) and is shorter, set-based and easier to reuse.

---

## 4. Challenges I faced

<!-- EDIT: replace or trim these so they match the problems you actually ran into. -->

- Getting the course count right in A1 without distorting the employee totals (solved with a correlated subquery, Section 5).
- Printing a `BOOLEAN` in B1, which `DBMS_OUTPUT` does not accept.
- Remembering the explicit cursor pattern in E2: the first `FETCH` before the loop and another `FETCH` at the end of each pass, otherwise the loop never ends or skips a row.
- Formatting numbers with `TO_CHAR`: a format mask that is too narrow prints `#` characters instead of the value, so the masks had to be wide enough for the largest salary.
- Loops that read rows by id (E1 and E3) fail with `NO_DATA_FOUND` if an id is missing, so they depend on the sample data being complete.
- Tasks that use `SYSDATE` (B3, C3, F1) give different results on different days, so the screenshots had to be taken on the day of submission.
- Making G1 return the same six figures as E2 and checking that the two outputs agree.

---

## 5. Why joining EMPLOYEES and COURSES to DEPARTMENTS in one query gives wrong counts

Joining both tables to `DEPARTMENTS` in the same query pairs every employee in a department with every course in that department, so a department with 5 employees and 3 courses produces 5 x 3 = 15 rows. `COUNT` and `SUM` then count each employee once per course (and each course once per employee), which inflates the employee count, the total salary and the course count. Counting the courses in a separate correlated subquery keeps each table aggregated on its own, so each number is counted exactly once (see Task A1).

---

## 6. E2 vs G1 (summary)

E2 (PL/SQL `WHILE` loop with a cursor) and G1 (one plain SQL `SELECT`) produce the same Computer Science salary report. The side-by-side screenshots and my comment on which approach I would use in practice are in the PDF report, Section 17.
