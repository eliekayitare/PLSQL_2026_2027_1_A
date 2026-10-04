# Assignment 2: PL/SQL Fundamentals

**Student:** Umubyeyi Alida | **ID:** 26459
**Environment:** Oracle Database 21c XE, Oracle SQL Developer

## Files
| File | Contents |
|---|---|
| `assignment2_plsql.sql` | Every query and PL/SQL block (Tasks A1 to G1), each with a header comment and inline comments |
| `Assignment2_Report_Umubyeyi_Alida_26459.pdf` | Each query/block followed by a screenshot of its output |
| `README.md` | This file |

## How to run
1. Install the schema from the install/config guide.
2. Open `assignment2_plsql.sql` in SQL Developer.
3. Run the whole script with **F5 (Run Script)**. `SET SERVEROUTPUT ON` is at the top so the DBMS_OUTPUT lines appear in the Script Output tab.

## Approach
I worked through the tasks in order, building each concept on the previous one.

- **SQL first (A1, G1).** I wrote the plain SQL queries before the PL/SQL so I had known-correct figures to check the blocks against. A1(a) starts from DEPARTMENTS and LEFT JOINs EMPLOYEES so departments with no staff still appear, with `NVL` turning empty totals into 0. The course count is a correlated subquery. A1(b) uses `GROUP BY` and `HAVING SUM(salary) > budget`. G1 uses conditional aggregation (`SUM(CASE ...)`) and `KEEP (DENSE_RANK FIRST ORDER BY salary DESC)` to get every E2 figure in one query.
- **Anchored data types (B, C, D).** Every variable that holds a column value is declared with `%TYPE` or `%ROWTYPE`, so the blocks keep working if a column's size or type changes. Each `SELECT INTO` is wrapped with a `NO_DATA_FOUND` handler.
- **Choosing the right construct.** I used each technique exactly where the task asked: IF/ELSIF/ELSE for the C tasks, a searched CASE *statement* in D1 and D3, a simple CASE in D2, and a CASE *expression* inside `PUT_LINE` for the D2 budget status.
- **Loops (E).** E1 uses a basic `LOOP ... EXIT WHEN` over an explicit cursor ordered by `course_id`, so a gap in the IDs cannot break it. E2 uses an explicit cursor with a priming fetch and `WHILE c_cs%FOUND`. E3 uses a numeric `FOR i IN 1001 .. 1010` loop with an inner block per student, so one missing ID would not stop the loop.
- **Combined challenge (F1).** One block that reuses all of the above: `%ROWTYPE` for the profile, IF/ELSIF/ELSE for service status, a CASE for pay grade, an IF for the raise rule and a cursor FOR loop for the department summary. Pay grades: 1 = below 50,000; 2 = 50,000–64,999; 3 = 65,000–79,999; 4 = 80,000–99,999; 5 = 100,000 and above.
- **Nothing hardcoded that could be derived.** Counts, totals, maximums and the B1 course name all come from SQL. Only the IDs given in the task statements are typed in.

## Cross-check: A1(a), E2 and G1
All three agree for Computer Science: **16 employees, total salary bill RWF 1,147,000, average RWF 71,687.50**. E2 and G1 also agree on 5 high earners, 4 low earners and Amy Professor as the highest paid (RWF 102,000).

## A1: Why EMPLOYEES and COURSES can't both be joined to DEPARTMENTS
Joining both tables in the same query creates one row for every employee–course pair in a department. Computer Science has 16 employees and 10 courses, so the join would produce 160 rows: the course count would show 160 instead of 10 and every salary would be added 10 times. Counting courses in a correlated subquery keeps the two counts independent, so both are correct.

## Lessons learned
- **GROUP BY lists columns, not aggregates.** Putting `SUM()` or `AVG()` in the `GROUP BY` clause raises ORA-00934; aggregates belong in the `SELECT` list or `HAVING`.
- **Joins multiply rows.** Joining two one-to-many tables to the same parent inflates counts and sums, which is why subqueries are sometimes the correct tool.
- **NULL needs explicit handling.** Comparisons with NULL are never true, so D1 checks `IS NULL` first, and `NVL` keeps sums and comparisons from silently returning NULL.
- **`%TYPE` and `%ROWTYPE` remove guesswork.** Anchoring variables to columns avoids size mismatches such as ORA-06502 (value too large).
- **The order of conditions matters.** In an IF/ELSIF chain or a searched CASE, the first true branch wins, so the bands have to be tested from highest to lowest (or the "FULL" case first in C2).
- **A WHILE loop over a cursor needs a priming fetch.** Without the fetch before the loop, `%FOUND` is NULL and the loop never runs.

## Challenges faced
- **ORA-00934 in A1(a).** I first added the aggregate expressions to the `GROUP BY` clause. Removing them, so only the plain columns were grouped, fixed it.
- **No output shown.** The blocks reported "PL/SQL procedure successfully completed" with nothing printed. Running with F5 (Run Script) with `SET SERVEROUTPUT ON` at the top made the output appear in the Script Output tab.
- **Enrollment 5 (D1).** The block printed "Enrollment 5 not found." because no enrollment row has that ID in my database. The exception handler kept the block from failing, but it showed me that the IDs in the task statement must be checked against the actual data.
- **Matching the sample layouts.** Number formats needed care: `FM999,999,990` removes the leading blank that `TO_CHAR` adds, and `FM990.0` gives the one-decimal years of service in F1.
