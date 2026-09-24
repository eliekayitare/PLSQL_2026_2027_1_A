SELECT 
first_name || ' ' || last_name AS student_name, enrollment_date, gpa,
DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students;
