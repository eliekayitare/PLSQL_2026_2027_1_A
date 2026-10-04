# Assignment 2 – PL/SQL Fundamentals
**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Melissa | **ID:** 28478  
**Date:** October 2026

---

## 1. Overview

This assignment is the first step into PL/SQL after Assignment 1 which focused on plain SQL. The tasks cover anonymous blocks, declaring variables with `%TYPE` and `%ROWTYPE`, pulling data from the database using `SELECT INTO`, making decisions with `IF/ELSIF/ELSE` and `CASE`, and repeating work with Oracle's three loop types: the basic `LOOP`, `WHILE`, and `FOR`. The final section combines all of these into one block.

---

## 2. Approach Used for Each Section

### Section A – SQL Recap

I wrote A1(a) first because its Computer Science totals also serve as a reference to verify the E2 output later. I used a `LEFT JOIN` on `EMPLOYEES` so that any department with no staff still appears in the result showing zero, as required. For the course count I chose a correlated subquery rather than a second join. The reason is that joining both `EMPLOYEES` and `COURSES` to `DEPARTMENTS` in the same flat query creates a cross-product between those two child tables — every employee row would pair with every course row for that department, inflating both counts. Keeping them separate avoids that problem entirely.

A1(b) was straightforward. I grouped by department and summed salaries, then used `HAVING SUM(salary) > budget` to keep only the departments that are over budget.

### Section B – Variables, %TYPE, %ROWTYPE

In B1 I declared four variables, assigned initial values, then handled the fact that `DBMS_OUTPUT.PUT_LINE` cannot accept a `BOOLEAN` argument directly. The fix is a short `IF` block that converts the boolean to the string `'TRUE'` or `'FALSE'` before printing.

In B2 every variable is anchored to its column with `%TYPE`. This is better practice than writing a fixed data type because if the column definition ever changes the variable stays in sync automatically without touching the code.

In B3 a single `employees%ROWTYPE` variable stores the entire row fetched for employee 22. `EXTRACT(YEAR FROM hire_date)` gives the hire year, and `TRUNC(MONTHS_BETWEEN(SYSDATE, hire_date) / 12)` gives the number of complete years of service.

### Section C – IF / ELSIF / ELSE

C1 checks four combinations of `commission_pct` and `salary`. I placed the `IS NOT NULL` branches first so they take priority. `NVL(commission_pct, 0)` is used in the earnings calculation so a NULL commission does not cause an arithmetic error.

C2 counts enrollments with a `SELECT COUNT(*)` into a variable and then compares that count against thresholds written as fractions of `max_students` (e.g. `v_max_students * 0.5`). Using fractions rather than hardcoded numbers keeps the logic general.

C3 uses `TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12)` exactly as the task specifies. There are two completely separate `IF` blocks: one for the age bracket and one for the enrollment year, because the task says "in a separate IF".

### Section D – CASE

D1 uses a **searched CASE** (`WHEN condition THEN value`) so each branch can cover a range. The `IS NULL` check comes first to avoid comparing NULL against a number, which would never match any range. The computed grade is then compared with the stored grade using a simple string equality check.

D2 uses a **simple CASE** (`CASE value WHEN literal THEN`) because each branch matches an exact department name string. The budget status uses a **CASE expression** placed directly inside `DBMS_OUTPUT.PUT_LINE` to show it can be used inline.

D3 uses two separate **searched CASE expressions** stored in variables — one for the rank number and one for the rank title. This is cleaner and syntactically correct compared to trying to put multiple assignment statements inside one CASE branch. The `LIKE` patterns handle the Developer/Engineer and Admin/Coordinator groups.

### Section E – Loops

**E1 (basic LOOP):** A `SELECT COUNT(*)` guard before each `SELECT INTO` prevents `NO_DATA_FOUND` if course IDs are not perfectly consecutive. The loop exits when total credits reach 15 or when no more courses exist. After the loop the average cost per credit is calculated by dividing total tuition by total credits.

**E2 (WHILE loop):** The explicit cursor is opened and the first row is fetched before the `WHILE` begins. The `WHILE c_cs%FOUND` condition then controls the loop. A second `FETCH` at the end of each iteration advances the cursor and updates `%FOUND` for the next check. The cursor is closed after the loop. I cross-checked the totals printed here against the Computer Science row from A1(a) to confirm they match.

**E3 (FOR loop):** The numeric `FOR v_id IN 1001..1010` loop is compact and automatically handles the start/end/increment. I wrapped the inner fetch in a `BEGIN/EXCEPTION/END` sub-block so that any student ID in the range that does not exist is silently skipped rather than crashing the whole block. `RPAD` pads the student name field to a fixed width so the output columns stay aligned.

### Section F – Combined Challenge

The block is divided into four clearly labelled steps matching the assignment. Step 3 uses a `FOR` loop with an inline cursor query so no separate `CURSOR` declaration is needed. The loop counts colleagues by excluding Tom's own `employee_id`, finds the department's highest salary, and counts how many colleagues earn more than Tom. `TO_CHAR(salary, '999,999')` formats the salary with thousands separators.

### Section G – SQL Equivalent

The G1 query uses `SUM(CASE WHEN ... THEN 1 ELSE 0 END)` to count the high and low earners in a single pass, and `MAX(...) KEEP (DENSE_RANK LAST ORDER BY salary)` to identify the highest-paid employee's name without a subquery. I ran this query and placed the output side by side with the E2 output in the pdf report to confirm the numbers are identical.

---

## 3. Testing Process

1. Connected to **XEPDB1** as the lecturer user in Oracle SQL Developer.
2. Ran `SET SERVEROUTPUT ON` at the start of every session.
3. Ran each block or query individually, checked the output in the Script Output panel, and compared it to what the task described or showed as a sample layout.
4. For A1(a) I checked that the Computer Science totals matched the E2 output (they do).
5. For E3 I confirmed the per-category counts at the bottom add up to the total students printed.
6. For F1 I manually verified the years-of-service figure against Tom's hire date, checked the pay grade against the salary band ranges written in the comment, and verified the raise condition.
7. For G1 I ran the SQL query and compared each column value against the E2 printed output line by line.

---

## 4. Challenges I Faced

**Printing BOOLEAN:** `DBMS_OUTPUT.PUT_LINE` does not accept a BOOLEAN argument. I solved this in B1 by using a short `IF` to set a `VARCHAR2` variable to `'TRUE'` or `'FALSE'` before printing.

**Basic LOOP with non-consecutive IDs:** In E1 there is no built-in way to detect the end of the course table when looping by ID. I added a `SELECT COUNT(*)` check before each fetch so the loop exits cleanly when a course ID does not exist, instead of crashing with `NO_DATA_FOUND`.

**CASE expression vs CASE statement:** Oracle has two syntactic forms. The statement form (`CASE ... END CASE;`) executes multiple statements per branch but cannot be used inside an expression. The expression form (`CASE ... END`) returns one value and can be used inside an assignment or `PUT_LINE`. In D3 I needed to set two variables so I used two separate CASE expressions rather than one statement trying to do both assignments in one branch.

**Column alignment in E3:** Without padding, the GPA and performance columns shifted depending on how long each student's name was. Using `RPAD(name, 17)` fixed the alignment.

**Highest-paid name in G1:** A plain `MAX(first_name)` would return the alphabetically last name, not the name belonging to the highest salary. `MAX(...) KEEP (DENSE_RANK LAST ORDER BY salary)` retrieves the correct name.

---

## 5. Lessons Learned

- `%TYPE` and `%ROWTYPE` make blocks more resilient. Hardcoding a data type means the code can silently break if the schema changes; anchored types cannot.
- An explicit cursor with a WHILE loop is the right tool when you need to control the fetch-check cycle manually and keep state across rows. For simple iteration a `FOR ... IN cursor` is cleaner.
- Plain SQL almost always beats PL/SQL for pure aggregation. The G1 exercise showed this clearly: one SQL query replaced an entire WHILE loop block and runs faster because Oracle executes it as a single set operation.
- Writing the exit condition before the increment in a basic LOOP prevents an off-by-one where the loop runs one extra iteration.
- Inline comments explaining *why* a design decision was made (not just what the code does) made reviewing and debugging my own blocks much faster.
