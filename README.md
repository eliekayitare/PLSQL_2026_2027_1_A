===
SECTION
A1.
===
In this task we had to Write one plain SQL query that lists every student who has at least one graded enrollment, showing full name, number of graded courses, average score and highest score. Keep only students whose average score is 85 or above, add a column that ranks them by average score using RANK(), and order the result by that rank.
To achieve this we joinned the enrollment table and the students table and we grouped by the students names and id to avoid ambiguity, the code returned 28 studentsthat met the conditions

===
A2.
===
In this task we had to use a numeric FOR loop over course_id 101 to 115, and SELECT INTO and variables declared with %TYPE, print one line per course showing the course code, credits, number of enrolled students and a fill rate enrolled / max_students * 100, rounded to 1 decimal place). Use a CASE to label each course by fill rate: