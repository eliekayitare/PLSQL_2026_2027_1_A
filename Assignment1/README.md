# How I operated on assignment with sql commands what resuts looked like.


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









