\# Assignment 4 – Registrar Module (PL/SQL, Chapter 4)



Name: Murisa Francine  

ID: 20252SEN235  

Branch: `20252SEN235\_Murisa-\_francine\_assaignment4-.pdf`



1\. How the Module Is Organized



The Assignment 4 scripts are executed in order. Each script builds on the work completed in the previous phase.



| Script | Phase | Description |

|---|---|---|

| `01\_setup\_and\_baseline.sql` | 0 | Creates the `REGISTRAR\_LOG` table and sequence and runs the baseline queries for capacity, GPA, and students waiting for grades. |

| `02\_functions.sql` | 1 | Creates functions for letter grades, student names, available seats, student averages, and enrollment eligibility. |

| `03\_procedures.sql` | 2 | Creates procedures for logging actions, rounding scores, enrolling students, recording scores, and recalculating GPA. |

| `04\_batch\_and\_reports.sql` | 3 | Creates the GPA batch procedure and course report procedure using cursors and runs the required reports. |

| `05\_registration\_day\_test.sql` | 4 | Tests the registration process using one transaction and finishes with a `ROLLBACK` to keep the original database data unchanged. |



The module is designed so that procedures reuse the functions instead of repeating the same logic.



\## 2. Design Decisions



\- `fn\_can\_enroll` returns `VARCHAR2` so that it can explain why a student cannot enroll, such as `COURSE FULL` or another failed rule.

\- Functions are used only for checking and calculating information. They do not change database data.

\- `COMMIT` and `ROLLBACK` are not placed inside the main procedures. Transaction control is handled by the test scripts.

\- `%TYPE` is used for variables and parameters that are related to database columns.

\- `CREATE OR REPLACE` is used so that the PL/SQL objects can be modified and tested again easily.

\- Score validation is performed before rounding. This prevents invalid scores such as `105` from being stored.

\- The enrollment procedure checks the required enrollment rules before creating an enrollment.

\- The score procedure updates the score and grade and uses `SQL%ROWCOUNT` to identify whether the enrollment exists.

\- GPA recalculation uses the student's graded courses and updates the GPA when necessary.

\- The batch GPA procedure uses a cursor `FOR` loop to process students.

\- The course report procedure uses cursors to retrieve course and enrollment information.

\- The registration-day test uses a single transaction so that all test changes can be rolled back after testing.



\## 3. Phase 3 and Baseline Comparison



The baseline queries in Phase 0 were used to understand the original state of the database before the batch processing.



In Phase 3, the GPA batch procedure recalculates student GPAs and reports the number of students whose GPA changed and those whose GPA remained unchanged. The results can differ from the baseline because the batch procedure applies the GPA rules to eligible students and only updates values when a change is required.



The report procedures also provide more detailed information about courses, students, grades, and enrollment after the functions and procedures have been created.



\## 4. Lessons Learned



Through this assignment, I learned how to create and use PL/SQL functions and procedures in a larger database system. I also learned how functions can be reused by procedures, how cursors can be used to process several records, and how transactions can be controlled using `ROLLBACK`. I improved my understanding of validation, exception handling, GPA calculation, logging, and testing PL/SQL programs.



\## 5. Challenges Faced



One challenge was making sure that the functions and procedures worked correctly with the existing database tables and column names. Another challenge was testing different enrollment and score conditions, especially invalid scores and enrollment rules. I also had to check the order in which the scripts should be executed because later procedures depend on functions and tables created earlier. These issues were solved by testing each phase step by step and checking the database results after execution.



\## 6. How to Run



The scripts should be executed in the following order while connected to the correct database schema:



```sql

@01\_setup\_and\_baseline.sql

@02\_functions.sql

@03\_procedures.sql

@04\_batch\_and\_reports.sql

@05\_registration\_day\_test.sql

```



The scripts can be executed using SQL\*Plus or SQL Developer.



7\. Conclusion



The Registrar Module demonstrates how PL/SQL can be used to manage common university registration activities. The solution combines functions, procedures, cursors, validation, exception handling, logging, GPA calculation, reporting, and transaction control into one organized module. The final registration-day test confirms that the different components can work together while allowing the test changes to be rolled back.

