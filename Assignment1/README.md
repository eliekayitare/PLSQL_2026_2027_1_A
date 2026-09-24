# Assignment 1 – SQL Mastery

## Database Environment

- Database: Oracle Database
- Tool: Oracle SQL Developer
- Schema/User: ALAA

## How to Run the SQL Queries

1. Open Oracle SQL Developer.

2. Connect to the Oracle database using the `ALAA` user/schema.

3. Open the SQL file:
   `28530_alaa_balhusn_assignment1.sql`

4. Make sure the required tables have already been created:
   - STUDENTS
   - COURSES
   - ENROLLMENTS
   - EMPLOYEES
   - DEPARTMENTS

5. Run the queries in the order they appear in the SQL file.

6. Execute sections A1–A4 first. These queries perform basic
   SELECT, filtering, CASE, and sorting operations.

7. Execute sections B1–B5. These queries use aggregate functions,
   grouping, and HAVING.

8. Execute sections C1–C5. These queries use different types of
   JOINs to combine information from the database tables.

9. Execute sections D1–D4. These queries use subqueries, including
   correlated subqueries and IN.

10. Execute E1 before the other E tasks because E1 changes the
    STUDENTS table by adding the `advisor_id` column and its
    foreign key.

11. Execute E2 to update the salaries of employees in the
    Engineering department. Run `COMMIT` after the update.

12. Before running E3, execute the SELECT statement provided before
    the DELETE statement to check which records will be deleted.
    Then run the DELETE statement and `COMMIT`.

13. For E4, create the `HONOR_ROLL` view and then run the SELECT
    statement to display the records in the view.

14. F1 is an optional bonus task. Run it after completing the
    required tasks.

## Query Sections

- A1–A4: Basic SQL queries
- B1–B5: Aggregate functions and grouping
- C1–C5: Joins
- D1–D4: Subqueries
- E1–E4: Table modification, update, delete, and view
- F1: DENSE_RANK bonus

## Important Notes

- Run the queries in the order provided in the SQL file.
- Check the results displayed in the Results panel after executing
  each query.
- E2 and E3 modify database data, so the COMMIT statement should
  be executed after the changes.
- E4 requires the user to have the `CREATE VIEW` privilege.
- F1 is optional and does not affect the required tasks.