# INSY 8311 – Assignment 1: SQL Mastery

SQL script for the XEPDB1 schema (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS), run as the LECTURER user.

## Files

- `assignment1_draft.sql` – all queries, organized by section (A–F)
- `assignment1_report.pdf` – approach, what I learned, challenges, and what I'd improve
- `README.md` – this file

## Requirements

- Oracle Database XE (21c or later), with the XEPDB1 pluggable database
- A LECTURER user with access to the STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, and DEPARTMENTS tables
- Either SQL Developer, SQL*Plus, or another Oracle SQL client

## How to Run

1. **Connect to the database.**
   Open SQL Developer (or SQL*Plus) and connect using the LECTURER credentials, pointing at the XEPDB1 service:
   ```
   sqlplus LECTURER/<password>@localhost:1521/XEPDB1
   ```

2. **Confirm the tables exist.**
   Before running the script, check the five tables are present and populated:
   ```sql
   SELECT table_name FROM user_tables;
   ```

3. **Open the script.**
   Load `assignment1_draft.sql` in SQL Developer (File → Open), or, in SQL*Plus, run:
   ```
   @assignment1_draft.sql
   ```

4. **Run it section by section (recommended).**
   The script is split into clearly labeled sections (A–F). Rather than running the whole file at once, highlight and execute one statement at a time (Ctrl+Enter in SQL Developer) so you can check each result before moving to the next — this matters especially for Section E, since it contains an UPDATE and a DELETE.

5. **Preview before deleting (Section E3).**
   The script includes a SELECT with the same WHERE conditions as the DELETE that follows it. Run that SELECT first and check the rows it returns before running the DELETE — this is intentional, not optional.

6. **Commit or roll back changes.**
   Section E makes real changes (ALTER TABLE, UPDATE, DELETE). After reviewing the results, either:
   ```sql
   COMMIT;
   ```
   to keep the changes, or
   ```sql
   ROLLBACK;
   ```
   to undo them if something looks wrong.

7. **Check the view.**
   Section E4 creates the `honor_roll` view. Confirm it works with:
   ```sql
   SELECT * FROM honor_roll;
   ```

## Notes

- All date comparisons use ANSI date literals (e.g. `DATE '2024-01-01'`) so they aren't affected by the session's NLS date format.
- Running the whole script top to bottom works too, but running it in sections makes it easier to catch a wrong intermediate result before it affects a later query.
