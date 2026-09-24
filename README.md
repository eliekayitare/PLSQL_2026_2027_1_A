# PL/SQL Assignment 1 — MUTAMU KEZA Belinda (28774)

This repository contains SQL queries answering Assignment 1, organized into three sections:

- **Section A** — Filtering, Sorting, and Expressions
- **Section B** — Aggregation and Grouping
- **Section C** — Joins

## Files

- `28774_MUTAMU_KEZA_Belinda_assignment1.sql` — all SQL queries for the assignment
- `PLSQL_Assignment1_Report.pdf` — approach, lessons learned, challenges, and improvements
- `README.md` — this file

## Requirements

- Oracle Database (tested with Oracle SQL syntax, e.g. `NVL`, `DATE` literals)
- A SQL client such as **SQL Developer**, **SQL*Plus**, or **DBeaver**

## Tables Expected

The queries assume the following tables already exist in the schema, with standard columns implied by the queries:

- `students` (student_id, first_name, last_name, email, gpa, enrollment_date, ...)
- `courses` (course_id, course_name, course_code, credits, department, instructor, ...)
- `enrollments` (student_id, course_id, score, ...)
- `departments` (department_name, budget, manager_id, ...)
- `employees` (employee_id, first_name, last_name, salary, department, manager_id, ...)

If these tables are not yet created and populated in your schema, create and seed them first before running the queries below.

## How to Run

1. **Open your SQL client** (e.g., SQL Developer) and connect to your Oracle database using your credentials.

2. **Open the SQL file**:
   - In SQL Developer: `File > Open`, then select `28774_MUTAMU_KEZA_Belinda_assignment1.sql`

3. **Run the queries**:
   - To run a single query, place your cursor inside it and press `Ctrl + Enter` (Windows) or `Cmd + Enter` (Mac).
   - To run the entire script, use `F5` or the "Run Script" button.

4. **Review the output**:
   - Each query is labeled with a comment (e.g., `-- A1`, `-- B2`, `-- C4`) matching the assignment's question numbers, so you can match results back to the question being answered.

5. **Optional — Run via command line (SQL*Plus)**:
   ```
   sqlplus username/password@database_name
   SQL> @28774_MUTAMU_KEZA_Belinda_assignment1.sql
   ```

## Notes

- Queries use standard Oracle functions (`NVL`, `ROUND`, `DATE '...'`) — if running on a different SQL dialect (MySQL, PostgreSQL), minor syntax adjustments may be needed.
- See `PLSQL_Assignment1_Report.pdf` for a full explanation of the approach taken for each question, along with reflections on what was learned and challenges faced.
