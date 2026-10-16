# INSY 8311 – Assignment 3: Cursors and Advanced Data Processing

**Course:** INSY 8311 – Database Development with PL/SQL, Adventist University of Central Africa (AUCA)

**Group members**

| Student | ID |
|---|---|
| KEZA NTIRIVAMUNDA Belyse | 28953 |
| MUTAMU KEZA Belinda | 28774 |

**Branch:** `28953_28774_assignment3`

## Contents of the `Assignment3` folder

| File | Purpose |
|---|---|
| `28953_28774_assignment3.sql` | All queries and PL/SQL blocks (tasks A1 to G1), each with a comment header and explanatory comments |
| `28953_28774_assignment3.pdf` | Report: every query/block, a screenshot of its output, the approach, lessons learned and challenges |
| `README.md` | This file |

## Tasks covered

| Section | Task | Topic |
|---|---|---|
| A | A1 | Plain SQL: graded students with average score ≥ 85, ranked with `RANK()` |
| A | A2 | PL/SQL fundamentals without cursors: numeric `FOR` loop, `SELECT INTO`, `CASE`, `IF` counters |
| B | B1 | Implicit cursor: `SQL%FOUND`, `SQL%ROWCOUNT` |
| B | B2 | Implicit cursor: `SQL%NOTFOUND` (run twice), why `SQL%ISOPEN` is always FALSE |
| C | C1 | Explicit cursor: `OPEN` / `FETCH` / `CLOSE` with `%ROWTYPE` |
| C | C2 | Cursor attributes: `%ISOPEN`, `%ROWCOUNT` |
| D | D1 | Parameterised cursor + cursor `FOR` loop (course roster) |
| D | D2 | Nested cursors, two parameters (staff above department average) |
| E | E1 | Cursor variable (`SYS_REFCURSOR`), run for 4 report types |
| F | F1 | `FOR UPDATE OF` + `WHERE CURRENT OF` (score curve for course 101) |
| G | G1 | Combined challenge: Computer Science course performance report |

## Prerequisites

- Oracle Database XE with the `XEPDB1` pluggable database
- The lab schema installed under the **lecturer** user: `STUDENTS` (50 rows), `COURSES` (15), `ENROLLMENTS` (75), `EMPLOYEES` (40), `DEPARTMENTS` (6)
- Oracle SQL Developer (or SQL*Plus)

## How to run the `.sql` file

1. Open SQL Developer and connect to `XEPDB1` as the **lecturer** user.
2. Open `28953_28774_assignment3.sql` (File → Open).
3. Make sure the **DBMS Output** panel is visible (View → DBMS Output) and click the green "+" to enable output for your connection. The script also runs `SET SERVEROUTPUT ON` at the top.
4. To run everything, press **F5 (Run Script)**. Each block ends with `/`, so SQL Developer executes them one after another.
5. To get one screenshot per task, highlight a single block (from its `-- TASK` header down to its closing `/`) and press **F5**. Output appears in the *Script Output* and *DBMS Output* panels.
6. **Task E1** must be run four times. Change the line `v_report VARCHAR2(20) := 'HONOURS';` to `'HONOURS'`, `'PROBATION'`, `'NEW_INTAKE'` and `'SOMETHING_ELSE'` in turn, running the block after each change.
7. **Task B2** has two separate blocks (Run 1: student 1050 / course 999, Run 2: student 1050 / course 105). Run each one.
8. Tasks that change data (B1, B2, F1) end with `ROLLBACK`, so the database is unchanged after every run and the tasks can be re-run in any order.

## Answers required by the assignment

### A1 – Number of students returned

The A1 query returned **[FILL IN: number of rows returned by A1] students**.

### A2 – Why this approach runs one query per course

The loop runs `SELECT INTO` twice for every course (one to read the course row, one to count its enrollments), so 15 courses cause 30 separate queries, each needing its own context switch between the PL/SQL and SQL engines. A single explicit cursor, or a cursor `FOR` loop, over one `JOIN` / `GROUP BY` query (courses `LEFT JOIN` enrollments, grouped by course) would fetch all the same figures in one pass, which is more efficient.

## Design notes

- Every explicit cursor that is opened is also closed, including in the `EXCEPTION` section when an error occurs (`IF cursor%ISOPEN THEN CLOSE ...`).
- Every `FETCH` loop has `EXIT WHEN cursor_name%NOTFOUND`.
- Fetched rows are received in `%ROWTYPE` records or `%TYPE` variables. `SELECT INTO` is only used for queries that return exactly one row (primary-key lookups and aggregates).
- Figures such as averages are calculated, not typed in. Only IDs and names given in the task statements are hard-coded.
- In G1 the inner cursor is read twice per course: the first pass computes the totals and the average, and a second pass lists the students below that average (the average is only known after the first pass).

## Git workflow used

```bash
git checkout -b 28953_28774_assignment3
# add the Assignment3 folder with the .sql, .pdf and README.md
git add Assignment3/
git commit -m "Add Assignment 3: cursors and advanced data processing"
git push -u origin 28953_28774_assignment3
```

Work was done only on this branch. Nothing was pushed to `main` and no pull request was opened.
