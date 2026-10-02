# INSY 8311 - Assignment 2: PL/SQL Fundamentals

**Student:** Cedrick Rukundo
**Student ID:** 27946
**Group:** A
**Branch:** 27946_cedrick_rukundo_assignment2

## Files in this folder

| File | What it is |
|---|---|
| `27946_cedrick_rukundo_assignment2.sql` | All my queries and PL/SQL blocks, from A1 to G1, each with a comment header and comments explaining the code. |
| `27946_cedrick_rukundo_assignment2.pdf` | My report, with every query and block, a screenshot of its output, and what I got. |
| `README.md` | This file: my approach, what I learned, the challenges I had and how I tested my code. |

## How to run my code

1. Connect to SQL Developer as the `lecturer` user (hostname `localhost`, port `1521`, service name `XEPDB1`).
2. Make sure the tables have the data from the installation guide: 50 students, 15 courses, 75 enrollments, 40 employees and 6 departments.
3. Open `27946_cedrick_rukundo_assignment2.sql`. The first line is `set serveroutput on`, so the DBMS_OUTPUT lines will show.
4. Press **F5** to run the whole file, or click inside one block and press **Ctrl + Enter** to run just that one.

My blocks only read data. None of them change the tables, so the file can be run as many times as you want.

## My approach

I did the tasks in order, one at a time. For each one I first read the task carefully to see which construct it wanted (%TYPE, %ROWTYPE, a searched CASE, a WHILE loop, and so on), because the rules say using a different construct only gets partial credit.

Before writing a block, I looked at the actual rows it would use. For example, I checked that course 110 has 20 seats and that John (employee 1) has a commission of 0.05. That way I knew what the answer should be before running my code, and I could tell straight away if my block was wrong. The checking queries I used are at the end of my .sql file.

Most of my blocks follow the same pattern: SELECT INTO to get the data, IF or CASE to make the decision, and DBMS_OUTPUT.PUT_LINE to print the result. For the loops I kept a running total or counter and printed the summary after the loop ended.

I used %TYPE and %ROWTYPE for every variable that holds a column value, so I never had to guess the size of a column. I only used plain types for things I calculate myself, like counters and totals.

For the reports that had a sample output (B1, E1, E2, E3 and F1), I copied the layout line by line, including the commas in the money values.

### Why joining EMPLOYEES and COURSES together gives wrong counts (A1)

If I join both EMPLOYEES and COURSES to DEPARTMENTS in the same query, every employee row is matched with every course row of that department. For Computer Science that is 16 employees x 10 courses = 160 rows, so each salary is added 10 times and each course is counted 16 times. That is why I joined only EMPLOYEES and counted the courses with a separate correlated subquery.

## What I learned

- **PL/SQL still depends on good SQL.** Every block starts with a SELECT. If that SELECT is wrong, the whole block is wrong, no matter how good the IFs and loops are.
- **%TYPE and %ROWTYPE are really useful.** With %ROWTYPE I could get a whole employee row with one `SELECT *` and read any column with a dot, like `v_emp.salary`.
- **Searched CASE vs simple CASE.** A simple CASE compares one value against a list (like the department names in D2). A searched CASE lets each WHEN have its own condition, which I needed for ranges like grades and GPA.
- **The order of conditions matters.** In D1 I had to check for a NULL score first. If I put it last, a NULL score would fail every other check and fall into the ELSE as an F.
- **How a WHILE loop works with a cursor.** The first FETCH has to happen before the loop, so `%FOUND` has something to check, and the next FETCH has to be the last line inside the loop, or the loop never ends.
- **DBMS_OUTPUT can't print a BOOLEAN.** In B1 I had to use an IF to print TRUE or FALSE as text.
- **Formatting numbers with TO_CHAR.** `FM` removes the space Oracle puts in front of the number, and the format has to be big enough for the number, or Oracle prints `####` instead.
- **SQL and PL/SQL can give the same answer.** G1 gives the same figures as my E2 loop in one short query. For simple reports I would use SQL, and I would use PL/SQL when each row needs its own logic or a custom report layout.

## Challenges I faced

- **My data had changed after Assignment 1.** Assignment 1 had deleted 5 enrollments and raised the Engineering salaries, so I only had 70 enrollments instead of 75. I had to drop the tables and run the setup script from the installation guide again before starting.
- **E3 needed a second CASE.** At first I used IF/ELSIF for the course load, but the task asked for a second CASE, so I changed it to follow the rules.
- **The numbers didn't match the sample layout.** My first version of E1 and F1 printed `450000` and `80000` instead of `450,000` and `80,000`. I fixed it with `TO_CHAR(..., 'FM9,999,999')`. I also learned that `'999,999'` is too small for totals over a million, like the Computer Science salary bill.
- **F1 printed "7" instead of "7.0".** `ROUND(v_years, 1)` drops the zero, so I used `TO_CHAR(v_years, 'FM990.0')` to always show one decimal.
- **G1 gave me error ORA-00937.** I tried to get the top earner's name with a subquery in the same SELECT as COUNT and SUM, but Oracle does not allow a plain column like `first_name` next to those functions without a GROUP BY. I solved it with `KEEP (DENSE_RANK LAST ORDER BY salary)`, which keeps the name from the row with the highest salary.
- **The G1 output was too wide for a screenshot.** The name column took about 100 characters, so the first column was cut off. I ran it with Ctrl + Enter to get the Query Result grid, which is much smaller.

## How I tested my code

1. **Checked the data first.** After resetting the tables, I counted the rows (50, 15, 75, 40 and 6) to make sure my data matched the installation guide.
2. **Looked at the rows each task uses.** I ran checking queries on the courses, employees, students and enrollment that the tasks use, and worked out the expected answers by hand. For example: 10 students out of 25 seats in C2 is less than half, so the status had to be "Open".
3. **Ran each block on its own.** I ran every block separately with `SET SERVEROUTPUT ON` and compared the output with my expected answer before moving on.
4. **Compared answers with each other.** My E2 totals (16 employees, RWF 1,147,000, average 71,687.50) match the Computer Science row of A1(a), and G1 gives the same numbers as E2. Since three different methods give the same result, I am confident they are right.
5. **Checked the sample layouts.** The first two rows of E3 match the sample exactly (Alice: Magna Cum Laude, Full Load and Bob: Satisfactory, Normal Load), and B1 matches its sample line by line.
6. **Ran the whole file at the end.** I ran the complete .sql file with F5 and every block finished with "PL/SQL procedure successfully completed" and no errors.

All the outputs with screenshots are in my PDF report.

## What I would do better with more time

- In E1 I move to the next course with `v_id := v_id + 1`, which works because the course IDs have no gaps. If a course was deleted, the loop would stop early, so a cursor ordered by course_id would be safer.
- In E2 and G1, if two people had the same top salary, only one name would be shown. In a real system I would need to decide how to show a tie.
- I would add test rows (like a department with no employees and no courses) to make sure my blocks handle unusual cases, then remove them with ROLLBACK.
