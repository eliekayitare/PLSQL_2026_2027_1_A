Assignment 2: PL/SQL Fundamentals

Adventist University of Central Africa (AUCA)
Course:INSY 8311 – Database Development with PL/SQL  
Student Name: Iragena Liliane  
Student ID: 28838  
Assignment:PL/SQL Fundamentals (Variables, Conditions and Loops)

 1. Introduction

This assignment focuses on practicing SQL and PL/SQL fundamentals using the Oracle Database. It covers SQL queries, variables, conditional statements, CASE statements, loops, cursors, and employee reporting.

 2. Assignment Objectives

The main objectives were to:

- Practice SQL queries using JOIN, GROUP BY, HAVING, and aggregate functions.
- Declare and use PL/SQL variables.
- Apply `%TYPE` and `%ROWTYPE` attributes.
- Use IF, ELSIF, ELSE, and CASE statements.
- Implement LOOP, WHILE LOOP, and FOR LOOP structures.
- Work with cursors to retrieve records.
- Generate combined reports using multiple database tables.
- Compare PL/SQL processing with ordinary SQL queries.

 3. Sections Completed

| Section | Description |
|---|---|
| A | SQL Recap – Department Summary and Departments Over Budget |
| B | PL/SQL Variables – B1, B2, and B3 |
| C | Conditional Statements – IF, IF/ELSE, IF/ELSIF/ELSE |
| D | CASE Statements – Simple CASE, Searched CASE, CASE Expression |
| E | Loops – Basic LOOP, WHILE LOOP, FOR LOOP |
| F | Combined Employee Profile Report |
| G | Plain SQL Query Matching E2 |

 4. Implementation and Testing

The assignment was implemented using Oracle SQL and PL/SQL in Oracle SQL Developer.

The following results were obtained during testing:

- Section A: The Department Summary returned six departments. Computer Science had a total salary bill of 1,147,000 and exceeded its budget by 397,000.
- Section B: Variables, `%TYPE`, and `%ROWTYPE` successfully displayed employee information.
- Section C: IF, ELSE, and ELSIF conditions correctly classified employee salary levels.
- Section D: CASE statements correctly classified employee roles and salary levels.
- Section E: The basic LOOP calculated tuition of 150,000 for three credits. The WHILE LOOP processed 16 Computer Science employees and calculated a total salary bill of 1,147,000. The FOR LOOP displayed academic performance for 50 students.
- Section F: The combined employee profile report successfully displayed 40 employees with their department locations.
- Section G: The SQL query returned 16 Computer Science employees, a total salary bill of 1,147,000, and an average salary of 71,687.50.

 5. Challenges Encountered

During implementation, I encountered some errors:

- I initially used an incorrect employee column name. I checked the table structure using `DESC employees` and corrected the code to use `FIRST_NAME` and `LAST_NAME`.
- I initially used an employee ID that did not exist in the table. I queried the employee records and used an existing employee ID.
- I learned to check table structures and actual database records before writing PL/SQL blocks.

These challenges helped me understand how to troubleshoot PL/SQL errors and work with existing database structures.

 6. Lessons Learned

Through this assignment, I learned how to:

- Write SQL queries to retrieve and summarize data.
- Declare variables using appropriate data types.
- Use `%TYPE` and `%ROWTYPE` to work with table columns and complete rows.
- Apply conditional logic using IF and CASE statements.
- Use different loop structures to process records.
- Retrieve records using explicit cursors.
- Combine information from related tables using JOIN operations.
- Verify PL/SQL results by comparing them with SQL query results.

 7. Tools Used

- Oracle Database
- Oracle SQL Developer
- Visual Studio Code
- Git and GitHub

 8. Conclusion

This assignment improved my understanding of SQL and PL/SQL programming. I practiced variables, conditions, CASE statements, loops, cursors, and reporting. Testing the different sections helped me understand how PL/SQL processes database records and how its results can be compared with ordinary SQL queries.

