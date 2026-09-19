# Assignment 1 Testing Process
## 27974 Semigabo Irakoze Klevis
I tested each question as shown below: 

### Section A: 
1. **A1**: I used simple SELECT statements and WHERE to get the required condition, and since we have no GPA column we can't see the descending order so I had to add a temporary gpa column to see it
2. **A2**: To check if department is Computer Science and credits is exactly 4 for each row I had to test by adding department and credits column to confirm.
3. **A3**: To test this I used two different tests: I had to make sure that 50 rows were selected since this query affects each row equally and after I added a gpa column and ORDER BY so I can see a list where all Honors, Good and Probation follow each other in that order.
4. **A4**: I added an email column to test if the emails end with @email.com and since we already have the enrollment_date column, we can easily see that the date is above 2024-Jan-01

### Section B: 
1. **B1**: I checked DISTINCT departments in employees to see how many of them match the output. The employees table has 5 distinct departments but since we used LETT JOIN we will get an extra department with NULL on avg_salary. I manually got SUM from employees salary and COUNT to match the results I got on the query results.
2. **B2**: To check proper working, I used all 3 JOINs to check if there were courses without enrollments. 
3. **B3**: I tested by using the similar query above then adding HAVING that would bring the exact same results as the above but now with only courses that have more than 5 students enrolled
4. **B4**: After getting the results I had to make sure that the condition works. So I ignored the condition line to see if some of the students has a NULL value and there it was. One of the  students had a NULL value and then I used COUNT(enrollment_id) to see if the total matches all enrollments in the table. and since they covered all, there was no need for further testing.
5. **B5**: To check I added a line to COUNT(enrollment_id) and SUM(score) to manually calculate the average of 3 random students and it worked so the query works. First I used only JOIN and got only 49 students and all we needed is all (50) students.

### Section C:
1. **C1**: This is straightforward, testing is done by seeing that results match the number of rows of the enrollments. I have 73 rows in enrollments so I have 73 results.
2. **C2**: I had to get the rows count to match the actual number of rows in courses table. I added department name column to check if courses with the same department have the same budget
3. **C3**: With this only applying on the employees table, then the rows have to be equal to 40 as it was and then I checked if the employees that have no managers have the proper "No manager" placeholder. I saw that since both those actually had no values it wasn't null instead it had spaces and NVL argument doesn't apply when it's not null. I had to check if it was actually NULL or spaces. I saw that it was not working so inside the NVL I added NULLIF so that if it returns spaces then we can automatically turn to NULL so that NVL will return 'No Manager'. 
4. **C4**: I had to test by removing the filter and see the whole list of students and it was obvious only one student has NULL value.
5. **C5**: My process was counting the total employees shown in the result and it didn't match the number of employees. To check if the query is right then I checked if every employee has a department. If the missing number matches the missing results then the query is fine. 
### Section D: 
1. **D1**: To test this subquery, I had to recreate a query that uses JOINs. When the one with JOINs matches this then it works. and is ready to use. I had to try using the CS202 course_id but with the table definition, my course_id doesn't reach CS202
2. **D2**: The two subqueries are tested by using the proper JOINs to test if they work properly. After testing with different methods, the  results are the same.
3. **D3**: For this subquery, I tested with the JOIN that does the same work and checked if both give the same results.
4. **D4**: This checks for courses without an enrollment and since every course has an enrollment I didn't want to hardcode for results so I got no results.

### Section E: 
1. **E1**: I selected all from table students to check if the table has advisor_id column now. and when describing the table you can see the reference to the employee_id column in employees table.
2. **E2**: To test, I first checked the current salary and I checked their salaries after I increased the salary and it should reflect a 5% raise.
3. **E3**: The question is already a test, the query you run first will be used to check after the delete query is run.
4. **E4**: By selecting all from honor_roll, we can see the values inside match the query

### Section F: 
1. **F1**: I tested by verifying how the results look, we first get people with same enrollment dates then they will be ordered according to gpa then they can be ranked accordingly from 1.
