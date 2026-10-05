## INSY 8311 – Assignment 2

### Student Information

Name: cadeau fabrice kelly
 ID: 20252SEN042
Course: INSY 8311 – Database Development with PL/SQL

### Approach

I completed the assignment using Oracle SQL*Plus and the LECTURER schema. I enabled DBMS_OUTPUT first, then worked through each task one at a time.

For Section A, I used SQL queries to create the department and salary summaries. For Sections B to F, I wrote anonymous PL/SQL blocks using variables, `%TYPE`, `%ROWTYPE`, IF/ELSIF/ELSE, CASE statements, and the required LOOP, WHILE, and FOR loops.

I checked the loop results against the data in my database. I also compared the Computer Science salary totals from E2 with the results from A1(a) and G1 to make sure they matched.

### What I Learned

I learned how PL/SQL combines regular SQL with programming features. I got practice using `SELECT INTO`, `%TYPE`, `%ROWTYPE`, conditions, CASE expressions, and different kinds of loops.

I also learned that it is important to check intermediate results. A PL/SQL block can run without errors and still give the wrong answer if the logic is not quite right.

### Challenges Faced

One challenge was getting the WHILE loop to process all the Computer Science employees instead of just one. I fixed it by making the loop move through the employee IDs and add up the required totals.

I also ran into an issue with the enrollment data. The assignment uses enrollment ID 5 for D1, but that ID was not in my database. The enrollment IDs in my database ranged from 214 to 278, so I tested the grading logic using an existing enrollment record and checked that the calculated grade matched the grade already stored.

### Verification

The E2 Computer Science salary report showed:

- Total employees: 16
- Total salary bill: RWF 1,327,795.91
- Average salary: RWF 82,987.24
- High earners: 12
- Low earners: 2
- Highest paid: Amy Professor – RWF 118,077.75

G1 returned the same figures, which helped confirm the salary calculations.

E1 completed with 17 credits and total tuition of RWF 2,550,000. E3 processed students 1001 to 1010 and assigned the required performance categories.

### Conclusion

This assignment helped me understand how SQL and PL/SQL work together. I got more comfortable using variables, conditions, CASE statements, and loops, and learned to check my results carefully. Some parts required fixing and testing again, but working through them helped me understand the logic better.