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
