# Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)

**Course:** INSY 8311 - Database Development with PL/SQL
**Student:** Numuhire Michelle
**ID:** 29131
**Branch:** `29131_numuhire_michelle_assignment2`

## What is in this folder

| File | What it is |
|---|---|
| `29131_numuhire_michelle_assignment2.sql` | All my queries and anonymous blocks (Tasks A1 to G1), each with a comment header and comments explaining the code |
| `29131_numuhire_michelle_assignment2.pdf` | My report: every query and block, how I tested it, and the screenshot of its output |
| `README.md` | This file |

## How to run it

1. Log in to SQL Developer as the `lecturer` user on `XEPDB1` (the schema from the install and configuration guide).
2. Open the `.sql` file.
3. Run `SET SERVEROUTPUT ON` first, then run the tasks one by one (I ran them with Run Script, F5).

## My approach

I worked through the assignment in the same order as the sections, because each section builds on the one before it.

- **Section A (SQL recap).** For A1(a) I started from `DEPARTMENTS` and used a `LEFT JOIN` to `EMPLOYEES`, so departments without employees still show up with 0. The number of courses is a correlated subquery. For A1(b) I used `GROUP BY` and `HAVING`.
- **Section B (variables).** I used `%TYPE` and `%ROWTYPE` for every variable that holds a column value, instead of guessing data types. In B1 I converted the `BOOLEAN` to text with a `CASE` before printing it.
- **Section C (IF).** I wrote a single `IF / ELSIF / ELSE` chain per question so only one message prints. In C2 I check the "FULL" case first so a full course can never be labelled "Almost full".
- **Section D (CASE).** I used a searched `CASE` for D1 and D3, and a simple `CASE` for D2, because that is what each task asked for. I used a `CASE` expression inside `PUT_LINE` in D2.
- **Section E (loops).** E1 uses a basic `LOOP ... EXIT WHEN`, E2 uses a cursor with a `WHILE` loop, and E3 uses a numeric `FOR` loop from 1001 to 1010.
- **Section F (combined).** F1 uses everything together in one block, following the four steps of the task. The pay grade ranges I designed are written in a comment inside the block.
- **Section G.** G1 returns the same figures as E2 with a single plain SQL query.

I avoided hardcoding values I could get from the database. For example, E2 counts the Computer Science employees with a cursor and does not use a number I typed myself. Only the IDs given in the task statements are written directly.

## A1: why joining EMPLOYEES and COURSES in the same query gives wrong counts

If I join both `EMPLOYEES` and `COURSES` to `DEPARTMENTS` in one query, every employee row of a department gets paired with every course row of that department. A department with 5 employees and 3 courses becomes 15 rows, so `COUNT` and `SUM` are repeated and come out too big. That is why I used a `LEFT JOIN` for employees and a correlated subquery for the course count, so each one is calculated on its own.

## How I tested

- Before running a block, I worked out the result I expected by reading the `INSERT` statements in the setup guide. After running it, I compared the output with my expectation.
- I changed some inputs on purpose to make the other branches run. For example, I changed the credits in B1 to see the `FALSE` case and tested the NULL score in D1, then I put the original values back.
- I checked tasks that must agree with each other. The E2 report has to match the Computer Science row of A1(a) (16 employees, total salary bill 1,147,000, average 71,687.50). The G1 query has to match E2.
- I checked the edge cases: a department with no employees (English) in A1, a student ID that does not exist in the E3 loop, and the loop limit in E1.
- Every block was run with `SET SERVEROUTPUT ON` and compiled without errors. The screenshots of the real outputs are in the PDF report.

## Lessons I learned

- `%TYPE` and `%ROWTYPE` save time and prevent mistakes. I do not have to remember if a column is `NUMBER(5,2)` or `VARCHAR2(50)`.
- `DBMS_OUTPUT` cannot print a `BOOLEAN`, so it has to be converted to text first.
- The order of the conditions matters a lot in `IF` and `CASE`. A `NULL` score must be checked first in D1, and the "FULL" test must come first in C2, otherwise the wrong branch can win.
- A `CASE` statement in PL/SQL raises an error if no branch matches and there is no `ELSE`, which is different from a `CASE` expression in SQL that just returns `NULL`.
- With a cursor and a `WHILE` loop, the first `FETCH` has to happen before the loop and the next `FETCH` at the end of each pass. If I forget one of them, the loop either never runs or never stops.
- Doing the same report in PL/SQL (E2) and in SQL (G1) showed me that SQL is shorter and faster when I only need totals. I would keep loops for work that really needs row by row logic.

## Challenges I faced

- **Joining two tables to the same department.** At first my idea for A1(a) was to join both tables, and the numbers were obviously too high. Understanding why led me to the correlated subquery.
- **The `NULL` values.** Commission in C1 and the score in D1 can be `NULL`, and arithmetic or comparisons with `NULL` give `NULL` or an unexpected branch. I needed `NVL` and a `NULL` check before the other conditions.
- **Number formatting.** Getting values like `85,000` and `89,250.00` to print without extra spaces or a trailing decimal point took some trial and error with the `FM` format model in `TO_CHAR`.
- **Connecting to the right database.** The guide mentions SID `XE` for the SQL Developer connection, but the `lecturer` user lives in `XEPDB1`. When the connection failed I switched to the service name `XEPDB1`.
- **Following the Git rules.** I had to remember to work only on my own branch, commit in small steps, and never push to `main`.

## Git workflow I followed

1. Cloned the class repository (no fork, no personal repository).
2. Created my branch `29131_numuhire_michelle_assignment2`.
3. Worked only on that branch and made small commits with clear messages.
4. Pushed the branch to the remote. I did not push to `main` and did not open a pull request.
