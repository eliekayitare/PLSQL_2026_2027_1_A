# Assignment 3 - Cursors and Advanced Data Processing
Kelly TUYISENGE (28417)

## How to run this file

1. Open Oracle SQL Developer and connect using the Lecturer connection.
2. The five tables from the lab setup must already exist: STUDENTS,
   COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS.
3. Open 28417_kelly_tuyisenge_assignment3.sql.
4. Run Task A1 with the plain green play button, since it is plain SQL
   with no DBMS_OUTPUT.
5. Run every other block with F5 (Run Script), since they are PL/SQL
   blocks that need SET SERVEROUTPUT ON to show their output.
6. For Task E1, change the line v_report VARCHAR2(20) := 'value'; between
   HONOURS, PROBATION, NEW_INTAKE, and an invalid value such as XYZ,
   re-running after each change, to see all four reports.
7. Tasks B1, B2, and F1 end with ROLLBACK, so running them does not
   permanently change the database.