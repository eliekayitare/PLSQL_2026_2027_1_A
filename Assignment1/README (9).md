# SQL Queries Testing Report

**Name:** Ishimwe Divin  
**Student ID:** 29524  
**Assignment:** Assignment 1 (SQL)

## Testing Process

I didn't run the whole script at once. I ran the queries one at a time in Oracle SQL Developer, because if something breaks it's much easier to know which query did it. For each one I first checked that it ran without an error. After that I read the output: are the columns the right ones, does the number of rows make sense, and is this really what the question asked for? For anything that changes data I only used `commit` once I was sure about the result, and before the delete I ran a `select` with the same `where` so I could see which rows were about to disappear.

## Section A: Filtering, Sorting, and Expressions

### A1: Students with a GPA of 3.5 or higher

Simple filter: `where gpa >= 3.5`, then `order by gpa desc` so the best students come first. The query returns first name, last name and email. Nobody below 3.5 showed up and the biggest GPA was at the top, so it did what I wanted.

### A2: Computer Science courses worth 4 credits

Two conditions joined with `and`, `credits = 4` and `department = 'Computer Science'`. I gave the instructor column the alias `instructor_name` because that is the name the question uses. Every row in the result had 4 credits and belonged to Computer Science.

### A3: Student standing

This is a `case` expression: Honors from 3.7, Good from 3.0, Probation for everything else. The order of the lines matters here. `case` stops at the first line that is true, so a student with 3.8 gets Honors and never reaches the Good line, and that is why Good doesn't need an upper limit. I paid attention to GPAs near 3.0 and 3.7 to make sure they landed in the right group.

### A4: Students with an email.com address

`like '%@email.com'` finds the emails that end with that domain, and `enrollment_date >= date'2024-01-01'` keeps only the students who enrolled in 2024 or later. I joined first name and last name with `||` so the result has one `student_name` column, and sorted by enrollment date. The oldest date in the output was in 2024, so the date condition works.

## Section B: Aggregation and Grouping

### B1: Average salary by department

Employees are joined to departments on the department name, then `avg(e.salary)` gives the average and `round(..., 2)` cuts it to two decimals. I grouped by department and ordered by the average, highest first. Each department appears once, which is what you want from a `group by`.

### B2: Number of students in each course

Here I used a `left join` from courses to enrollments. With a normal join, a course nobody enrolled in would disappear from the list, but with the left join it stays and shows 0. The count is `count(e.student_id)`. I group by `c.course_id` and the course name, so two courses with the same name can't be mixed into one row. The most popular course comes first.

### B3: Courses with more than 5 enrollments

Same query as B2, with `having count(e.student_id) > 5` added. I first wrote the idea as a `where` in my head, but that doesn't work because the count only exists after the grouping. That is exactly the difference between `where` and `having`. Only the busy courses are left in the result.

### B4: Average score per student

Students are joined to enrollments and I filter with `where e.score is not null`, because a missing score shouldn't count as zero and pull the average down. The average is rounded to one decimal with `round(..., 1)`, and the full name comes from `first_name || ' ' || last_name`.

### B5: Highest, lowest and average GPA

One `select` with `max(gpa)`, `min(gpa)` and `avg(gpa)`. There is no `group by`, so the result is a single row with the three numbers side by side.

## Section C: Joins

### C1: Students, courses and grades

Three tables, so two inner joins: enrollments to students and enrollments to courses. The result shows the student's full name, the course name, the grade and the score, because the question talks about the marks a student got. I picked a few students and compared their rows with the enrollments table, and they matched.

### C2: Courses and department budgets

A `left join` from courses to departments using the department name. I chose left so that every course is still listed, even if its department has no match in the departments table. In that case the budget is just empty.

### C3: Employees and their managers

This is a self-join. The employees table appears twice, once as the employee (`e`) and once as the manager (`m`), connected by `e.manager_id = m.employee_id`. People without a manager would have a null, so I used `nvl2()` to show `No Manager` instead. Nobody has an empty manager cell in the output.

### C4: Students with no enrollments

Start from students, `left join` enrollments, and keep the rows where `e.student_id is null`. A null on the enrollment side means the student has no match there, so they are not enrolled in anything. Those are the only students the query returns.

### C5: Departments, managers and headcount

This one needs employees twice again. The first copy (`m`) gives the department manager and the second copy (`e`) is used to count the people in that department. With `count(e.employee_id)` and `group by`, one row per department shows the department name, the manager's name and the total number of employees.

## Section D: Subqueries

### D1: Students enrolled in PL/SQL Programming

I worked from the inside out. The innermost query gets the course id where the course name is `PL/SQL Programming`, the middle one gets the student ids enrolled in that course, and the outer query turns those ids into names. I filter by the name and not by a code, so the query says the same thing as the question.

### D2: Courses scoring above the overall average

There are two averages to compare. The first subquery gives the average score of the current course and the second gives the average over all enrollments. If the first is bigger than the second, the course is returned.

### D3: Highest-paid employee in each department

A correlated subquery, meaning the inner query uses a value from the outer row. For each employee it looks up the maximum salary in the same department and keeps the employee only when the two salaries are equal. If two people share the top salary, both appear. That isn't a bug, they really are both the highest paid.

### D4: Courses with no enrollments

The subquery lists every course id that exists in enrollments, and the main query takes the courses that are `not in` that list. I added `is not null` inside the subquery on purpose, because `not in` gives no rows at all when the list contains a null.

## Section E: Data Definition and Manipulation

### E1: Adding the advisor column

`alter table` adds `advisor_id` to students, together with a foreign key to `employee_id` in the employees table. I didn't add a `commit` here because Oracle already commits DDL statements like this one by itself.

### E2: 5% raise for Engineering

A plain `update` with `salary = salary * 1.05` and `where department = 'Engineering'`. The `where` is the important part, since without it everyone in the company would get the raise. I compared some salaries before and after, and a department that isn't Engineering to make sure it stayed the same, and then I ran `commit`.

### E3: Deleting selected enrollments

I never run a `delete` first. I wrote the `select` with the same condition, status Active, grade C and score below 73 (all three together), and looked at the rows. They were the ones I expected, so I ran the `delete` with the exact same `where` and committed.

### E4: Honor roll view

The view `honor_roll` holds the full name, GPA and enrollment date of the students with a GPA of 3.7 or higher, ordered by GPA. To test it I ran `select * from honor_roll` and compared the result with the students table.

## Section F: Bonus

### F1: Ranking students by GPA

`rank() over (partition by enrollment_date order by gpa desc)`. The `partition by` makes the ranking start again from 1 for every enrollment date, and the `order by` gives rank 1 to the highest GPA. Students with the same GPA on the same date share the same rank. I looked at a few different dates to see that the numbering really restarts.

## Overall Result

In the end every query ran in Oracle SQL Developer and gave a result that matches its question. The ones that change data (E2 and E3) were committed only after I had checked them first.
