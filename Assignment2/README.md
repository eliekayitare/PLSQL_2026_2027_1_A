

names mbabazi rose 
id 29110


This assignment shows the use of fundamental PL/SQL programming concepts to work with database information. 



The PL/SQL programs were written as anonymous blocks and combined with SQL statements to retrieve and process database information.
%TYPE and %ROWTYPE were used to declare variables based on existing database columns and rows. IF/ELSIF/ELSE and CASE statements were used to make decisions based on data values. LOOP, WHILE, and FOR loops were used to repeat operations where necessary.
Exception handling, especially NO_DATA_FOUND, was included to handle situations where a requested record does not exist. Cursors and associative arrays were also used for tasks that required processing and counting multiple records.

IMPORTANT SQL CONCEPT

A direct join between EMPLOYEES, COURSES, and DEPARTMENTS can produce duplicated rows because employees and courses are independent records within a department.
This fan-out effect can result in incorrect counts and inflated salary totals. To avoid this problem, employee and course information should be aggregated separately. A correlated sub query can also be used to calculate course information independently
CHALLENGES FACED AND SOLUTIONS

.BOOLEAN Variables:
DBMS_OUTPUT.PUT_LINE cannot directly print BOOLEAN values. The result was therefore converted into a VARCHAR2 value such as TRUE or FALSE before being displayed.
.Loop Termination:
In the tuition calculator, the loop had to stop once the total credits reached 15. EXIT conditions were used, together with NO_DATA_FOUND handling for missing course records.
.Performance Label Counting:
Counting different performance labels required dynamic storage. Associative arrays were used to store and count the labels, while FIRST and NEXT were used to process the stored values.
.Employee Ranking:
Some employee rankings depended on words appearing in job titles. The INSTR() function was used to identify keywords such as Developer, Engineer, Admin, and Coordinator.
.Join Duplication:
Joining employees and courses directly could produce repeated records and incorrect totals. Separate aggregation was used to prevent this problem.

LESSONS LEARNED

Through this assignment, I gained practical experience in using PL/SQL to work with database records. I learned how to declare variables using %TYPE and %ROWTYPE, apply IF and CASE conditions, use different types of loops, work with cursors and associative arrays, and handle exceptions.
I also learned the importance of choosing the correct SQL query structure, especially when working with multiple related tables and aggregate functions.
CONCLUSION
This assignment strengthened my understanding of PL/SQL fundamentals and demonstrated how procedural programming can be combined with SQL for database processing. The exercises provided practical experience in retrieving data, making decisions, performing calculations, processing multiple records, and handling errors in PL/SQL.
