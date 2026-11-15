
# AUCA Registrar Module

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student Name:** KEZA NTIRIVAMUNDA Belyse  
**Student ID:** 28953  
**Database:** Oracle Database (XEPDB1)  
**Development Tool:** Oracle SQL Developer  

## 1. Project Overview

The AUCA Registrar Module is a database management project developed using Oracle SQL and PL/SQL to manage student registration, academic scores, GPA calculations, and registrar activities.

The project uses functions, procedures, cursors, and transaction management to automate registrar operations while maintaining data accuracy and integrity.

## 2. Project Folder Structure

```text
Assignment4/
│
├── 01_setup_and_baseline.sql
├── 02_functions.sql
├── 03_procedures.sql
├── 04_batch_and_reports.sql
├── 05_registration_day_test.sql
├── README.md
└── 28953_Keza Ntirivamunda Belyse_assignment4.pdf
```

## 3. Module Organization

The project is organized into the following phases:

### Phase 0 – Setup and Baseline

- Inspect the existing database tables and sequences.
- Verify the registrar log structure.
- Review existing enrollment and student data.
- Run baseline queries to examine course capacity, student GPA, and missing grades.

### Phase 1 – Functions

The following functions support the registrar operations:

- `fn_letter_grade`: Converts a score into a letter grade.
- `fn_student_name`: Returns a student's full name.
- `fn_seats_left`: Calculates the remaining seats in a course.
- `fn_student_average`: Calculates the average of graded courses.
- `fn_can_enroll`: Checks whether a student meets the enrollment requirements and returns the appropriate result.

### Phase 2 – Procedures

The procedures automate important registrar activities:

- `pr_log_action`: Records registrar activities in `REGISTRAR_LOG`.
- `pr_round_score`: Rounds scores to the nearest 0.5.
- `pr_enroll_student`: Registers eligible students and handles rejected registrations.
- `pr_record_score`: Records student scores and assigns letter grades.
- `pr_recalculate_gpa`: Updates a student's GPA when necessary.

### Phase 3 – Batch Processing and Reports

- `pr_recalculate_all_gpas`: Recalculates GPA for multiple active students.
- `pr_course_report`: Displays course information, enrollment details, remaining seats, graded students, average scores, and grade distributions.

### Phase 4 – Registration Day Test

This phase simulates a registration day by testing:

- Successful and rejected student enrollments.
- Course capacity restrictions.
- Student eligibility requirements.
- Score recording and score validation.
- GPA recalculation.
- Registrar activity logging.
- Transaction rollback.

## 4. Design Decisions

### Why does `fn_can_enroll` return VARCHAR2 instead of BOOLEAN?

The `fn_can_enroll` function returns `VARCHAR2` because it needs to provide meaningful results such as `OK`, `STUDENT NOT FOUND`, `COURSE FULL`, and `GPA TOO LOW`.

Also, a PL/SQL BOOLEAN function cannot be directly called from a SQL `SELECT` statement in the Oracle versions used for this assignment. Returning `VARCHAR2` makes it possible to test the function using SQL queries and display the exact reason why an enrollment is rejected.

### Why use a sequence for registrar logs?

The `REGISTRAR_LOG_SEQ` sequence generates unique identifiers for registrar log records. This prevents duplicate log IDs and makes it easier to track registrar activities.

### Why use a centralized logging procedure?

The `pr_log_action` procedure provides one consistent method of recording registrar activities. Other procedures call it whenever an enrollment, rejection, score change, or GPA update occurs.

## 5. Lessons Learned

Through this assignment, I gained practical experience in:

- Creating and using PL/SQL functions and procedures.
- Working with IN, OUT, and IN OUT parameters.
- Using explicit cursors and cursor FOR loops.
- Applying conditional statements and validation rules.
- Handling database sequences and activity logging.
- Calculating student grades and GPA.
- Managing transactions using COMMIT and ROLLBACK outside stored procedures.
- Testing PL/SQL objects and checking compilation errors.

## 6. Challenges Encountered

During development, I encountered challenges involving PL/SQL syntax, procedure compilation, and differences between the expected database structure and the actual table columns.

For example, the course report needed to use the `DEPARTMENT` column directly from the `COURSES` table rather than a `DEPARTMENT_ID` column.

I also learned the importance of checking database records before testing procedures and verifying transaction rollback to ensure that temporary test changes do not remain in the database.

## 7. Testing and Verification

The project was tested using Oracle SQL Developer.

Testing included:

- Checking function return values.
- Executing procedures with different input values.
- Testing valid and invalid enrollment attempts.
- Verifying score and GPA calculations.
- Checking registrar log entries.
- Confirming that database objects compiled successfully.
- Verifying that rollback restored the original database state.

The original database contained **70 enrollment records and 47 registrar log records**. After the registration-day test was rolled back, these counts returned to 70 and 47, respectively.

## 8. Conclusion

This assignment provided practical experience in using Oracle SQL and PL/SQL to develop the AUCA Registrar Module. Through functions, procedures, cursors, GPA calculations, and activity logging, I learned how to automate registration processes and maintain data accuracy. The registration-day tests and rollback verification demonstrated how PL/SQL can manage database operations while preserving data consistency.

