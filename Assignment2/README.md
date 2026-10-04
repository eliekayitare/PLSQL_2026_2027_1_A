 Assignment 2: PL/SQL Fundamentals
Student: Arnold Gusenga | ID: 29820

My README FILE EXPLAINED APPROACH,TEXTING,CHALLEGES.

SECTION A:

A1.My A1(a) query started from DEPARTMENTS and used a LEFT JOIN to EMPLOYEES so
departments with no staff still appeared, using COUNT(e.employee_id) and NVL(SUM(e.salary),0) 
to avoid null issues. I used a correlated subquery for courses because the assignment 
specifically required it, and it naturally returns 0 for departments with no courses as the 
results will be in pdf report attached.

Also joining both EMPLOYEES and COURSES to DEPARTMENTS in one query causes a fan-out: each
employee row is duplicated for every course, and vice versa. This inflates the employee
count, salary sum, and course count. The fix is to aggregate each table separately using
a correlated or pre-aggregated subquery.

challenge can forgeting that COUNT(*) counts the NULL jined row for empty department.

A1 (b) I wrote this query to find departments spending more than their budget. I started from 
DEPARTMENTS, joined to EMPLOYEES on department name, grouped by department and budget, and 
used HAVING SUM(salary) > budget to filter only the over-budget ones.

Challenge : Using WHERE instead of HAVING fails because you can't filter on 
an aggregate before grouping, and joining on department_name instead of department_id risks 
mixing employees if two departments share a name.

Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT

(B1) I wrote an anonymous DECLARE ... BEGIN ... END; block in SQL Developer with SET 
SERVEROUTPUT ON. I declared the four variables with explicit types and initial values, using 
DATE '2024-09-01' for the date and an IF statement to derive the boolean from credits.
For printing, I used TO_CHAR(semester_start, 'DD-MON-YY') and converted the boolean to 'TRUE'/
'FALSE' text, since DBMS_OUTPUT can't print BOOLEAN directly. I then ran the block and checked 
the four lines matched the expected output

Challenge : Trying to pass the BOOLEAN straight into DBMS_OUTPUT.PUT_LINE throws a compile error, and forgetting SET SERVEROUTPUT ON makes the block run silently with no output.

(B2)I first ran DESC courses to confirm the exact column names, then declared the four variables 
using courses.column_name%TYPE so each one automatically matches the column's data type and 
size. I used a SELECT ... INTO statement to pull the row for course 110, then printed the values 
and added an IF to show the 25-seat message only when max_students is 25 or fewer.

Challenge : Using SELECT ... INTO that returns zero or more than one row throws NO_DATA_FOUND or 
TOO_MANY_ROWS, and declaring a variable by hand (e.g. VARCHAR2(50)) instead of %TYPE can cause a 
"character string buffer too small" error if the actual column is larger.

(B3)I ran DESC employees first to see how the name is stored — whether it's one name column or 
separate first_name/last_name. I declared a v_emp employees%ROWTYPE variable so it copies the 
whole row's structure, then used SELECT * INTO v_emp to load employee 22 (Amy, Full Professor). 
I used EXTRACT(YEAR FROM SYSDATE) - EXTRACT(YEAR FROM v_emp.hire_date) only after switching to 
TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12) for true complete years, and printed the 
results with PUT_LINE.

Why %ROWTYPE suits this task: It copies the entire row's structure in one declaration, 
so I can read any column (v_emp.name, v_emp.hire_date, v_emp.job_title) without
declaring each one separately — and it stays correct if the table's columns change.

Challenge: Subtracting years directly (current year - hire year) gives the wrong "complete 
years" count for anyone hired later in the year, and using the wrong employee ID would
silently print the wrong person's details.

SECTION C:

(C1)I declared v_salary and v_commission with %TYPE so they match the column types, then used 
SELECT ... INTO to load employee 1's row. I chained IF/ELSIF/ELSE to pick the right message 
based on commission and salary thresholds, then calculated earnings with NVL(v_commission, 0) so 
a null commission doesn't wipe out the total.

Challenge: A NULL commission_pct makes v_salary * v_commission NULL, so NVL is essential — and SELECT ... INTO throws NO_DATA_FOUND if the ID doesn't exist.

(C2)I declared v_name and v_max using courses.column%TYPE so they match the column types, 
plus a v_enrolled counter. I used two SELECT ... INTO statements — one to load the course
row (103) and one to count enrollments for that course , then chained IF/ELSIF/ELSE to print
the right message based on enrollment as a percentage of capacity, and finally printed the 
course details.

Challenge: Comparing enrollment against capacity using strict thresholds is easy to get
wrong at the boundaries (e.g. exactly 80%), and SELECT ... INTO throws NO_DATA_FOUND if 
the course ID doesn't exist , so the ID must be verified first.

(C3)I declared v_dob and v_enrollment_date with students.column%TYPE so they match
the table's types exactly, then used SELECT ... INTO to load student 1020's row.
I calculated the age with TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12) so it counts 
complete years only, then chained IF/ELSIF/ELSE to pick the right age-band message.
For the cohort check, I used EXTRACT(YEAR FROM v_enrollment_date) to test for 2023 
and print the appropriate line.

Challenge : Using EXTRACT(YEAR FROM SYSDATE) - EXTRACT(YEAR FROM v_dob) gives the wrong
age for anyone whose birthday hasn't passed this year — MONTHS_BETWEEN with TRUNC is 
the correct approach. Also, SELECT ... INTO throws NO_DATA_FOUND if the student ID doesn't exist.

SECTION D:

(D1) I declared v_score and v_stored_grade with enrollments.column%TYPE, then used
SELECT ... INTO to load enrollment 5's row. I computed the grade with a CASE expression
that handles NULL scores first, then bands the score into A–F, and finally compared the
computed grade against the stored one to print a match or mismatch message.

Challenge: If enrollment ID 5 doesn't exist, SELECT ... INTO throws NO_DATA_FOUND 
and the block crashes 

(D2)I declared v_name and v_budget with departments.column%TYPE, then used
SELECT ... INTO to load the Computer Science row. I used one CASE on v_name to 
map the department to its building code, and a second CASE on v_budget to classify 
funding status, then printed all three lines.

Challenge : If no department named 'Computer Science' exists, SELECT ... INTO 
throws NO_DATA_FOUND and the block fails — the name must match exactly, including case. 

(D3)I declared v_title and v_salary with employees.column%TYPE, plus v_rank and v_rank_title, 
then used SELECT ... INTO to load employee 14's row. 
I used a searched CASE (no selector) so each WHEN could test a different condition , exact 
matches for professor titles, and LIKE patterns for developer, engineer, admin, and coordinator 
roles  assigning both a numeric rank and a label in each branch. 
Finally, I printed the details and used an IF to flag promotion eligibility for senior
 academics earning under 100000.

Challenge : Forgetting the END CASE; semicolon, or putting multiple statements in a 
WHEN branch without separating them properly — each branch can hold multiple statements, 
but they still need the ; terminators. 

