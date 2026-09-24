 INSY 8311 Assignment 1

 29820_arnold_gusenga_assignment1

 Section A :Filtering, Sorting & Expressions

A1: Selected students with a GPA of 3.5 or above and sorted them in descending order.
25 rows returned.Verified the GPA filter and sort order.
A2: Selected Computer Science courses worth 4 credits. 5 courses returned. Verified course codes and credit values.
A3: Used a CASE statement to classify students as Honors, Good, or Probation based on their GPA. Verified each classification.
A4: Selected students with an `email.com` address who enrolled from 2024 onward. Verified both the email and date filters.

 Section B :Aggregation & Grouping

B1: Used `AVG()` to calculate the average salary per department. Verified the averages for each department.
B2: Used `LEFT JOIN` and `COUNT()` to count enrollments per course, including courses with zero enrollments.
B3: Used `GROUP BY` with `HAVING COUNT(_) > 5` to find courses that have more than 5 enrollments.
B4:Used `AVG()` to calculate the average score for each student.
B5: Used `MAX()`, `MIN()`, and `AVG()` to get the highest, lowest, and average GPA.

Section C:Joins

C1: Joined students, enrollments, and courses to display each student along with their course and grade.
C2: Joined courses and departments to show department budgets.
C3: Used a self-join to show employees and their managers, with `NVL()` to display `No Manager` where applicable.
C4: Used `LEFT JOIN` with `IS NULL` to find students who have no enrollments.
C5: Used `LEFT JOIN`, `NVL()`, and `COUNT()` to list each department with its manager and total number of employees.

 Section D : Subqueries

D1: Used nested subqueries to find students enrolled in `CS202` PL/SQL Programming.
D2: Used a correlated subquery to find courses with scores above the overall average.
D3: Used a correlated subquery with `MAX()` to find the highest-paid employee(s) in each department.
D4: Used `NOT IN` with a subquery to find courses that have no enrollments.

Section E:DDL & DML

E1:Added an `advisor_id NUMBER` column with a foreign key referencing `EMPLOYEES(employee_id)`.
E2: Increased salaries for employees in the Engineering department by 5% using `UPDATE`.
E3: First used `SELECT` to preview Active enrollments with grade C and score below 73, then deleted those records.
E4: Created a view called `honor_roll` for students with GPA >= 3.7 and verified it using `SELECT _`.

Section F: Bonus

F1:Used `RANK()` with `PARTITION BY enrollment_date` to rank students by GPA within each enrollment cohort.
