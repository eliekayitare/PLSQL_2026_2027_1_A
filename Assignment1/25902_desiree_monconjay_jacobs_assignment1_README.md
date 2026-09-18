# Assignment 1: SQL Mastery
**Name:** Desiree Monconjay Jacobs
**Student ID:** 25902
**Course:** INSY 8311 - Database Development with PL/SQL

## Section A: Filtering, Sorting, and Expressions

### A1
The query retrieved 25 students, all of which were ordered in descending order. The first 5 students had a GPA of 3.9. To verify the lower bound, I also checked the last 5 students, and their GPAs were lower than those of the top five students. I also noticed that the email address does not have any NULL values.

### A2
The query retrieved 5 courses: Database Management Systems, Data Structures, Algorithms, Operating Systems, and Machine Learning, and each had an instructor assigned. I cross-checked this information by retrieving all Computer Science courses ordered by credit, which revealed that 5 of the 10 courses have 3 credits (Introduction to Programming, Web Development, Computer Networks, Software Engineering, and PL/SQL Programming). Also, the remaining 5 have 4 credits: Database Management Systems, Data Structures, Algorithms, Operating Systems, and Machine Learning. This clearly shows that the query for the 4-credit courses is correct.

### A3
When I conducted the query, 50 students were returned, indicating that all GPA ranges were assigned accurately. Grace Wilson, who had a 3.7 GPA, was given a "Honors" grade, confirming that the condition GPA >= 3.7 is inclusive of 3.7, according to my sequential evaluation of the assertions using the CASE construct. Similarly, Carol White, a student with a 3.5 GPA, received a "Good" grade. David Green, who had a GPA of 2.9, was given a "Probation" grade using the ELSE clause. Lastly, because the GPA column contained no NULL values, all 50 students had a non-NULL status.

### A4
This pertains to the email domain of students who enrolled after January 1, 2024. Out of 50 students, 25 were returned by the query. Since every student has that domain email, the email filter did not reduce the result set when I used LIKE and % to detect words that start with email. I looked straight at the names and emails to make sure the WHERE clause was working properly. Additionally, I checked the enrollment_date field to make sure there were no records with enrollment dates before 2024-01-01. The enrollment date of 01-SEP-24 is shared by a number of students (rows 17-25), which I think explains why they do not clearly separate themselves from one another. Relative ordering is only impacted by the ORDER BY when the values differ.

## Section B: Aggregation and Grouping

### B1
Five of the six departments were found by the query. I ran a MINUS query of DEPARTMENTS.department_name against DISTINCT employees.department to make sure this wasn't a query error, which discovered that there are presently no personnel allocated to the "English" department. B1 groups are made up of employees.department. A department with no employees accurately generates no row; therefore, there is no average to compute.

### B2
To ensure that any unmatched courses would appropriately appear as 0 instead of 1, I performed a LEFT JOIN from courses to enrollments and counted e.course_id (not select *). I also ran SELECT COUNT(DISTINCT course_id) FROM enrollments, which shows 15, confirming that every course in the schema has at least one enrollment in this database. The query found all 15 courses without dropping any rows. Therefore, even though no row in my output actually appears as 0, I have verified that this is because there isn't a zero-enrollment course, not because my LEFT JOIN failed to preserve one.

### B3
Five courses were found: Database Management Systems (8), Web Development (6), PL/SQL Programming (9), Introduction to Programming (9), and Data Structures (6). I observed that HAVING >5 would automatically reject any course with zero enrollment regardless of join type, but LEFT JOIN in this case does not alter the outcome compared to an INNER JOIN.

### B4
47 out of 50 students were found by the query. A NOT IN subquery was used to identify the 3 students that were left out: Jack Anderson, Nick Roberts, and Paul Thompson, and a LEFT JOIN against ENROLLMENTS filtered to just those three names was used to back up the reason. All three returned NULL enrollment_id and NULL score, indicating that they had no enrollments at all (not simply ungraded ones). I verified that students with no gradable data are appropriately excluded by the score IS NOT NULL filter, and the reason for this is really missed enrollments rather than a problem with the average calculation.

### B5
One row was returned: average 3.39, lowest 2.7, and maximum 3.9. I looked into A1 to confirm that the highest was correct (Emma Davis at 3.9 was at the top of that sorted list), and independently validated the lowest by conducting an ORDER BY gpa ASC FETCH FIRST 1 ROW ONLY, which discovered Paul Thompson at 2.7. The lowest GPA student in the database likewise has no enrollment history.

## Section C: Joins

### C1
The query SELECT COUNT(*) FROM enrollments shows the same number of records as what I have, which is 70. This demonstrates that no enrollment was dropped because a student or course match was absent. When combined with ENROLLMENTS, the three students who have zero enrollments (Anderson, Roberts, and Thompson) should, in fact, return nothing.

### C2
All 15 courses were returned as expected. But after observing that the figure 750000 was repeated multiple times, I made the decision to check if the LEFT JOIN was flawed. There are ten "Computer Science" courses in the database, and each one has a budget of $750,000, according to my query SELECT course_name, department FROM courses. This is likely due to the fact that Computer Science is the most popular subject at the university, as seen by the large number of CS-related items in the course catalog. Because of this, the budget's repetition is entirely warranted, and the LEFT JOIN operation was carried out correctly.

### C3
This query returned 40 employees. I used the CASE keyword to check that the string "No Manager" should be shown if e.manager_id IS NULL. When I checked this query, I saw that all of the employees who shouldn't have a manager - John Manager, Emma Coordinator, David Professor, Anna Researcher, Julia Technician, Paul Engineer, Amy Professor, Laura Professor, and Tina Professor - now have "No Manager" listed as their manager. Simultaneously, the names of those employees who do have a manager are appropriately displayed (e.g., Sam Technician -> Daniel Technician, Vera Researcher -> Kyle Researcher). The total number of rows returned by the query is still 40, which is consistent with the total number of employees in the database.

### C4
I filtered WHERE e.student_id IS NULL after using a LEFT JOIN from students to enrollments to identify students without a matching row in enrollments. Three students: Jack Anderson, Paul Thompson, and Nick Roberts were returned as a result. The fundamental principle is the same as that of B4, but it uses a JOIN rather than a NOT IN; in theory, it's an anti-join. The same three students were discovered using both the no-rows JOIN method of C1 and the NOT IN method of B4. I very much believe that this is the correct response because there are three distinct ways to locate these three students.

### C5
With two LEFT JOINs from DEPARTMENTS, first to EMPLOYEES to obtain the manager name, and then to EMPLOYEES once more to obtain the employee count (based on e.department = d.department_name), the query retrieved 6 rows, which represent the departments. I added up all of the departments' employee counts (16+9+4+5+6+0 = 40), which precisely matches the total number of rows in the EMPLOYEES table, to make sure there were no duplicate rows. I verified that it is accurate because English reports 0 employees and manager_name is blank/NULL for that department. The manager_id column is truly NULL for English records (rather than a foreign key reference to some nonexistent employee).

## Section D: Subqueries

### D1
Used a two-level subquery: a second subquery retrieves matched student_ids from ENROLLMENTS, which the outer query compares against STUDENTS, while an inner subquery converts course_code 'CS202' to its course_id. This returned nine students, which matched the number of PL/SQL Programming enrollments discovered earlier in B2 (nine enrollments, tied for the highest in the sample). To verify the use of = instead of IN in the inner subquery, I confirmed that SELECT COUNT(*) FROM courses WHERE course_code='CS202' returns exactly 1. This also acts as an inherent safety check, because Oracle would have thrown a "single-row subquery returns more than one row" error otherwise.

### D2
7 out of 15 courses were returned. By comparing each course's actual average score side by side with the overall average (86.14), I was able to confirm this accurately: the next highest course, Web Development at 86.08, falls just below 86.14 by 0.06, a close difference that verifies the correlated subquery is performing an exact numerical comparison rather than some arbitrary threshold. The seven returned courses (Machine Learning 93.75 down to Business Communication 86.33) all clearly exceed 86.14. The true margin between Web Development and the overall average may differ slightly from what is displayed here, but the outcome direction (excluded) is clear either way, because this verification query rounds both averages to two decimals for display, whereas D2 compares unrounded averages.

### D3
Each employee's salary was compared to the maximum within their own department using e.salary = (SELECT MAX(salary) FROM employees e2 WHERE e2.department = e.department). This returned five rows, one for each department that had employees. English has no employees, which is compatible with its absence here (confirmed earlier in B1 and C5). Every returned employee's salary is above their department's average (e.g., Tina 98000 vs. Mathematics avg 82500; Amy 102000 vs. Computer Science avg 71687.5), which is expected since a group's maximum is always >= its average. I cross-checked each result against my B1 average salary figures. There were no salary ties for first place in this dataset since no department returned more than one employee; nonetheless, the = comparison (instead of a row-limiting construct like ROWNUM=1) would have returned multiple employees if any had tied for the highest salary.

### D4
0 rows were retrieved. It was previously confirmed in B2 that each of the 15 courses had at least one enrollment (COUNT(DISTINCT course_id) = 15). This is the expected outcome rather than a bug. Additionally, I specifically verified enrollments.course_id for NULLs (SELECT COUNT(*) FROM enrollments WHERE course_id IS NULL), which displayed a result of 0. This is important because NOT IN also returns zero rows for every outer row if its subquery contains even one NULL. Since the data contains no NULL course_ids, my query was safe.

## Section E: Data Definition & Manipulation

### E1
ALTER TABLE students ADD advisor_id NUMBER REFERENCES employees(employee_id); was successfully executed. The methods of verification used were: a direct query against user_tab_columns confirmed the new column (NUMBER, nullable = Y), and DESCRIBE students displayed the new ADVISOR_ID NUMBER column without a NOT NULL constraint.

### E2
Ran UPDATE employees SET salary = salary * 1.05 WHERE department = 'Engineering'; the result was "6 rows updated," precisely matching the number of employees in the department. Julia 50400, Paul 75600, George 79800, Kyle 89250, Patricia 80850, and Vera 63000 were displayed when the SELECT was rerun. This precise match with every hand-calculated predicted value confirmed that the 5% raise was applied successfully to the correct department, exactly once.

### E3
The DELETE statement (DELETE FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;) was used to successfully remove these five records on the first try. This was verified by rerunning the same identifying SELECT afterward, which returned zero records. Since those matching rows were no longer there, a subsequent execution of the identical DELETE statement accurately reported "0 rows deleted."

### E4
17 rows were retrieved, which shows that out of 50 students, only 17 had a GPA >= 3.7. The GPAs were also sorted in descending order using the ORDER BY keyword inside the view. This was also verified by SELECT * FROM honor_roll. The names with the top GPA of 3.9 (Opal, Sara, Chloe, Kate, Emma) have repeatedly been displayed throughout the execution, which means this is consistent with the data.
