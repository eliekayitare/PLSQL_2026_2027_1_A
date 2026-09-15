# How I operated on assignment with sql commands what resukts looked like.


## SECTION A: Filtering, Sorting, and Expressions

### A1: Students with GPA of 3.5 or higher

**Query**

select first_name, last_name, email 
from students where gpa >=3.5 order by gpa desc;

**Testing Results:**

I executed the command, 25 rows in students
table were affected and the result come order by gpa in descending order.



### A1: Courses have 4 credist and belong to Computer Science department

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




