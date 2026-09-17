/*Section A: Filtering, Sorting, and Expressions
================================================ */

-- A1. Show first name, last name, and email of all students with a GPA of 3.5 or higher,
--ordered from highest to lowest GPA.

    select first_name, last_name, email, gpa from students where gpa>=3.5 order by gpa desc;

-- A2. List all courses in the "Computer Science" department that carry 4 credits, showing
--course name, course code, and instructor

    select course_name, course_code, instructor from courses where credits = 4 and department = 'Computer Science';

-- A3. Using CASE, produce a report of every student's name and a new column standing that shows 'Honors' for GPA ? 3.7, 
--'Good' for GPA between 3.0 and 3.69, and 'Probation' for anything below 3

    select first_name || ' ' || last_name as Student_name,
    case
    when gpa >= 3.7 then 'Honors'
    when gpa>=3 and gpa<=3.69 then 'Good'
    else 'Probation'
    end as Standing
    from students;
    
/* A4. List all students whose email domain is email.com and who enrolled on or after 1-JAN-2024, 
showing name and enrollment date, sorted by enrollment date. (Use enrollment_date
from STUDENTS, not ENROLLMENTS.)*/

    select first_name || ' ' || last_name as student_name, enrollment_date from students 
    where enrollment_date >= date '2024-01-01' and email like '%email.com' order by enrollment_date; 

