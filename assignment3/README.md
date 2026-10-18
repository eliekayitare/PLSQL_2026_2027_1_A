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

SECTION C

## 1. Explicit Cursor with %ROWTYPE
**Query/Block:** We wrote a block using an explicit cursor, OPEN/FETCH/CLOSE, and a `%ROWTYPE` record to get students enrolled on 2024-09-01, ordered by GPA descending. we calculated the average GPA inside the loop.
Testing: We ran the block and checked the DBMS Output. 


## 2. Cursor Attributes (%ISOPEN, %ROWCOUNT)
**Query/Block:** We created an explicit cursor over employees ordered by salary. We used `%ISOPEN` to check the state before opening, after opening, and after closing. We used `%ROWCOUNT` to number the top 5 earners and stop the loop.
**Testing:** We ran the block and checked the output.
**Result:** The cursor printed FALSE before opening, TRUE after opening, and FALSE after closing. The loop correctly stopped at 5.
**Observation:** The final `%ROWCOUNT` printed 5. It did not print the total number of employees (which is 40). This is because the loop exited early once `%ROWCOUNT > 5`. `%ROWCOUNT` counts how many has processed, not the size of the whole table.

## 3. Parameterized Cursor FOR Loop (Course Roster)
**Query/Block:** I declared a cursor with a parameter (`p_course_id`) and used a `FOR` loop to print rosters for courses 101, 103, and 110. It printed the student name, score, grade, count of students, count of graded students, and the average graded score.
**Testing:** I ran the block and verified the output for each course.

## 4. Staff Above Their Department Average (Nested Cursors)
**Query/Block:** I used an outer cursor to loop through departments, calculated the average salary for each, and passed that average to an inner cursor to find employees earning above it.
**Testing:** I ran the block and checked the output.

## One Cursor, Three Reports (SYS_REFCURSOR)
**Query/Block:** I used a SYS_REFCURSOR and an IF/ELSIF statement to open the same cursor variable with three different queries based on the value of v_report ('HONOURS', 'PROBATION', or 'NEW_INTAKE'). I used one loop to fetch the data and `%ROWCOUNT` to print the total.

**Testing:**
1. **HONOURS:** I ran the block with v_report = 'HONOURS'. ordered by highest GPA.
2. **PROBATION:** I ran it with v_report = 'PROBATION'. 
3. **NEW_INTAKE:** I ran it with v_report = 'NEW_INTAKE'. It printed students enrolled on or after 2024-09-01.
4. **Invalid input:** I ran it with v_report = 'TEST'. It correctly printed "Unknown report type" and did not open the cursor.

**Cross-check:** I ran plain SQL queries for the three cases and confirmed the row counts matched my output.

## Computer Science Course Performance Report
**Query/Block:** I used an explicit outer cursor for CS courses and a parameterized inner cursor FOR loop for enrollments. I calculated min, max, and average scores inside the loop, used a CASE to assign labels, and used a second inner loop to gather the names of students scoring below the class average.

**Testing:** I ran the block and checked the output for all courses.

**Observation:** Courses with zero graded enrollments correctly showed the label 'No results yet'. Courses with students correctly listed the names of the students who fell below the average, and I verified one course by hand to make sure the names were accurate.

