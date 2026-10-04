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

SECTION E:

(E1)I declared v_id starting at 101, plus accumulators v_total_credits and v_total_fee set to 0,
and used %TYPE for the course fields.
Inside a LOOP, I fetched each course by ID, added its credits and fee (credits × 150000), 
printed a running line, then checked EXIT WHEN v_total_credits >= 15 before incrementing the ID.
After the loop I printed the final totals and the average cost per credit.

Challenge: If a course ID in the sequence doesn't exist, SELECT ... INTO throws NO_DATA_FOUND and the loop crashes mid-run — the IDs 101, 102, 103… must actually exist in courses. Also, the
EXIT WHEN must come before incrementing v_id, otherwise the loop adds an extra course past
the 15-credit target, and if v_total_credits stayed 0 you'd get a divide-by-zero on the average.

(E2)I first counted the Computer Science employees into v_total_employees, then used a WHILE
loop to walk through them one at a time. Inside the loop, I fetched each employee using a
ROW_NUMBER() subquery ordered by employee_id and filtered by rn = v_count + 1, which gives a
stable, repeatable "nth row" without a cursor. I accumulated the total salary, counted high
earners (>75000) and low earners (<65000), and tracked the highest-paid employee by updating
v_highest_salary/v_highest_name whenever a bigger salary appeared. After the loop I printed all
seven summary lines.

Challenge: The WHILE loop re-runs the whole ROW_NUMBER() subquery on every iteration, which is 
slow and error-prone — a FOR cursor loop would be cleaner and safer. Also, if v_total_employees 
is 0 the loop never runs (fine), but if the department name has different casing than stored, 
the count is 0 and the report prints empty totals with v_highest_name as NULL.

(E3)I used a FOR i IN 1001..1010 loop to walk through a fixed range of student IDs, 
fetching each student's name and GPA with one SELECT ... INTO and their course count with 
another. I mapped GPA to a performance label and course count to a load label using two CASE 
expressions, printed a combined line per student, and incremented v_count to report how many 
students were processed at the end.

Challenge: If any student ID in the 1001–1010 range doesn't exist, the SELECT ... INTO throws 
NO_DATA_FOUND and the whole loop aborts — so either the range must be fully populated or a BEGIN/
EXCEPTION handler per iteration is needed. 

(F1)I declared v_emp as employees%ROWTYPE so one fetch gives me every column without
listing them, then used SELECT * INTO to load employee 5. I calculated years of service
with TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12), used an IF/ELSIF for status and
a CASE for pay grade, and applied the raise rule (years > 3 AND salary < 85000). 
For colleagues, I used a cursor FOR loop over the same department and skipped the employee 
themselves with r.employee_id <> v_emp.employee_id, tallying colleagues, those earning more,
and the highest colleague salary. Finally I printed the full report.

Challenge: If employee 5 doesn't exist, SELECT ... INTO throws NO_DATA_FOUND, 
and if they're the only person in their department, v_highest stays 0 — which looks like a real 
salary rather than "none". Also, comparing r.salary > v_highest inside the loop means the first 
colleague sets the baseline, so an empty department would silently report RWF 0.

(G1)I wrote two plain SQL statements (no PL/SQL block needed) after SET SERVEROUTPUT ON. The 
first aggregates the Computer Science department in one pass — COUNT(*), SUM(salary), ROUND(AVG
(salary), 2), and two conditional SUM(CASE ...) expressions to count high earners (>75000) and 
low earners (<65000). The second uses a correlated MAX(salary) subquery to return the name and 
salary of the highest-paid employee in the same department.

Challenge : The second query can return more than one row if two employees 
share the top salary — that's fine for a plain SELECT, but it would break a SELECT ... INTO in 
PL/SQL with TOO_MANY_ROWS. Also, ROUND(AVG(salary), 2) is essential; without rounding, the 
average prints with many decimal places, and if the department name doesn't match exactly 
(case-sensitive), both queries silently return zero rows.

