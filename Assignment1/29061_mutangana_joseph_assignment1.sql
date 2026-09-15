
--===============================
--SECTION A: Filtering, Sorting, and Expressions
--================================

--A1. A query to return, first_name, last_name, and email of students whose GPA is 3.5 or higher ordered in descending order based gpa--


select first_name, last_name, email 
from students where gpa >=3.5 order by gpa desc;



--A2. A query to return course_name, course_code, and instructor_name of courses that have 4 credits and belong to the Computer Science department--

select course_name, course_code, instructor 
from courses where credits = 4 and department = 'Computer Science';


--A3. Case logic to produce report of students names and with new column caled honors for gpa >=3.7 gives "Honors" for gpa between 3.0 and 3.69 gives Good and probation for gpa below 3.0--


select first_name, last_name,
case
    when gpa >= 3.7 then 'Honors'
    when gpa >= 3.0 and gpa < 3.7 then 'Good'
    else 'Probation'
end as Category
from students;


--A4. A query to return students email whose domain falls under email.com and enrollment date is equal or after jan-2024 showing their name and enrollment date ordered by enrollment date.

select first_name, last_name,  enrollment_date
from students   
where email like '%@email.com' and enrollment_date >= date'2024-01-01'
order by enrollment_date;