# How I operated on assignment with sql commands what results looked like.


## SECTION A: Filtering, Sorting, and Expressions

### A1: Students with GPA of 3.5 or higher

**Query**

select first_name, last_name, email 
from students where gpa >=3.5 order by gpa desc;

**Testing Results:**

I executed the command, 25 rows in students
table were affected and the result come order by gpa in descending order.



### A2: Courses have 4 credist and belong to Computer Science department

**Query**

select course_name, course_code, instructor
from courses where credits = 4 and department = 'Computer Science';


**Testing Results**

The query returned 5 rows from courses table whith specified column names showinh courses with credits of 4


### A3. Case logic to classfy gpa in categories such as honors, good, and probation

**Query**

select first_name, last_name,
case
    when gpa >= 3.7 then 'Honors'
    when gpa >= 3.0 and gpa < 3.7 then 'Good'
    else 'Probation'
end as Category
from students;

**Testing Results**

The query returened 50 rows from students table, the columns returned were their first name, last name, and new column cal;led category that shows if students if in honors, good or probation

### A4. Getting students whose email is domain of emil.com

**Query**

select first_name, last_name,  enrollment_date
from students   
where email like '%@email.com' and enrollment_date >= date'2024-01-01'
order by enrollment_date;

**Testing result**

 From students table 25 rows were returned , the command fikltered the email regadless what can be first letters in their email, but ends with email.com. that shows that all students have emails with email.com domain


## SECTION B: 

### B1. Showing the department name and average salary of it's employees rounded to 2 decimal places, then sort them by average salary in descening order

**Query***

select d.department_name, round(avg(e.salary), 2) 
as Average_salary 
from departments d
join employees e on e.department = d.department_name
group by d.department_name ORDER by avg(e.salary) desc;

**Test results**

4 rows returned
where Department of Mathematics were having high average of 82500 and lastly the Business department were last having 57444.44 as average.


### B2. Showing course name and number students enrolled in course and show course with no enlomment then ordered in descending order 

**Query**

select c.course_name , count(e.student_id) as Total_students
from courses c
left join enrollments e on c.course_id = e.course_id
group by c.course_name
order by count(e.student_id) desc;

**Test Results**

15 rows courses were returned with the number of students enrolled in it. The left join used in sql commands
ensures that the data from courses like column of coures_name show up in results even if no matching student_id in enrollments table.

### B3. Sql command to show only Courses have more than students enrolled in them.

**Query**

select c.course_name, count(e.student_id) as More_than_five
from courses c 
join enrollments e on e.course_id = c.course_id 
group by c.course_name
having count(e.student_id)>5;

**Test results**

The query return 5  rows courses from two combined tables, courses and enrollments, this query what it did, was to group courses that have their ids in enrollment table, then having comes again after each gruoup found theh calculate they counts of students who enrolled in them, and if that count is more than 5 show me those courses with their counts.


## B4. Query to select students fullname and get the average of their score from enrollment table rounded to 1 decimal, but for students who have at least score in any enrolled course not all course being null valued score


**Query**


select s.first_name||' '||s.last_name as Full_Name,round(avg(e.score),1) 
from enrollments e
join students s on e.student_id = s.student_id
group by e.student_id, s.first_name, s.last_name
having count(e.score)>0;


**Testing results**

The query displayed 50 rows of students with their fullname and average score acrros their enrolled courses rounded to 1 decimal after point.



## B5. The query to show highest gpa, lowest, and average gpa acrros all students

**query**
select max(gpa) as Highest_gpa, min(gpa) as Lowest_gpa, avg(gpa) as Average_gpa from students;

**Testing results**

The output came out as 3 coumns, one called HIGHEST_GPA with a value of 3.9, next column showed up as LOWEST_GPA, with value of 2.7, and last column as AVERAGE_GPA, with value of 3.38. The functions make the query easier to perfom and easy to understand that results in correct output and better for data analysis decisions.


# SECTION C: JOINS

### C1: A query to display all enrollments students and marks they got in courses they enrolled

**Query**

select s.first_name||' '||s.last_name as Full_Name, c.course_name, e.score
from enrollments e
inner join students s on e.student_id = s.student_id
inner join courses c on e.course_id = c.course_id;

**Test results**

**Tery Results**

The outout displayed as 75 rows of students with thiei full name in one column, and each course they enrolled in and the score they obtained in certain course.

### C2: A query to display the courses with the budget of their departments

**Query**

select c.course_name, d.budget
from courses c
left join departments d on d.department_name = c.department;

**Test results**

The output came out as 30 rows of courses and their departments budgets


### C3: a query to show employees with their manager

**Query**

select e.first_name as Employee_name, nvl(mngr.first_name, 'No manager') as manager_name from 
employees e
left join employees mngr on e.manager_id = mngr.employee_id;

**Test results**

80 rows were returned from self join on employees that displayed employees and thir manager

### C4: A query to display all students with no enrollment at all

**Query**

select s.first_name||' '||s.last_name as Full_Name
from students s
left join enrollments e on s.student_id = e.student_id
where e.student_id is null;

**Test Results**

No rows returned means all students were enrolled

### C5: A query to display departments with number employess in it.

**Query**

select d.department_name, mngr.first_name||' '||mngr.last_name as Manager_name, count(e.employee_id) as Total_employees
from departments d
join employees mngr on d.manager_id = mngr.employee_id
left join employees e on d.department_name = e.department_name
group by d.department_name, mngr.first_name, mngr.last_name;

**Test Results**

The 5 rows were returned, computer scince has 60 number of employees, while Mathematics has 16 employees

## SECTION D

### D1: Students enrolled in PL/SQL Programming (CS202)

**Query**

[Your D1 query]

**Testing Results**

I executed the query in Oracle SQL Developer. It returned ___ students enrolled in PL/SQL Programming (CS202).

### D2: Courses whose average score is above the overall average

**Testing Results**

I executed the correlated subquery successfully. It returned ___ courses whose average score was above the overall average.
### D3: Employees with the highest salary in their department

**Testing Results**

I executed the query in Oracle SQL Developer. It returned ___ employees who had the highest salary in their respective departments. The result displayed their employee ID, names, and salary.
### D4: Courses that have never had an enrollment

**Testing Results**

I executed the query in Oracle SQL Developer. It returned ___ courses that had no enrollment records.
### SECTION E 
### E1: Add advisor_id to STUDENTS and create a foreign key

**Testing Results**

I executed both ALTER TABLE commands in Oracle SQL Developer. The advisor_id column was added to the students table, and the foreign key constraint fk_students_advisor was created to reference employees(employee_id).
### E2: Increase Engineering employees' salaries by 5%

**Testing Results**

I executed the UPDATE statement in Oracle SQL Developer. Oracle reported ___ rows updated. The salaries of employees in the Engineering department were increased by 5%.
### E3: Delete verified active C-grade enrollments

**Testing Results**

First, I executed the SELECT statement to verify the enrollments matching the conditions. It returned ___ rows.

After verifying the records, I executed the DELETE statement. Oracle reported ___ rows deleted.
### E4: Create and test the honor_roll view

**Testing Results**

I executed the CREATE OR REPLACE VIEW statement successfully in Oracle SQL Developer. I then queried the honor_roll view using SELECT * FROM honor_roll. The view returned ___ students with GPA of 3.7 or above, ordered by GPA in descending order.
### SECTION F

### F1: Rank students by GPA within each enrollment-date cohort

**Testing Results**

I executed the analytic query in Oracle SQL Developer. The query returned ___ student records. Students were ranked by GPA within each enrollment-date group, with the highest GPA receiving the highest ranking position.
The students with the highest GPA in each enrollment-date group received rank 1.


