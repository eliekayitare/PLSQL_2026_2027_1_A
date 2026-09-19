# Assignment 1 Testing Process
## 27974 Semigabo Irakoze Klevis
I tested each question as shown below: 

### Section A: 
1. **A1**: I used simple SELECT statements and WHERE to get the required condition, and since we have no GPA column we can't see the descending order so I had to add a temporary gpa column to see it
2. **A2**: To check if department is Computer Science and credits is exactly 4 for each row I had to test by adding department and credits column to confirm.
3. **A3**: To test this I used two different tests: I had to make sure that 50 rows were selected since this query affects each row equally and after I added a gpa column and ORDER BY so I can see a list where all Honors, Good and Probation follow each other in that order.
4. **A4**: I added an email column to test if the emails end with @email.com and since we already have the enrollment_date column, we can easily see that the date is above 2024-Jan-01

### Section B: Aggregation and Grouping
1. **B1**: I checked DISTINCT departments in employees to see how many of them match the output. The employees table has 5 distinct departments but since we used LETT JOIN we will get an extra department with NULL on avg_salary. I manually got SUM from employees salary and COUNT to match the results I got on the query results.
2. **B2**: To check proper working, I used all 3 JOINs to check if there were courses without enrollments. 
3. **B3**: I tested by using the similar query above then adding HAVING that would bring the exact same results as the above but now with only courses that have more than 5 students enrolled
4. **B4**: 
5. **B5**: 

### Section C: Joins
1. **C1**: 
2. **C2**: 
3. **C3**: 
4. **C4**: 
5. **C5**: 
### Section D: Subqueries
1. **D1**: 
2. **D2**:
3. **D3**: 
4. **D4**: 

### Section E: Data Definition & Manipulation
1. **E1**: 
2. **E2**: 
3. **E3**:
4. **E4**: 

### Section F: Bonus
1. **F1**: 
