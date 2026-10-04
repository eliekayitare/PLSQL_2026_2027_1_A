# INSY 8311 – Assignment 2: PL/SQL Fundamentals

Karengera   Fred | ID: 28372
Branch: `28372_Karengera_Fred_assignment2`

## Files

- `28372_Karengera_Fred_assignment2.sql` – every task (A1–G1), each block headed with a comment labeling the task
- `28372_Karengera_Fred_assignment2.pdf` – every query/block with a screenshot of its actual output
- `README.md` – this file

## Approach
**Section A (SQL Recap)** builds on Assignment 1. A1(a) uses a `LEFT JOIN` from DEPARTMENTS to EMPLOYEES so departments with no staff still appear, with `NVL` turning the resulting NULLs into 0. The course count uses a correlated subquery instead of a second join, for the reason explained below. A1(b) groups and filters with `HAVING` to find departments spending over budget.

**Section B (Variables, %TYPE, %ROWTYPE)** moves into PL/SQL. B1 declares plain variables and converts a BOOLEAN to text before printing, since `DBMS_OUTPUT` can't print one directly. B2 uses `%TYPE` with `SELECT INTO` to avoid guessing column types. B3 uses `%ROWTYPE` to pull a whole employee row at once and calculates years of service from it.

**Section C (IF/ELSIF/ELSE)** is straightforward conditional branching — commission tier, course seat availability against percentage thresholds, and a student's age bracket plus cohort year, each handled with its own IF chain.

**Section D (CASE)** uses a searched CASE for the score-to-grade conversion (D1), a simple CASE on department name for the building code plus a second CASE for budget status (D2), and a searched CASE statement (not expression) for the job-title ranking since each branch needed to set two variables at once (D3).

**Section E (Loops)** covers all three loop types: a basic `LOOP...EXIT WHEN` for the tuition calculator (E1), a `WHILE` loop driven by an explicit cursor for the department salary report (E2), and a numeric `FOR` loop over a fixed ID range for the academic performance table (E3), with a nested `BEGIN...EXCEPTION` block to skip any student ID that doesn't exist.

**Section F (Combined)** pulls B through E together into one block: `%ROWTYPE` for the profile, IF/ELSIF for service status, CASE for pay grade, and a `FOR` loop over a cursor-style subquery to summarize the employee's department.

**Section G (SQL)** reproduces E2's numbers with a single aggregate SQL query instead of a loop — see the comparison at the end of the PDF for which approach I'd actually use.

### Why joining EMPLOYEES and COURSES to DEPARTMENTS in one query gives wrong counts

Joining both EMPLOYEES and COURSES to DEPARTMENTS in the same query creates a row for every *combination* of matching employee and course, not one row per employee and one row per course. If a department has 5 employees and 3 courses, that join produces 15 rows for it, so `COUNT(employee_id)` and `COUNT(course_id)` both get inflated to 15 instead of the correct 5 and 3. That's why A1(a) uses a `LEFT JOIN` for employees and a separate correlated subquery for the course count — keeping the two counts independent instead of letting them multiply against each other.

## What I Learned

- `%TYPE` and `%ROWTYPE` remove the need to guess or hardcode a column's data type, and `%ROWTYPE` in particular made Section F much shorter than declaring nine separate employee variables would have.
- `DBMS_OUTPUT.PUT_LINE` can't print a BOOLEAN directly — it has to be converted to a string first (B1).
- A searched CASE *statement* (as opposed to a CASE *expression*) can run multiple statements per branch, which is what let D3 set both a rank number and a rank title in one WHEN.
- A `WHILE` loop needs an explicit `FETCH` before the loop starts and another at the end of each iteration — forgetting the second one causes an infinite loop, since `%FOUND` never updates.
- `CONTINUE` inside a loop's exception handler is a clean way to skip a missing row (E3) without wrapping the whole loop body in extra IF logic.
- A join across two unrelated one-to-many relationships multiplies rows instead of summing them — the exact issue explained above for A1.

## Challenges

- The biggest one wasn't really PL/SQL at all — my first batch of screenshots only showed "PL/SQL procedure successfully completed" with none of the actual `DBMS_OUTPUT` text. SQL Developer has a separate "Enable DBMS Output" toggle for the output panel, and it isn't enough to put `SET SERVEROUTPUT ON` in the script if that panel isn't listening. I had to open the Dbms Output panel, enable it for my connection, and re-run every block.
- Related to that: I was using the single green "Run Statement" button, which only runs the statement under the cursor. For an anonymous block that meant only the `BEGIN...END` part executed and the `DECLARE` section was skipped entirely, which threw `PLS-00201: identifier must be declared` errors on every variable. Selecting the whole block (`DECLARE` through the trailing `/`) and running it as a script fixed it.
- I also caught myself with a duplicated screenshot — E2's output panel still showed E1's code and results because I hadn't re-run E2 after fixing the output panel issue. Re-running each block individually and checking the output matched the code on screen before screenshotting it caught this.
- Getting E2's WHILE loop to produce numbers that actually matched A1(a)'s Computer Science row took care with the fetch/loop structure — it's easy to either double-count the last row or skip it depending on where the second `FETCH` is placed relative to `%FOUND`.
