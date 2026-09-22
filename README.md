1\. Overview of work



The current directory consists of my SQL solutions for Assignment 1. The queries were performed using the Oracle Database XE (XEPDB1) using the lecturer account user framework.



The queries were executed step-by-step while evaluating the results to guarantee that they are accurate and fulfill the requirement of set-based SQL queries minus loops and cursor mechanisms.



2\. Verification Steps and Results



Section A: Filtering and Sorting



A1 (High GPA List): The query entailed the production of a list of students that possess a GPA of 3.5 or better. The information was ordered decent order from the highest GPA to the lowest GPA.



A2 (CS Department 4-Credits): The query entailed filtration of the courses to depict Computer Science courses with 4-credits. The information involved the course’s names, codes, and instructors.



A3 (Student Standings CASE): The query involved the use of a CASE statement to develop student standings depending on their GPA, with the new column indicating ‘Honors’, ‘Good’, or ‘Probation’



A3 (Student Standings CASE): The query involved the use of a CASE statement to develop student standings depending on their GPA, with the new column indicating ‘Honors’, ‘Good’, or ‘Probation’.



Section B: Aggregation and Grouping



B1 (Department Salaries): The query entailed the usage of a grouping mechanism and the development of a query that calculated the average employee salary, displaying it in two-decimal places, ordered from the highest to the lowest.



B2 (Course Sign-up Tallies): The query involved the usage of a LEFT JOIN method that depicted student enrollment tallies for all the courses, ordered from highest to lowest.



B3 (HAVING Densities): The query entailed the usage of a HAVING clause in a grouping query to develop a query that displayed course densities while excluding courses with less than five enrollments.



B4 (Student Score Means): The query involved the development of an average score for every student while using WHERE to eliminate NULL information and rounding the information to one decimal.



B5 (Global Stats Summary): The query entailed a summary of the global statistics, including the highest, lowest, and average GPA of all students in one view with proper labels.



Section C: Joins



C1 (Enrollment Ledger): The query entailed the usage of an inner join to combine the student’s information, course, and enrollment data to depict the student’s full name, course name, and grades.



C2 (Course Budgets Mapping): The query entailed the budgets mapping for courses and departments using a LEFT JOIN command to ensure that courses that lack department budget information are still depicted with empty (NULL) budget fields.



C3 (Staff Self-Join Mapping): The query entailed a self-join command that depicted a staff directory with worker and manager information, utilizing the NVL command, to depict ‘No Manager’ for top-level executives.



C4 (Stagnant Registrations): The query entailed the usage of a LEFT JOIN command, with IS NULL directive, to depict students that have not been registered in any courses.



C5 (Department Leadership Audit): The query entailed the combination of the departments and managers while utilizing an inline subquery to count the number of employees that work in a specific department.



Section D: Subqueries



D1 (Nested Course Codes Lookup): The query involved the use of nested subqueries to look up the code CS202 and determine the students that are enrolled in the course.



D2 (Correlated Scoring Overages): The query entailed the usage of a correlated subquery to compare every course’s average to the overall average course score.



D3 (Max Area Salary Correlation): The query involved the utilization of another correlated subquery to compare every employee’s salary to the maximum salary for employees within a specific department.



D4 (Zero Entries Filtering): The query involved the usage of a subquery and the NOT IN operator to determine the name of courses that have zero entries in the enrollments table.



Section E: Data Definition and Manipulation



E1 (Table Alteration): The query involved the utilization of an ALTER TABLE command to add the advisor\_id column to the students table and establishing a foreign key relationship between the column and the employee tables.



E2 (Salary Adjustments): The query involved the usage of an UPDATE command to increase every employee’s salary in the Engineering Department by five percent (5%).



E3 (Data Purge Phase): The query entailed the usage of a SELECT statement to ensure that the correct records that had an active status, grade C, and a score below 73 are deleted from the database.



E4 (Honor Roll View): The query entailed the creation of a view named honor\_roll to depict an honor roll for students with a GPA of 3.7 or above and executed a SELECT query to verify that the view is created correctly.



Section F: Bonus Analytic Ranking



F1 (Analytic Cohort Tiers): The query entailed the utilization of the DENSE\_RANK() function to rank the students depending on their GPA, partitioned by the cohort, ordered from highest to lowest.

