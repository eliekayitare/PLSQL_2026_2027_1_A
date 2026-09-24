# INSY 8311 – Assignment 1: SQL Mastery

This SQL script targets the XEPDB1 schema (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS) and is executed under the LECTURER account.

## Contents

- `assignment1_draft.sql` – every query in the assignment, grouped into sections A through F
- `assignment1_report.pdf` – write-up covering my approach, lessons learned, obstacles, and areas for improvement
- `README.md` – the document you're reading now

## Prerequisites

- Oracle Database XE, version 21c or newer, with the XEPDB1 pluggable database enabled
- A LECTURER account with permissions on the STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, and DEPARTMENTS tables
- Any Oracle SQL client — SQL Developer, SQL*Plus, or equivalent

## Running the Script

1. **Establish a connection.**
   Launch SQL Developer (or SQL*Plus) and log in with the LECTURER account against the XEPDB1 service:
   ```
   sqlplus LECTURER/<password>@localhost:1521/XEPDB1
   ```

2. **Verify the schema is populated.**
   Before executing anything, confirm all five tables exist and contain data:
   ```sql
   SELECT table_name FROM user_tables;
   ```

3. **Load the script.**
   Open `assignment1_draft.sql` through SQL Developer's File → Open, or in SQL*Plus run:
   ```
   @assignment1_draft.sql
   ```

4. **Execute statement by statement (recommended approach).**
   The script is broken into clearly marked sections (A–F). Instead of running the entire file at once, select and run one statement at a time (Ctrl+Enter in SQL Developer) so each output can be checked before proceeding — this is especially important in Section E, which contains both an UPDATE and a DELETE.

5. **Check before you delete (Section E3).**
   A SELECT using the exact same WHERE conditions as the subsequent DELETE is included in the script. Run that SELECT first and inspect the returned rows before executing the DELETE — this step is deliberate, not something to skip.

6. **Finalize or reverse the changes.**
   Section E performs actual modifications (ALTER TABLE, UPDATE, DELETE). Once you've reviewed the outcome, either lock in the changes with:
   ```sql
   COMMIT;
   ```
   or undo them if something's off with:
   ```sql
   ROLLBACK;
   ```

7. **Validate the view.**
   Section E4 builds the `honor_roll` view. Verify it's working correctly with:
   ```sql
   SELECT * FROM honor_roll;
   ```

## Additional Notes

- Every date comparison relies on ANSI date literals (e.g. `DATE '2024-01-01'`) so results don't depend on the session's NLS date format setting.
- Running the script from start to finish in one go will work, but executing it section by section makes it much easier to spot an unexpected intermediate result before it throws off a later query.