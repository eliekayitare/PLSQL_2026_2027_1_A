# Assignment 1 Testing Process
## 27974 Semigabo Irakoze Klevis
I tested each question as shown below: 

### Section A: 
1. **A1**: I used simple SELECT statements and WHERE to get the required condition, and since we have no GPA column we can't see the descending order so I had to add a temporary gpa column to see it
2. **A2**: 
3. **A3**: 
4. **A4**: 

### Section B: Aggregation and Grouping
1. **B1**: 
2. **B2**: 
3. **B3**: 
4. **B4**: 
5. **B5**: 

### Section C: Joins
1. **C1**: 
2. **C2**: 
3. **C3**: 
4. **C4**: 
5. **C5**: 
### Section D: Subqueries
1. **D1**: Tested subquery to find student names enrolled in "PL/SQL Programming" (CS202).
2. **D2**: Tested correlated subquery comparing course average scores against overall average score.
3. **D3**: Tested correlated subquery finding employees with the highest salary in their respective departments.
4. **D4**: Tested `IN` subquery identifying courses with zero enrollments.

### Section E: Data Definition & Manipulation
1. **E1**: Tested `ALTER TABLE` statement adding `advisor_id NUMBER` referencing employees.
2. **E2**: Tested `UPDATE` statement raising "Engineering" department salaries by 5%.
3. **E3**: Tested confirmation `SELECT` query followed by the corresponding `DELETE` statement for active status, 'C' grade, and score < 73.
4. **E4**: Tested creation of the `honor_roll` view and the validation `SELECT * FROM honor_roll` query.

### Section F: Bonus
1. **F1**: Tested window functions (`RANK()` / `DENSE_RANK()`) grouped by enrollment date cohorts.
