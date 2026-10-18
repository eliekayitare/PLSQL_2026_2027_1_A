# INSY 8311 - Assignment 3: Cursors and Advanced Data Processing

**Students:** Rugema Bill Gates (28293) & Karengera Fred (28372)
**Branch:** `28293_28372_assignment3`

## Contents

- `28293_28372_assignment3.sql` — all tasks (A1–G1), each block preceded by a
  `TASK` comment header naming the task and both students.
- `28293_28372_assignment3_report.pdf` — every query/block with a screenshot of
  its actual output from SQL Developer, the technique used, and a short notes
  box per task for our own observations.

## How to run this

1. Connect to the `XEPDB1` schema as the `lecturer` user in SQL Developer, on
   the standard install (50 students, 15 courses, 90 enrollments, 40
   employees, 6 departments).
2. Open `28293_28372_assignment3.sql` in a worksheet.
3. Run `SET SERVEROUTPUT ON;` once per session — every PL/SQL task prints
   through `DBMS_OUTPUT.PUT_LINE`, so nothing shows without it.
4. Run each task's block individually (highlight the block and press the
   PL/SQL "Run Statement" button, or `Ctrl+Enter`), top to bottom, in the
   order they appear: A1, A2, B1, B2 (twice — two separate blocks are in the
   file for the two required test values), C1, C2, D1, D2, E1 (four separate
   blocks, one per report type), F1, G1.
5. **B1, B2, and F1 change data** and each ends with its own `ROLLBACK`, so
   the schema is back to the install state after each one finishes — re-run
   them as many times as needed without side effects.
6. E1's four blocks are independent — run them in any order, or just the ones
   you want to re-check.
7. G1 is the longest-running block since it opens a second cursor for every
   Computer Science course twice (once for stats, once for the below-average
   list) — this is intentional per the task spec, not a bug.

## Notes on technique choices

- **A2**: label assignment uses `CASE`, counting uses `IF/ELSIF`, per the task's
  split between the two.
- **C1, G1 (pass 1)**: totals/averages are accumulated with running variables
  inside the loop rather than a second `AVG()`/`COUNT()` query, as required.
- **D1, D2, G1**: each uses a parameterized cursor once, re-driven by a loop
  or procedure call per input (course/department), instead of writing the
  same cursor three or six times.
- **G1**: the inner cursor is declared once and used in two separate cursor
  FOR loops per course (first pass for stats, second pass for the
  below-average list), since the course average isn't known until the first
  pass finishes.
