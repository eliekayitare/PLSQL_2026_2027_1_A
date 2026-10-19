# Assignment 3: Cursors and Advanced Data Processing

## Students
- David Iyera — ID: 28055
- Didace Rutaro Ngabonziza — ID: 26591

Course: INSY 8311 – Database Development with PL/SQL

## Files
- `26591_28055_assignment3.sql` — commented SQL/PL/SQL solutions for Sections A–G.
- `26591_28055_assignment3.pdf` — report with every query/block, its approach, lessons learned and challenges. Each task's "Output (estimated)" panel currently shows a Python-simulated sample output (not a live capture) — replace each one with a real screenshot before submitting (see step 8 below).
- `README.md` — this file.

## Requirements
- Oracle Database with the `XEPDB1` pluggable database.
- The lecturer schema containing `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS` (50 students, 15 courses, 75 enrollments, 40 employees, 6 departments), the same schema used for Assignments 1 and 2.
- An Oracle SQL client such as SQL Developer or SQL*Plus.

## How to run
1. Clone the class repository and switch to branch `26591_28055_assignment3`.
2. Connect as the lecturer user to service `XEPDB1`.
3. Run `SET SERVEROUTPUT ON;` before executing anything (the script also sets it at the top).
4. Open `26591_28055_assignment3.sql` in your SQL client.
5. Run each task in order, one block (statement up to its trailing `/`) at a time, so the numbered task headers in the output stay easy to match against the script.
6. Section B (B1, B2) and Section F (F1) change data but each block ends with its own `ROLLBACK`, so re-running the whole script, or running it against the shared lab schema, is always safe — no task leaves the data changed for the next one.
7. Section E (Task E1) is written as four separate anonymous blocks, one per `v_report` value (`HONOURS`, `PROBATION`, `NEW_INTAKE`, and an unrecognized value), so all four required outputs can be captured by running each block in turn.
8. Record each block's real output as you go, and replace that task's green "Output (estimated)" panel in the PDF with a screenshot of what it actually printed on this schema.

## Notes on specific tasks
- **A1**: a Python simulation against a representative 50-student sample (same shape as the lab schema) returned 12 students with an average score of 85 or above. This is an **estimate**, not a live result — run the query against your real XEPDB1 schema and update this count with the real number before submitting.
- **A2**: this task runs one `SELECT INTO` round trip per course (two queries × 15 courses = 30 queries) because a numeric `FOR` loop has no way to read more than one row per iteration — that is the Chapter 2 limitation the task is pointing at. A cursor FOR loop over a single query that joins `COURSES` to a `COUNT` of `ENROLLMENTS` (grouped by course), the same technique used in Task D1/G1 of this assignment, would return every course's figures in one pass instead of thirty.
- **B1/B2/F1**: all three end with `ROLLBACK`; the comment at each block explains what a `COMMIT` would have done instead (made the change permanent).
- **E1**: run all four blocks and keep all four outputs for the report, as the task requires.

## Verification
Before submitting, re-run the full script against a clean copy of the lab schema and confirm every block compiles and produces output with no unhandled errors, consistent with the Ground Rules in the assignment brief.
