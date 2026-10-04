-------------------------------------------------------------------
## Assignment #2: PL/SQL Fundamentals
## Student: DUSHIMIMANA Daniel 
## ID: 29496
## Course: Database Development with PL/SQL (INSY 8311), Group A 
## Date: 4 October 2026 

-------------------------------------------------------------------

# INTRODUCTION

This assignment starts with a SQL recap and moves through variables, conditions,
case logic and loops , the end with a combined challenges and apure SQL re-write of ear;lier PL/SQL Logic.
It also use the following table: Department, Employees, Course, Students and Enrollments.

# APPROACH 

## Read first, then code.
For each task, I identified which tables and columns were needed before writing any code, 
and checked real column names( for example : first_name, and last_name rather than a single name column.

## I followed the order of the assignment:

SQL RECAP (A1):
LEFT- JOINS so department with no employees still appear, coalesce to return NULL total into 0 ,
and a corrected query to count courses per department.
For the budget check I used having to filter on the aggregated salary.

VARIABLES(B): 
I used literal values first(B1), then %TYPE (B2) and %ROWTYPE (B3) so the code adapts to the table definitions 
instead of hard- coding data types.


CONDITIONS ( C) AND CASE (D):
I used IF/ELSE IF  for multiway decisions that depend on several values,
and CASE where a values map to a label( grades, building codes, ranks).
checking is NULL first avoids wrong results with missing data, such as missing commission or score.

LOOPS (E):
I used a basic LOOP ... EXIT WHEN  when the stop conditions depends on a running total (E1),
a WHILE LOOP with an explicit cursor for  row-by-row processing(E2),
and a numeric FOR LOOP for a fixed ID range (E3).

COMBINED CHALLENGES ( F1):
I combined % ROWTYPE, IF/ELSE IF, CASE  and a cursor FOR LOOP in a single block.


SQL VERSION:
I replaced the E2 LOOP with one Query using aggregates , COUNT(CASE ...) and KEEP ( DENSE_RANK FIRST)


# LESSONS LEARNED

 SELECT INTO IS STRICT:
it must return exactly one row, otherwise it raises NO_DATA_FOUND or TOO_MANY_ROWS.
Exception handlers are therefore part of the design not an extra.

 % TYPE AND % ROW TYPE MAKE CODE SAFER : 
if a column changes, the variables follow automatically.

 NULL NEEDS EXPLICIT HANDLING:
Comparison with NUUL are neither true nor false,
I used IS NULL, NVL and COALESCE so the logic stays correct.

 ORDER OF CONDITIONS MATTERS:
In IF/ELSE and CASE , the first truebranch wins, 
so the most specific conditions must come first
( For example, a NULL Score before the score range)

CHOOSE THE LOOPS  FOR THE JOB:
LOOP Suits " repeat until a condition is met" 
WHILE suits conditions- based iteration,
and FOR Suits a known range.

 CURSOR LOOPS NEED CARE:
Mixing %FOUND and %NOTFOUND in a WHILE condition is confusing.
A FOR r IN ( SELECT ... .) Loop is simpler because it opens fetches and
closes the cursor by itself, which is why I used it in F1.

PURE SQL IS OFTEN BETTER :
G1 shows the E2 report can be produced in one query without loop.
PL/SQL Is best for procedural logic,
SQL for set-based aggregation.

 FORMATTING DETAILS:
TO_CHAR with a format mask( such as ' FM 999,999' ) gives readable numbers,
and MONTHS_BETWEEN(... .)/12 gives a more accurate length of service than
subtracting years


# HOW TO RUN

STEP1: open oracle SQL developer, SQL*Plus or another Oracle client and connect to the schema that holderthe tables.

STEP2: Run SET SERVEROUTPUT ON; so DBMS_OUTPUT Text is displayed.

STEP3: Run each task block separately.

STEP4: Compare the output with the explanation under each task.



# CONCLUSION

This assignment showed how to move from basic SQL to structured PL/SQL programs:
declaring variables, controlling flow with IF and CASE, Repeating work with loops and 
handling error cleanly. rewriting the cursor reportas one SQL Query(G1),
also taught me to ask whether a loop is needed at all.


------------------------------------------------------------------------
## END OF ASSIGNMENT
-----------------------------------------------------------------------



