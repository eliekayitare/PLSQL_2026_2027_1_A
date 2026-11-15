

PL/SQL ASSIGNMENT 4

1.This project is about developing a Registrar Module using PL/SQL. The purpose is to help the Registrar's Office manage student enrollment, course capacity, scores, grades and GPA.

The module uses stored functions and procedures to apply university rules and record activities in a log table.

2. Project Organization

The project contains the following SQL files:

01_setup_and_baseline.sql,02_functions.sql,03_procedures.sql,04_batch_and_reports.sql,05_registration_day, README.md
3. Design Decisions

The project uses functions and procedures to organize database operations.

- Functions are used to calculate values and check information.
- Procedures are used to perform database operations.
- The REGISTRAR_LOG table records important activities performed in the system.
- Cursors are used to process multiple records.

 4. Business Rules

The module follows the lecturer's nine business rules:

1. Only active students can enroll.
2. A student cannot enroll twice in the same course.
3. Course capacity must not be exceeded.
4. Students need a GPA of at least 3.0 to enroll in 500-level courses.
5. Scores must be between 0 and 100 and rounded to the nearest 0.5.
6. Letter grades are assigned according to the score.
7. Student GPA is recalculated using the average score divided by 25.
8. Every important activity is recorded in REGISTRAR_LOG.
9. Procedures and functions do not use COMMIT or ROLLBACK.

5. Testing

The module is tested using the Registration Day test script.

The tests include:
- Enrolling students in courses.
- Rejecting invalid enrollment requests.
- Recording and rejecting scores.
- Recalculating student GPAs.
- Generating course reports.
- Checking the activity log.
- Verifying that database objects are VALID.
- Checking that ROLLBACK restores the original data.

6. Lessons Learned

During this project, I learned how to create and use stored functions and procedures in PL/SQL.

I also improved my understanding of:
- IN, OUT and IN OUT parameters.
- Cursors and cursor FOR loops.
- Exception handling.
- SQL functions and procedures.
- Database constraints and business rules.
- Transaction management using ROLLBACK.

7. Challenges Faced

Some challenges I faced during this project were understanding how to pass parameters to procedures, using cursors correctly, handling errors and making sure that the business rules were followed.

 8. Conclusion

This project helped me understand how PL/SQL can be used to develop a database application. The Registrar Module provides a structured way to manage student enrollment, scores, grades and GPA while following the university's business rules.