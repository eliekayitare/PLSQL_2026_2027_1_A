# Assignment 1: SQL Mastery

My Names: David Iyera  
Student ID: 28055  
Course: INSY 8311 - Database Development with PL/SQL

## Files

- `28055_david_iyera_assignment1.sql`: commented SQL solutions for sections A-F.
- `28055_david_iyera_assignment1_report.pdf`: report for the assignment.

## Requirements

- Oracle Database with the `XEPDB1` pluggable database.
- The lecturer schema containing `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS`.
- An Oracle SQL client such as SQL Developer or SQL*Plus.
- Permission to alter `STUDENTS`, update/delete data, and create the `HONOR_ROLL` view.

## How to run

1. Clone the class repository and switch to branch `28055_david_iyera_assignment1`.
2. Connect as the lecturer user to service `XEPDB1`.
3. Confirm the connection and schema before running the assignment:

   ```sql
   SELECT SYS_CONTEXT('USERENV', 'SERVICE_NAME') AS service_name,
          USER AS connected_user
   FROM dual;

   DESC students;
   DESC courses;
   DESC enrollments;
   DESC employees;
   DESC departments;
   ```

4. Open `28055_david_iyera_assignment1.sql` in the SQL client.
5. Run each statement in section order. Use **Run Script** if you want the result sets and row counts captured together.
6. Before E3, run its preview `SELECT` and record the rows returned. Only then run the matching `DELETE`.
7. Run E2 and E3 only against a disposable assignment database or after taking the required backup. They change data.
8. Run E1 once. If `ADVISOR_ID` already exists because it was added in an earlier session, skip E1 or reset the schema before rerunning.
9. Run the final `COMMIT` only after reviewing the E2/E3 results.
10. Complete the report with your actual row counts, outputs, errors, and corrections. Do not copy sample results from another database because the data may differ.

The supplied enrollment seed should be checked before running the assignment. In the pasted version, a few long `INSERT` statements are split around values such as `NULL`, `89.5`, `91.5`, and `92.0`. If those splits are present in your installation script, repair the affected statements first and confirm that all enrollment rows insert successfully.

## Verification checklist

Record the result of every task in the report. At minimum, check that A1, A4, B2, C4, and D4 return the expected type of rows; these tasks test filtering, date logic, outer joins, and missing data. Also record whether any statement needed correction in your environment.

## Important execution notes

- `CREATE OR REPLACE VIEW honor_roll` allows the view statement to be rerun safely.
- The new `advisor_id` column is not safe to add twice to the same table.
- The E2 salary update and E3 delete are persistent after `COMMIT`; verify the preview and affected row counts first.
- The honor-roll view contains students with GPA 3.7 or above. The view check returns the three requested columns.
