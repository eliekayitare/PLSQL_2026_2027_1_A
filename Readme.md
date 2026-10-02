Assignment 2: Database Development with PL/SQL
Name: Umutoniwase Justine
ID: 28782
Database Environment: Oracle Database (XEPDB1)
1. Approach and Methodology
The main objective of this assignment was to learn the principles of the PL/SQL programming language and their differences from standard SQL. During this process, I tried to focus on using variables, loops, conditions, cursors, and exception handling features to meet the requirements of the given tasks.
My approach to the completion of this assignment can be described as follows:
•Implementation of %TYPE and %ROWTYPE: these attributes were used for variable declaration to ensure the ease of maintenance of code;
•Implementation of CASE statements: this solution was used for tasks involving multiple conditions, including GPA and salary categories;
•Formatting of the output: TRIM() function was combined with TO_CHAR() to ensure the quantitative values were correctly presented without additional spaces.
2. Key Lessons Learned
The major insights from the completion of this assignment include the following:
•Practical application of PL/SQL: this programming language is used to implement any logic, which involves multiple steps, variables, conditions, and loops. At the same time, for the tasks, which only require the calculation of totals or averages, the use of standard SQL might be more efficient;
•Loops: through the completion of the tasks, I learned how different types of loops can be used in practice. For example, LOOP statement is great for all tasks, which involve multiple iterations before reaching the desired outcome, WHILE is used for record iterations from a cursor, and FOR is used for loops with an integer range.3. Challenges and How I Solved Them
Department Identifier Problem Task E2 
One of the issues I encountered was during the Task E2. My initial code failed to compile and produced the following error:
PL/SQL: ORA-00904: "E"."DEPARTMENT_ID": invalid identifier
At first, I assumed that the employee table has a foreign key constraint with the corresponding department_id that refers to the department table. However, when I analyzed the structure of the employee table using
DESCRIBE employees;
I discovered that the information about the department is stored in the column named “department” with a value that is a string representing the department name. Therefore, I modified my code to refer to this column directly and avoided using the join operation since it was unnecessary. As a result, my code was successfully compiled.No Data Found Problem 
Task E3
Another issue that was observed in Task E3 is that the loop was checking the student’s ID from 1001 to 1010, but if a specific student was missing, the program was indicating an error message NO_DATA_FOUND.
It occurred because when the loop was trying to find in the table a student’s ID that was not listed there, it raised an exception. In order to resolve this issue, an exception block without any action was added to the code:
BEGIN
SELECT INTO statement
EXCEPTION
WHEN NO_DATA_FOUND THEN
NULL;
END;
Thus, when a student’s ID that was not listed in the table appeared in the loop, the program would just continue its execution.
4. Verification and Execution Steps
In order to verify the correctness of my solution, I performed the following steps:
First, I opened the database in Oracle XEPDB1.
Then, I set the command
SET SERVEROUTPUT ON;
in order to allow the program to display the output window.
After that, I executed all the statements and viewed the output data.
In case of getting an error message, I double-checked the table description and made changes to my code.
Finally, I compared the results with the expected ones in order to ensure that calculations and record selections were performed correctly.
In general, I found that this task helped me improve my practical knowledge and understanding of the PL/SQL programming language, particularly of variables, loops, cursors, conditional statements and exception blocks.
