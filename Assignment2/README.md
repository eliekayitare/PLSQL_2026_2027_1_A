# Assignment 2 
## 27974 Semigabo Irakoze Klevis
The approach I used, the lessons I learned and the challenges I faced on each query are shown:

### Section A: 
1. **A1a**: I used a normal  SQL query and the COUNT function as usual, but we then used NVL, which handles NULL values and takes two arguments: the value, then the placeholder in case the value becomes NULL. The best correlated query had 
to be used in SELECT instead of joining courses with the departments table. Joining the courses and employees directly to departments would make misleading output due to employees multiplying the courses and making courses more than they should be. I learned about the way to handle stubborn NULL values using NVL functions. It solved the challenge where some values were misleading due to having NULL values.

2. **A1b**: This is a simple GROUP BY and HAVING query where we display info about departments where the salary bill is greater than the budget. No new query from the first one, and the output confirms that it is correct. I learned nothing new because it was just the usual GROUP BY and HAVING query. 

### Section B: 
1. **B1**: I used an IF statement to set TRUE for credits where credits are more than 3. Then, because boolean cannot be 
concatenated, I used CASE WHEN inside the output itself. I learned how to concatenate using CASE because you can't easily add Booleans.

2. **B2**: Using SELECT INTO, I fetched all 4 values from the courses table into the variables for the Machine Learning course that has ID 110. I also added %TYPE in the declaration so that I don't have to add the data type manually, and that 
variable will use the data type of the values it is going to change. Also, the IF statement checks if max_students is less
than or equal to 25; then it displays "Limited Seats Available", but if not, then no other condition. I learned about using %TYPE in case you don't want to add variables for existing columns manually. I was challenged on the instructions to use %TYPE. 

3. **B3**: This query uses %ROWTYPE on a variable, and that variable will act as a dictionary. It keeps most of the values under that variable. Then I used the EXTRACT(YEAR FROM...) function that extracts the year the employee was hired. Then I used TRUNC(MONTHS_BETWEEN(first_date,second_date)) to calculate how many months are between today's date (SYSDATE) and the
hire_date, and then we divided them by 12 to get the exact number of years to see the number of service years. Also, to 
access values from a %ROWTYPE, you access it using a dot, then the value name. I learned to use EXTRACT, TRUNC and SYSDATE. I was challenged on how to use %ROWTYPE and calculate the years she's worked. 

### Section C:
1. **C1**: I used %TYPE but I would also have used %ROWTYPE but it all works. I learned about adding v_salary in brackets to make the program know we are adding numbers, not strings.
2. **C2**: Course Availability Check. Everything worked normally except that I had used HAVING for condition checking on 
course_id=103 instead of WHERE, and after fixing it, it worked perfectly well. I learned how to place conditions
when choosing between WHERE and HAVING properly.
4. **C3**: Everything done in this query has been used and explained in the previous queries.
### Section D: 
1. **D1**: I used a CASE WHEN to properly assign our computed grade so that we it to the stored grade and it was a match.
2. **D2**: I used the usual %ROWTYPE to get a copy of the whole row instead of each variable. then we used two cases. One outside and one inside the output line to save time and write simpler code. I learned how to use CASE WHEN inside the output line, and it was also a challenge at first.
4. **D3**: I did add the WHERE LIKE inside CASE WHEN. And I used an IF statement to check for promotion. Nothing was a challenge, as we covered previously. 

### Section E: 
1. **E1**: By using the LOOP EXIT WHEN END LOOP, the program runs an iteration that sums up and up every variable so that we get totals in the final. The output was a bit longer because I was thinking at the spot and had no variable placeholder was declared before unless where necessary. I learned how to make sure you have properly set the right values because I had accidentally set course_id initially as 100 and it has no data. That was the challenge beacuse I was getting errors and the SQL developer errors are a bit ambiguous.
2. **E2**: This task is quite the hardest so far. It introduces the CURSOR so I created the c_report CURSOR that gets employee_id,salary, and names for Computer Science department employees. To use the cursor you have to OPEN it, then CLOSE it at the end of using it. And before the loop we fetch the first employee but for getting other employees, we fetch other employees inside the loop. Also the while loop has a new feature namely the WHILE c_report%FOUND LOOP so the loop will only run if The cursor have found values. Also I had 2 IFs, one to check for the highest earner and the second to check for how many types of earners in each category but the condition doesn't include some values, so I let it be like that instead. I learned the operations of an EXPLICIT cursor and WHILE LOOP using the CURSOR. The cursor was challenging, I had to do some extensive research and understand how to iterate for other employees.
3. **E3**:  A FOR Loop gets each value on the increment of 1, including even the boundaries. So for 1001 to 1010, it will display each and every student with the ID inside that range. I learned to make conditions carefully so that it works 
properly as instructed. The challenge is due to having many conditions and forgetting to name variables as they should

### Section F: 
1. **F1**: This was a combination of everything we learnt in this assignment all combined. I also learned about TO_CHAR. I used these conditions for pay grade category: 
--Category 1: 0-49999
--Category 2: 50000 to 59999
--Category 3: 60000 to 79999
--Category 4: 80000 to 99999
--Category 5: 100000+ 

### Section G:
1. **G1**: I did this simple query with the DENSE_RANK and as seen, everything in both outputs is exactly the same. 
But I prefer the SQL approach because it is does its job in
few lines while Cursor does a lot of work and repetitive aggregation. SQL is good for this essentially and with 
the PL/SQL code, we were doing the work SQL was designed to do. SQL does summary easily. SQL is easy to modify 
while PL/SQL requires more work to modify. The performance is better with SQL. With PL/SQL we had to do the 
calculations manually like counting each employee after the iteration and using IF when I want to know the highest 
salary yet MAX from SQL does that with ease. I learned that even though PL/SQL looks more intelligent but it does
work that should otherwise be calculated by SQL itself instead. I didn't see it at first but now I do.

Done & Completed by Semigabo Irakoze Klevis ID 27974 on 02 Oct 2026.
