# INSY 8311 - Assignment 1: SQL Mastery

Name: Uwimbabazi Alliance  ID:28756

## Environment
- Database: XEPDB1 (Oracle)
- Tool used to run queries: [Oracle SQL Developer / SQL Developer]

## Section A: Filtering, Sorting, Expressions

- Filtering:it is used to choose only the row you need.

-Sorting:is used to arrange data in a particular order.

-Expression:it allows you to calculate or manipulate values in query.

- How I tested it: SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

- Result: returned 25 rows selected.


## Section B
Aggregation and Grouping

-Aggregation: means combining multiple values to get one value.

-Grouping: means putting records with the same value into categories.

-How I tested it:SELECT c.course_name, COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

Result: returned 15 rows selected.

## Section C: Joins

-Joins: is used to combine data from two or more tables when they have a related peace of information.

-How I tested it: SELECT s.first_name , s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
INNER JOIN students s ON e.student_id = s.student_id
INNER JOIN courses c   ON e.course_id = c.course_id;

-Result:returned 75 rows selected.

## Section D: Subqueries

-Subqueries: it is query another inside query, and is used when you need to first get some information in another query.

-How I tested it:SELECT first_name , last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT student_id 
    FROM enrollments 
    WHERE course_id IN (
        SELECT course_id 
        FROM courses 
        WHERE course_code = 'CS202'
    )
);

-Result: returned 10 rows selected.

## Section E:Data Definition & Manipulation

- DDL:is used to manage the structure of the database.

- DML:is used to manage the actual data inside the tables.

-How I tested it for DDL:ALTER TABLE students 
ADD advisor_id NUMBER REFERENCES employees(employee_id);
-Result:returned table STUDENT altered.

-How I tested it for DML:UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';
Result: returned 6 rows updated.

## Section F:Window Function DENSE_RANK())

-DENSE_RANK():does not leave gaps.

-How I tested it:SELECT 
    first_name ,last_name AS student_name,
    enrollment_date,
    gpa,
    DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students;
-Result: returned 50 rows selected.


