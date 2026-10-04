# PL/SQL Assignment 2


Student Name: Alaa Balhusn
Student ID: 28530
Database:** Oracle Database
Tool:** Oracle SQL Developer
Schema/User:** ALAA

---

## 1. Assignment Overview

This assignment focuses on Oracle SQL and PL/SQL programming. It covers SQL queries, variables, `%TYPE`, `%ROWTYPE`, `DBMS_OUTPUT`, conditional statements, `CASE`, loops, and combining SQL with PL/SQL.

The assignment was completed and tested using the Oracle database schema provided in the install/configuration guide. The database contains 50 students, 15 courses, 75 enrollments, 40 employees, and 6 departments.

---

## 2. Approach Used

I completed the assignment section by section, starting with the SQL recap in Section A and then moving through variables, conditional statements, loops, the combined challenge, and the final SQL comparison.

For each task, I first wrote the required SQL or PL/SQL code, then executed it in Oracle SQL Developer and checked the output against the task requirements. I used `%TYPE` and `%ROWTYPE` where required and used the specific programming construct requested by each question, such as `WHILE`, `FOR`, `CASE`, and `IF/ELSIF/ELSE`.

---

## 3. Database Environment

The assignment was tested using:

* **Database:** Oracle Database
* **Client:** Oracle SQL Developer
* **Schema:** ALAA
* **Output:** `DBMS_OUTPUT`

Before running PL/SQL blocks, I enabled server output using:
SET SERVEROUTPUT ON


## 4. How to Run the SQL and PL/SQL Queries

Follow these steps to run the assignment:

### Step 1: Open Oracle SQL Developer

Open Oracle SQL Developer and connect to the **ALAA** database user/schema.

### Step 2: Open the Assignment SQL File

Open the `.sql` file containing the assignment solutions.

### Step 3: Enable DBMS_OUTPUT

Before running PL/SQL blocks, execute:
SET SERVEROUTPUT ON
```

Make sure the **DBMS Output** panel is enabled in SQL Developer so that the results of `DBMS_OUTPUT.PUT_LINE` can be displayed.

### Step 4: Run the SQL Queries

Run the plain SQL queries in **Section A** and **Section G** normally.

These queries do not require a PL/SQL `DECLARE` or `BEGIN` block.

### Step 5: Run the PL/SQL Blocks

For Sections B, C, D, E, and F, execute each anonymous PL/SQL block separately.

Each block ends with:
/


The `/` tells Oracle SQL Developer to execute the PL/SQL block.

### Step 6: Check the Output

After running each task, check the results in the **Script Output** or **DBMS Output** panel.

I compared the actual database results with the requirements and sample layouts given in the assignment.

### Step 7: Check Section E2 Against Section A1(a)

The Computer Science salary figures from **A1(a)** were used to verify the results from **E2**.

The E2 report produced:

* Total Employees: 16
* Total Salary Bill: RWF 1,147,000
* Average Salary: RWF 71,687.5
* High Earners: 5
* Low Earners: 4
* Highest Paid: Amy Professor - RWF 102,000

These figures were also reproduced by the G1 SQL query.

---

## 5. Section A – SQL Recap

Section A continued the SQL skills from Assignment 1.

### A1(a)

I used a `LEFT JOIN` between `DEPARTMENTS` and `EMPLOYEES` so that departments without employees would still appear. I used a correlated subquery to count courses for each department and ordered the result by total salary bill in descending order.

### A1(b)

I used `GROUP BY` to calculate the total salary for each department and `HAVING` to return only departments where the total salary exceeded the department budget.

### Why joining EMPLOYEES and COURSES directly can give wrong counts

Joining `EMPLOYEES` and `COURSES` directly to `DEPARTMENTS` in the same query can produce multiple rows for the same department because employees and courses are independent sets of records. This can multiply the rows and cause employee counts and salary totals to be incorrectly inflated.

The output from A1(a) was also used later to verify the Computer Science results in E2.

---

## 6. Section B – Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT

Section B focused on declaring variables and retrieving database values.
B1 – Variables and DBMS_OUTPUT

This task demonstrates how to declare and initialize different PL/SQL variable types, including `VARCHAR2`, `NUMBER`, `DATE`, and `BOOLEAN`. I used these variables to store the course name, number of credits, semester start date, and to determine whether the course is considered a heavy course based on its credits.

The Boolean value was converted to text (`TRUE` or `FALSE`) before displaying it because `DBMS_OUTPUT.PUT_LINE` cannot directly print a Boolean value.

B2 – Variables and DBMS_OUTPUT

I declared different PL/SQL variable types, including VARCHAR2, NUMBER, DATE, and BOOLEAN. I initialized the variables with course information and a semester start date, then used DBMS_OUTPUT to display the values, converting the Boolean result to text because DBMS_OUTPUT.PUT_LINE cannot directly print a Boolean.

B3 – Employee Information Using %TYPE

I used %TYPE variables to store values retrieved from the EMPLOYEES table. The block displayed the employee's full name, department, salary, hire year, and the number of complete years worked.

`DBMS_OUTPUT.PUT_LINE` was used to display the results of the PL/SQL blocks.

---

## 7. Section C – Conditional Statements

C1 – Employee Commission Checker

I retrieved the salary and commission information for an employee and used IF/ELSIF/ELSE to classify the employee based on these values. I also calculated the employee's total potential earnings by adding the salary and possible commission.

C2 – Course Availability Checker

I retrieved the maximum capacity and current enrollment of a course and compared the two values. The IF/ELSIF/ELSE statements were used to determine whether the course was open, nearly full, or full based on the available seats.

C3 – Student Age and Enrollment Classification

I calculated the student's age using the date of birth and used conditional statements to classify the student based on age. I also checked the student's enrollment year and displayed the appropriate classification.
---

## 8. Section D – CASE Statements

D1 – Score to Grade Conversion

I retrieved the student's score and stored grade and used a searched CASE statement to convert the numerical score into a letter grade. I then compared the calculated grade with the stored grade and displayed whether they matched.

D2 – Department Budget Status

I used a simple CASE statement to assign a building code according to the department. A second CASE expression was used to determine the department's budget status based on its budget amount.

D3 – Employee Rank and Promotion

I used searched CASE statements to assign a rank number and rank title according to the employee's job title. I then used an IF statement to determine whether the employee was eligible for promotion.

---

## 9. Section E – Loops

Section E demonstrated three different types of loops.

### E1 – Basic LOOP

A basic `LOOP` was used to add courses until the total number of credits reached at least 15.

The final result was:

* Total Credits: 17
* Total Tuition: RWF 2,550,000
* Average Cost per Credit: RWF 150,000

### E2 – WHILE LOOP

A `WHILE` loop was used to process employees in the Computer Science department.

The final report was:

* Total Employees: 16
* Total Salary Bill: RWF 1,147,000
* Average Salary: RWF 71,687.5
* High Earners: 5
* Low Earners: 4
* Highest Paid: Amy Professor - RWF 102,000

These results were checked against A1(a).

### E3 – Numeric FOR LOOP

A numeric `FOR` loop was used to process student IDs from 1001 to 1010.

The program calculated GPA performance and course-load categories for each student and counted the number of students in each performance group.

The testing produced:

* Students Printed: 10
* Summa Cum Laude: 1
* Magna Cum Laude: 2
* Cum Laude: 2
* Satisfactory: 3
* Probation: 2

---

## 10. Section F – Combined Challenge

F1 combined several concepts from the previous sections into one anonymous PL/SQL block.

The program used `%ROWTYPE` to retrieve the complete record for employee 5, calculated years of service, classified the employee using `IF/ELSIF/ELSE`, assigned a pay grade using `CASE`, and used a `FOR` loop to analyze the employee's department.

The final test produced:

* Employee: Tom Engineer
* Department: Computer Science
* Years of Service: 7.1
* Service Status: Senior Staff
* Salary: RWF 80,000
* Pay Grade: 4
* Raise Status: Raise recommended
* Proposed Salary: RWF 88,000
* Department Colleagues: 15
* Department Highest Salary: RWF 102,000
* Colleagues Earning More: 2

---

## 11. Section G – SQL Comparison

G1 used one plain SQL query to produce the same Computer Science salary statistics generated by E2.

The SQL query returned:

* Total Employees: 16
* Total Salary Bill: RWF 1,147,000
* Average Salary: RWF 71,687.5
* High Earners: 5
* Low Earners: 4
* Highest Paid: Amy Professor
* Highest Salary: RWF 102,000

The G1 results matched the E2 results.

### E2 vs G1

E2 uses a PL/SQL `WHILE` loop, which is useful when procedural logic and step-by-step processing are required. G1 uses a single SQL query and is simpler and more efficient for generating a summary report directly from the database. In practice, I would use the SQL approach for this type of report because the calculations can be performed directly by the database without procedural looping.

---

## 12. Testing Process

I tested the SQL and PL/SQL tasks directly in Oracle SQL Developer.

For each task, I:

1. Read the required construct and output format.
2. Wrote the SQL or PL/SQL solution.
3. Enabled `SERVEROUTPUT` where required.
4. Executed the code in Oracle SQL Developer.
5. Checked the output for errors.
6. Compared the results with the assignment requirements.
7. Used actual database values rather than manually entering calculated results.
8. Took screenshots of the code and execution results for the PDF report.

All completed tasks executed successfully without Oracle errors.

---

## 13. Challenges Faced

One challenge was making sure that the required programming construct was used exactly as requested. For example, the assignment required a `WHILE` loop for E2 and a numeric `FOR` loop for E3, so I had to make sure the solutions used those specific techniques.

Another challenge was checking that results produced by different approaches were consistent. In particular, I compared the Computer Science salary report from A1(a), E2, and G1 to confirm that the employee count, salary totals, average salary, and highest-paid employee were consistent.

I also had to pay attention to Oracle syntax and data types, especially when using `%TYPE`, `%ROWTYPE`, `CASE`, dates, and `DBMS_OUTPUT`.

---

## 14. Lessons Learned

This assignment helped me understand the difference between SQL and PL/SQL more clearly. SQL is useful for retrieving and summarizing data directly, while PL/SQL is useful when procedural logic, variables, conditions, and loops are needed.

I also learned how `%TYPE` and `%ROWTYPE` make PL/SQL variables safer because their types are based on the database structure. The assignment also improved my understanding of `IF/ELSIF/ELSE`, `CASE`, `LOOP`, `WHILE`, and `FOR` statements.

Finally, comparing A1(a), E2, and G1 showed me the importance of validating results using more than one approach.

---

## 15. Conclusion

The assignment was completed and tested using Oracle SQL Developer and the provided database schema. The SQL and PL/SQL solutions were executed successfully, and the results were checked against the requirements and against related tasks where appropriate.

The assignment improved my practical understanding of Oracle SQL and PL/SQL, especially variables, conditional statements, loops, aggregate functions, joins, subqueries, and combining SQL with procedural programming.
