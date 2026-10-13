

# Group_Assignment #3: PL/SQL Cursors
 
**Course:** Database Development with PL/SQL (INSY 8311), Group A

**Students:** DUSHIMIMANA Daniel (29496) and GUSENGA Arnold (29820)

**University:** Adventist University of Central Africa (AUCA)

**Date:** 18 September 2026
 
---
 
## 1. What this assignment is about
 
This assignment is about **cursors** in Oracle PL/SQL. A cursor is like a pointer that walks through the rows returned by a query, one row at a time, so that PL/SQL code can read or change each row.
 
The work is split into seven sections (A to G). Each section practises one kind of cursor or one cursor feature, and the last section combines everything.
 
| Section | Topic | In one sentence |
|---|---|---|
| A | Recap | Plain SQL with ranking, and a basic PL/SQL loop without cursors |
| B | Implicit cursors | The cursor Oracle creates by itself for every INSERT, UPDATE, DELETE |
| C | Explicit cursors | Cursors we OPEN, FETCH and CLOSE ourselves, plus their attributes |
| D | Cursor FOR loops and parameters | A shorter way to loop, and cursors that accept inputs |
| E | Cursor variables | One SYS_REFCURSOR that can run different queries |
| F | FOR UPDATE / WHERE CURRENT OF | Safely changing the row a cursor is sitting on |
| G | Combined challenge | One report that uses all the ideas together |
 
---
 
## 2. Tables used
 
- **students**: student_id, first_name, last_name, email, gpa, enrollment_date
- **courses**: course_id, course_code, course_name, credits, department, instructor, max_students
- **enrollments**: enrollment_id, student_id, course_id, score, grade, status
- **employees**: employee_id, first_name, last_name, department, salary
- **departments**: department_id, department_name
---
 
## 3. How to run the code
 
You need Oracle SQL Developer (or SQL*Plus) connected to the database that holds the tables above.
 
1. Open SQL Developer and connect to your schema.
2. Turn on output so `DBMS_OUTPUT.PUT_LINE` prints. In SQL*Plus type `SET SERVEROUTPUT ON SIZE UNLIMITED;`. In SQL Developer open **View > Dbms Output**, click the green **+** and choose your connection.
3. Copy one block from the report into a SQL Worksheet.
4. Run it with **F5** (Run Script) so the block and the closing `/` are both executed.
5. Read the result in the **Script Output** or **Dbms Output** tab.
6. Some blocks must be run more than once with a small change:
   - **B2:** run once with `v_course_id := 999` and again with `105`.
   - **E1:** run four times, changing `v_report` to `'HONOURS'`, `'PROBATION'`, `'NEW_INTAKE'` and `'UNKNOWN'`.
7. Blocks in B1, B2 and F1 end with `ROLLBACK`, so they never change the real data. You can run them as many times as you like.
---
 
## 4. Explanation of each code
 
### Section A: Recap
 
**A1: Plain SQL query.** Lists students who have at least one graded enrollment and whose average score is 85 or more.
- `JOIN` links students to their enrollments.
- `WHERE score IS NOT NULL` keeps only graded rows.
- `GROUP BY` plus `COUNT`, `AVG`, `MAX` give one row per student.
- `HAVING AVG(score) >= 85` filters the groups. (`WHERE` cannot filter on an average.)
- `RANK() OVER (ORDER BY AVG(score) DESC)` gives each student a rank. Ties share a rank.
- **Result: 27 students.**
**A2: PL/SQL without cursors.** A numeric `FOR` loop goes through course_id 101 to 115.
- Variables use `%TYPE` so they copy the column's data type automatically.
- Two `SELECT ... INTO` statements run inside the loop: one for the course details and one to count enrolled students.
- Fill rate = enrolled / max_students × 100.
- A `CASE` labels the course (Low below 20, Moderate 20 to below 50, High 50 or more) and updates a counter.
- `NO_DATA_FOUND` is handled in case a course id does not exist.
- **Result: 11 Low, 4 Moderate, 0 High.**
- **Why one query per course?** `SELECT INTO` can only read one row, so the loop must go back to the database again for every course id (here, two small queries per course). **A cursor with a JOIN and GROUP BY (like the cursor FOR loop in Section D) would do the same work with a single query**, which is more efficient.
### Section B: Implicit cursors
 
**B1: SQL%FOUND and SQL%ROWCOUNT.** One `UPDATE` sets status to 'Completed' for graded enrollments in Mathematics courses. The course ids come from a subquery on `courses.department`, so nothing is typed by hand. Right after the UPDATE, `SQL%FOUND` tells us if any row changed and `SQL%ROWCOUNT` tells us how many. Then `ROLLBACK` undoes it. **Result: 8 enrollments.**
 
**B2: SQL%NOTFOUND.** A `DELETE` removes one enrollment (student 1050 and a course). `SQL%NOTFOUND` is TRUE when nothing was deleted. First run (course 999) printed "No enrollment found". Second run (course 105) is expected to print "Enrollment removed". Then `ROLLBACK`.
- **Why is SQL%ISOPEN always FALSE?** Oracle opens an implicit cursor, runs the statement and closes the cursor automatically, so by the time our code can check it, it is already closed.
### Section C: Explicit cursors
 
**C1: OPEN, FETCH, CLOSE with %ROWTYPE.** The cursor `c_cohort` returns students who enrolled on 2024-09-01, ordered by GPA from high to low. The record `r_student` uses `c_cohort%ROWTYPE`. A basic `LOOP` fetches one row at a time and stops with `EXIT WHEN c_cohort%NOTFOUND`. The total and the average GPA are calculated inside the loop with a counter and a running sum (no `AVG`). **Result: 12 students, average GPA 3.71.**
 
**C2: Cursor attributes.** The cursor `c_emp` lists employees by salary (highest first).
- `%ISOPEN` is printed three times: before OPEN (FALSE), after OPEN (TRUE), after CLOSE (FALSE).
- `%ROWCOUNT` numbers each line and stops the loop after 5 earners.
- **Why is %ROWCOUNT after the loop not the number of employees in the table?** `%ROWCOUNT` only counts the rows fetched so far, not the rows that exist.
- **Note:** our output printed `6` after the loop. The loop fetches a 6th row before the test `%ROWCOUNT > 5` ends it, so the counter was already 6. The comment in our code says "here 5", which is not exactly what the output shows. A cleaner fix is to use `EXIT WHEN c_emp%NOTFOUND OR c_emp%ROWCOUNT > 5;` and understand that the number printed afterwards will be 6, or to stop at `= 5` after printing.
### Section D: Cursor FOR loops and parameters
 
**D1: Course roster.** The cursor `c_roster(p_course_id)` takes one parameter and returns each student's name, score and grade, with ungraded students last (`ORDER BY CASE WHEN score IS NULL ...`). A cursor `FOR` loop runs it for courses 101, 103 and 110. A cursor FOR loop opens, fetches and closes automatically. For each course the code prints a heading, one line per student ("Not graded" if the score is NULL), the number of students, the number graded and the average of graded scores. If nobody is enrolled it prints "No students enrolled".
- Course 101: 10 students, average 82.5
- Course 103: 10 students, 8 graded, average 86.06
- Course 110: 2 students, average 93.75
**D2: Staff above their department average.** An outer cursor FOR loop goes through the departments. For each one we calculate the average salary, then call a second cursor `c_emp(p_department, p_min_salary)` with two parameters, passing the department name and its average salary. Only employees earning more than the average are printed, with how far above they are. A department with no staff prints "No staff in this department" (English). **Result: 23 employees listed in total.**
 
### Section E: Cursor variables
 
**E1: One cursor, three reports.** `rc SYS_REFCURSOR` is a cursor variable, so it is not tied to one query. Based on `v_report`, `IF/ELSIF` opens it for a different query:
- `HONOURS`: GPA 3.7 or above, highest first (**17 rows**)
- `PROBATION`: GPA below 3.0, lowest first
- `NEW_INTAKE`: enrolled on or after 1 Sept 2024, newest first
- anything else: prints "Unknown report type" and the cursor is never opened
One common loop then fetches and prints the rows, then `rc%ROWCOUNT` gives the row count and `CLOSE rc` closes it. The report asks for all four outputs. Only the HONOURS output is shown in the PDF, so the other three should be run and added.
 
### Section F: FOR UPDATE and WHERE CURRENT OF
 
**F1: Score curve for course 101.** The cursor selects graded enrollments of course 101 with a score below 80 and uses `FOR UPDATE OF score, grade`. This locks those rows. Inside the loop:
1. Add 3 points, capped at 100.
2. Work out the new letter grade (90+ A, 80+ B, 70+ C, 60+ D, else F).
3. `UPDATE ... WHERE CURRENT OF c_curve` changes exactly the row the cursor is on.
4. Print the change, then at the end print the count and `ROLLBACK`.
**Result: 3 enrollments curved** (students 1008, 1040 and 1046, for example 78.5 (B) to 81.5 (B)).
- **What does FOR UPDATE protect against?** It stops other users from changing the same rows while we are working on them, so two people cannot overwrite each other's changes.
- **When are the locks released?** At `COMMIT` or `ROLLBACK`.
### Section G: Combined challenge
 
**G1: Computer Science course performance report.** One anonymous block that uses everything:
- An **explicit outer cursor** (`OPEN`, `FETCH`, `CLOSE`) over Computer Science courses in course_code order.
- An **inner cursor with a parameter** (`p_course_id`) processed with a cursor `FOR` loop.
- Pass 1 over the enrollments calculates the number enrolled, number graded, min, max and average.
- A `CASE` gives the label: Strong (85+), Satisfactory (75 to 84.99), Needs Attention (below 75) or No results yet.
- Pass 2 prints the students who scored below the course average.
- At the end it prints a summary.
**Result: 10 courses processed. Highest average: CS501 Machine Learning (93.75). 25 below-average students in total.** All numbers are calculated inside the loops, with no separate aggregate query.
 
---
 
## 5. What we learned
 
- The difference between **implicit** cursors (Oracle manages them) and **explicit** cursors (we manage them).
- The four attributes: `%FOUND`, `%NOTFOUND`, `%ROWCOUNT` and `%ISOPEN`, and what each one means.
- How to use `%TYPE` and `%ROWTYPE` so code adapts to the table's data types.
- Cursor FOR loops are shorter and safer than manual OPEN/FETCH/CLOSE.
- Cursors can take **parameters**, so one cursor can be reused for many courses or departments.
- **SYS_REFCURSOR** lets one variable run different queries.
- `FOR UPDATE` and `WHERE CURRENT OF` let us safely change the current row.
- `ROLLBACK` lets us test changes without damaging real data.
- Doing the work in one cursor with a JOIN is more efficient than running a new query for every row.
---
 
## 6. Challenges we faced and how we overcame them
 
| Challenge | How we overcame it |
|---|---|
| `WHERE` cannot filter averages in A1 | We used `HAVING` after `GROUP BY` |
| Ungraded students (NULL scores) sorted in the wrong place in D1 | We used `ORDER BY CASE WHEN score IS NULL THEN 1 ELSE 0 END, score DESC` to push NULLs last |
| `%ROWCOUNT` printed 6 instead of 5 in C2 | We understood that the 6th row is fetched before the loop exits, and explained it in our notes |
| Some employees appear twice in D2 (for example Emma Coordinator and Brian Researcher) | We noticed these are duplicate rows in the data, so the output is correct for the data we have. In real work we would clean the duplicates or use `DISTINCT` |
| Department names might differ in spelling or spacing | We compared with `UPPER(TRIM(...))` |
| Some instructor names show on two lines in G1 | The data seems to contain line breaks. We could clean it with `REPLACE` or `TRIM` |
| Not damaging real data while testing updates and deletes | We ended B1, B2 and F1 with `ROLLBACK` |
| Dividing by zero or NULL when calculating fill rate or averages | We checked `IS NULL` and `= 0` first, and checked `v_graded > 0` before dividing |
| No output appeared at first | We enabled `SET SERVEROUTPUT ON` |
| Needing statistics and the below-average list from the same data in G1 | We looped over the inner cursor twice: the first pass finds the average, the second pass finds who is below it |
 
---
 
## 7. Lessons learned
 
1. **Read the question carefully.** Small details such as "do not type the course IDs" or "do not use AVG" change how the code must be written.
2. **Test with edge cases.** A missing course (999), a department with no staff, and NULL scores helped us find problems early.
3. **NULL is not zero.** Always think about what happens when a value is missing.
4. **Pick the right tool.** Use an implicit cursor for single statements, a cursor FOR loop for simple loops, an explicit cursor when you need full control, and a REF CURSOR when the query changes.
5. **Fewer database trips means faster code.** One good query is better than many small ones.
6. **Protect your data.** Use `ROLLBACK` when testing and `FOR UPDATE` when several users may change the same rows.
7. **Teamwork helps.** Sharing the sections and checking each other's output made the work faster and more accurate.

 
 
---
 
*END OF GROUP ASSIGNMENT #3*
