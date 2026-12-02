
 AUCA Registrar Module – Assignment 4

Course: INSY 8311 – Database Development with PL/SQL  
Student ID: 28838  
Student Name: Iragena Liliane  
Project: AUCA Registrar Module – Procedures and Functions

 1. Project Description

This project implements an AUCA Registrar Module using Oracle PL/SQL.

The module manages student enrollment, score recording, GPA calculation, course capacity checking, registrar activity logging, and course reporting.

 2. Project Files

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Creates the registrar log table and sequence and checks the existing database structure. |
| `02_functions.sql` | Contains standalone functions for grades, student names, seats left, averages, and enrollment eligibility. |
| `03_procedures.sql` | Contains procedures for logging, score rounding, student enrollment, score recording, and GPA recalculation. |
| `04_batch_and_reports.sql` | Contains batch GPA recalculation and course reporting procedures. |
| `05_registration_day_test.sql` | Simulates registration day operations and verifies the module using a rollback. |

 3. Business Rules Implemented

The module implements the following business rules:

1. Only active students can enroll.
2. A student cannot enroll in the same course more than once.
3. Course enrollment cannot exceed the maximum capacity.
4. Students enrolling in 500-level courses must have a GPA of at least 3.00.
5. Scores must be between 0 and 100 and are rounded to the nearest 0.5.
6. Letter grades are assigned according to the score.
7. GPA is recalculated using graded enrollments and rounded to two decimal places, with a maximum of 4.00.
8. Registrar activities are recorded in `REGISTRAR_LOG`.
9. Stored functions and procedures do not execute COMMIT or ROLLBACK.

 4. Testing and Results

The registration day test simulated seven enrollment requests.

Results included:

- One successful enrollment.
- Six rejected enrollment requests.
- Two successfully recorded scores.
- Two rejected score requests.
- GPA recalculation for students 1001 and 1010.
- A Computer Science course report covering 10 courses.
- Registrar log verification.
- Verification that all 11 functions and procedures were VALID.

The test completed successfully and executed ROLLBACK.

The final verification showed zero test log rows after rollback. The database contained 78 enrollments after rollback.

 5. Technologies Used

- Oracle Database
- PL/SQL
- Oracle SQL Developer
- Visual Studio Code
- Git and GitHub

 6. Conclusion

The AUCA Registrar Module demonstrates the use of PL/SQL functions, procedures, cursors, conditional statements, loops, exception handling, and transaction management to support student registration and academic record management.
