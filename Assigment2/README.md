Assignment 2

Mugisha Freddy 
 20251SEN002

 Section A

 1. A1a

I used a normal SQL query with the `COUNT` function. I also used `NVL`, which is useful for handling `NULL` values. It takes two arguments: the value to check and the value to use when the first value is `NULL`.

For this query, I used a correlated query in the `SELECT` statement instead of joining the `courses` table directly with the `departments` table. If I joined the courses and employees directly to departments, the employees could multiply the course records and give incorrect totals.

I learned how to handle `NULL` values properly using the `NVL` function. The main challenge was getting correct results when some values were `NULL`.

 2. A1b

This was mainly a simple `GROUP BY` and `HAVING` query. I used it to display departments where the total salary bill was greater than the department budget.

The query was similar to what we had already learned, so there was not much new for me in this part. The output also helped confirm that the query was working correctly.

 Section B

1. B1

I used an `IF` statement to check whether the number of credits was greater than 3 and set the result to `TRUE`. Since Boolean values cannot be directly concatenated with text, I used `CASE WHEN` in the output to display the result properly.

I learned how to use `CASE WHEN` when I need to include a Boolean-type result in an output message. The main challenge was understanding how to combine the Boolean condition with the displayed text.

 2. B2

I used `SELECT INTO` to get the four required values from the `courses` table for the Machine Learning course with ID 110.

I also used `%TYPE` when declaring the variables. This means the variables automatically use the same data type as the related table columns, so I did not have to manually specify the data type.

The `IF` statement checks whether `max_students` is less than or equal to 25. If it is, the program displays **"Limited Seats Available."** If the condition is false, nothing else is displayed.

I learned how useful `%TYPE` can be when working with existing table columns. My main challenge was understanding how to correctly use `%TYPE` as required by the question.

3. B3

In this query, I used `%ROWTYPE` so that one variable could hold the values of an entire employee row instead of declaring many separate variables.

I also used `EXTRACT(YEAR FROM ...)` to get the year when the employee was hired. Then I used `MONTHS_BETWEEN` together with `TRUNC` to calculate the number of months between the employee's hire date and the current date using `SYSDATE`. I divided the result by 12 to get the approximate number of years of service.

When using `%ROWTYPE`, I learned that individual values are accessed using a dot, followed by the column name.

I learned more about `EXTRACT`, `TRUNC`, `MONTHS_BETWEEN`, and `SYSDATE`. The main challenge was understanding how `%ROWTYPE` works and how to calculate the employee's years of service correctly.

Section C

1. C1

I used `%TYPE` to declare the variable, although `%ROWTYPE` could also have been used in another approach. The important thing was making sure the variable had the correct data type.

I also learned that putting `v_salary` inside brackets helps make it clear that I am working with a numeric value rather than treating it like a string.

 2. C2

This query was about checking course availability. Most of the query worked normally, but at first I used `HAVING` to check the condition for `course_id = 103`.

After reviewing the query, I changed it to `WHERE`, which was the correct choice because the condition was being applied to the rows before grouping.

I learned the difference between `WHERE` and `HAVING` and when each one should be used.

 3. C3

Most of the concepts used in this query had already been covered in the previous questions. Therefore, I mainly applied the techniques I had already learned, such as variables, conditions, and PL/SQL statements.

Section D

 1. D1

I used `CASE WHEN` to calculate the grade and compare the calculated grade with the stored grade. The results matched, which showed that the calculation was correct.

This helped me understand how `CASE WHEN` can be used to create conditions and compare results inside a query.

 2. D2

I used `%ROWTYPE` to get a copy of the complete row instead of creating a separate variable for every column.

I also used two `CASE` statements. One was used as part of the main logic, while another was placed directly inside the output statement. This helped reduce the amount of code and made the program simpler.

I learned how `CASE WHEN` can be placed directly inside an output statement. At first, this was a little challenging, but after understanding the structure, it became easier.

3. D3

For this query, I used a `LIKE` condition inside `CASE WHEN` to check the required values. I also used an `IF` statement to determine whether an employee should be promoted.

There was not much difficulty with this question because the main concepts had already been covered in the previous sections.

 Section E

1. E1

I used the `LOOP`, `EXIT WHEN`, and `END LOOP` statements to repeat the process and add the values together until I got the final totals.

The output was a little longer because I was building the solution while working through the question, and I did not declare all the variables in advance unless they were necessary.

One challenge I faced was accidentally setting the `course_id` to 100 at first, even though there was no data for that ID. This caused errors and made it difficult to understand what was wrong because some SQL Developer error messages were not very clear.

I learned that it is important to carefully check the values being used in a query before running the program.

 2. E2

This was probably the hardest task for me because it introduced an explicit `CURSOR`.

I created the `c_report` cursor to retrieve the `employee_id`, salary, and names of employees in the Computer Science department. To use the cursor, I first had to open it and then close it after finishing the work.

Before starting the `WHILE` loop, I fetched the first employee. Inside the loop, I fetched the next employees one by one. I also used `WHILE c_report%FOUND LOOP`, which means the loop continues as long as the cursor is finding records.

I used two `IF` statements. One was used to find the highest-paid employee, while the other was used to count employees in different salary categories. Some values did not fall into the specified categories, so I kept the conditions according to the instructions.

I learned how an explicit cursor works and how to use a `WHILE` loop with a cursor. The cursor was challenging because I had to spend more time understanding how to open it, fetch records, check `%FOUND`, and move through the employees one by one.

 3. E3

I used a `FOR` loop to go through the student IDs from 1001 to 1010. The loop increases the value by 1, so it checks every ID within that range, including the starting and ending values.

I learned that conditions in a `FOR` loop must be written carefully so that the program follows exactly what the question asks.

The main challenge was dealing with several conditions at the same time and making sure that all the variables had the correct names.
 Section F

 1. F1

This question combined many of the concepts we learned throughout the assignment. I used several PL/SQL techniques together and also learned how to use `TO_CHAR`.

For the salary categories, I used the following ranges:

*Category 1: 0–49,999
*Category 2: 50,000–59,999
*Category 3: 60,000–79,999
*Category 4:80,000–99,999
Category 5: 100,000 and above

This question helped me understand how different PL/SQL concepts can be combined to solve one problem.

Section G

 1. G1

For this question, I used `DENSE_RANK` in SQL and compared the result with the PL/SQL cursor approach. As shown in the outputs, both approaches produced the same results.

However, I prefer the SQL approach because it achieves the same result with fewer lines of code. The cursor approach requires more steps and more manual calculations.

With SQL, operations such as finding the maximum salary, counting employees, and creating rankings can be done easily using built-in functions. With the PL/SQL cursor, I had to manually go through the employees, count them during the iteration, and use `IF` statements to keep track of the highest salary.

SQL is also easier to modify because fewer lines of code are involved. With PL/SQL, changing the logic can require modifying several parts of the program.

The main lesson I learned from this section is that even though PL/SQL gives us more control and can look more powerful, it is not always the best choice. Some tasks are better handled directly by SQL because SQL is already designed to perform operations such as filtering, grouping, counting, ranking, and finding maximum values.

At first, I did not clearly see the difference between the two approaches, but after comparing the results and the amount of work involved, I understood that it is better to use SQL when SQL can already perform the required operation efficiently.
