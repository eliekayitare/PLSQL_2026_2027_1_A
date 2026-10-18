Assignment 3 - SQL README
GROUP MEMBERS
	- Name: Ishimwe Melissa ID: 28478
	- Name: Cyomoro Ruzigana Kenny ID: 29323
Branch: 28478_29323_assignment3
Database: Oracle XE 21c

-------------------------------------------------------------------------------

SECTION A - Recap of previous chapters

A1. We were tasked to list every student that has at least one graded enrollment, showing their full name, number of graded courses, average score rounded to 1 decimal place, and the highest score. 

We achieved That by using an Inner Join to join Students and Enrollments tables.
** The final results, the query returned 28 students in total. **

A2. Here we were tasked to use a numeric for loop over course_id 101 to 115 to print one line per course showing the course code, credits, number of enrolled students and a fill rate with a CASE statement to label each course respectively.

** Because PL/SQL executes the SELECT INTO statement 15 separate times, it receives the overhead of context switching between the PL/SQL engine and the SQL engine on every single pass. To do the same work we would need an explicit cursor with a JOIN **

SECTION B

## Question 1: SQL%FOUND and SQL%ROWCOUNT
We ran an UPDATE to change status to 'Completed' for math courses. Then we checked SQL%FOUND to see if it worked, and used SQL%ROWCOUNT to print how many rows changed. Then we rolled it back to undo the changes.

We tested this by running it and checking the output.

## Question 2: SQL%NOTFOUND
We made a DELETE for a specific student and course. If it found nothing, it prints a message. If it found something, it prints a different message. Then We rolled it back.

We tested this twice. First with student 1050 and course 999 which didn't exist and then with 1050 and course 105. And here is what we would get.

The first block returned a message saying "No enrollment found for student 1050 in course 999"
And the second block successfully got executed and returned a message confirming the rollback "Enrollment removed"
