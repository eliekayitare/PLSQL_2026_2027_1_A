-- F1 BONUS: Rank students by GPA within their
-- enrollment-date cohort using RANK().

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date,
         gpa_rank;