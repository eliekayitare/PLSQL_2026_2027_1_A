# Cursors and Advanced Data Processing: README

**Course:** INSY 8311 – Database Development with PL/SQL
**Assignment:** 3 (Group Assignment) – Cursors and Advanced Data Processing
Name: Alliance Uwimbabazi (ID 28756) 
Database:XEPDB1

---

## 1. What is in this folder

| File | What it is |
|---|---|
| `28756 assignment3.sql` | one SQL file with a block for every task (A1 to G1) |
| `README.md` | this file: the steps to run the SQL file, the answers to the README questions, our approach, lessons and challenges |

## 2. Steps to run the .sql file

1. **Check the database.** Use the lab schema of XEPDB1 with the tables STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES and DEPARTMENTS (50 students, 15 courses, 75 enrollments, 40 employees and 6 departments). The expected results below are for this data.
2. **Check that no object is INVALID.** The file does not use packages, but if the schema has triggers or packages from other assignments, an INVALID one can stop the UPDATE and DELETE of tasks B1, B2 and F1. Run this query. It must return no rows:
   ```sql
   select object_name, object_type, status from user_objects where status <> 'VALID';
   ```
   If it returns rows, recompile them first (for example `alter package reg_util_pkg compile body;`) and run the query again.
3. **Connect to XEPDB1** with SQL Developer (user `lecturer`).
4. **Open the .sql file** in a SQL Worksheet.
5. **Turn the output on.** The first command of the file is `set serveroutput on size unlimited`. If you run a task alone, run this command first, or the `DBMS_OUTPUT` lines will not show.
6. **Run the whole file with F5 (Run Script)**, not with F9. F5 runs every block in order and shows the output of the blocks in the Script Output panel.
7. **Read the output task by task.** Each block starts with a header comment (`TASK A1`, `TASK A2` and so on). The block of E1 prints the four reports one after the other.
8. **To run only one task**, select its text from the line `-- ===` of its header to the line with the `/` and press F5. Tasks B1, B2 and F1 change data but end with ROLLBACK, so you can run them again and again.
9. **Check the data is unchanged.** After the whole run, the number of enrollments must be the same as before (`select count(*) from enrollments;`).

## 3. What each task prints (on the lab data)

| Task | What it does | What we got |
|---|---|---|
| A1 | SQL: students with an average score of 85 or more, with a rank | 28 students; Opal Turner is rank 1 (95) |
| A2 | FOR loop 101 to 115 with SELECT INTO, demand labels | Low Demand 11, Moderate Demand 4, High Demand 0 |
| B1 | one UPDATE with SQL%FOUND and SQL%ROWCOUNT | 8 enrollment(s) marked as Completed, then Changes rolled back |
| B2 | DELETE with SQL%NOTFOUND, two runs | run 1: No enrollment found for student 1050 in course 999 (and SQL%ISOPEN = FALSE); run 2: Enrollment removed |
| C1 | explicit cursor OPEN, FETCH, CLOSE with %ROWTYPE | 12 students of the 2024-09-01 cohort, average GPA 3.71 |
| C2 | cursor attributes | CLOSED, OPEN, CLOSED; top 5 earners; %ROWCOUNT after the loop = 5 |
| D1 | cursor with a parameter, cursor FOR loop | course 101: 10 students, average 82.50; course 103: 10 students, 8 graded, average 86.06; course 110: 2 students, average 93.75 |
| D2 | staff above their department average | 22 employees listed; English: No staff in this department |
| E1 | SYS_REFCURSOR, four reports | HONOURS 17 rows, PROBATION 8, NEW_INTAKE 12, GRADUATES: Unknown report type |
| F1 | FOR UPDATE and WHERE CURRENT OF, score curve | 3 enrollments curved (students 1008, 1040, 1046), then ROLLBACK |
| G1 | Computer Science course report | 10 courses processed, highest average CS501 (93.75), 26 below-average students |

## 4. Answers to the README questions

### A1: how many students did the query return?

The query returned **28 students**.

### A2: why does the approach run one query per course, and which cursor would do the same work more efficiently?

The loop runs one SELECT INTO for the course and another SELECT INTO to count its enrollments in every turn, so the 15 courses cost 30 separate queries. One explicit cursor (or a cursor FOR loop) over a single query that joins COURSES to ENROLLMENTS with GROUP BY would read all the courses and their counts in one query, and the loop would only do the labels and the counters.

## 5. Our approach

* We used the technique that each task asks for. Implicit cursors are in B1 and B2. Explicit cursors with OPEN, FETCH and CLOSE are in C1, C2, in the inner cursor of D2 and in the outer cursor of G1. Cursor FOR loops are in D1, in the outer loop of D2, in the inner cursor of G1 and in F1. A SYS_REFCURSOR is in E1.
* Every explicit cursor that we open is closed, also when an error happens: the EXCEPTION section checks `%ISOPEN`, closes the cursor and raises the error again. Every FETCH loop has `EXIT WHEN cursor_name%NOTFOUND`.
* Fetched values go into variables declared with `%TYPE` or `%ROWTYPE`. `SELECT INTO` is only used for queries that return one row.
* Figures are calculated and not typed: the average GPA of C1 is built inside the loop, and all the figures of G1 (count, sum, minimum, maximum, average) are built inside the loops, with no aggregate query.
* B1, B2 and F1 end with ROLLBACK, and a comment says what COMMIT would have done.
* In E1 we put the code in a small procedure that we call four times, so one run gives the four outputs.
* In G1 we read the enrollments of each course twice with the same parameter cursor, because the average is only known after the first pass.

## 6. How we checked the results

* We counted in the tables: the students of the 2024-09-01 cohort (12), the students with GPA 3.7 or more (17) and below 3.0 (8), the five highest salaries, and the employees above the average in each department (8, 3, 5, 4 and 2).
* We compared tasks with each other: the averages of the rosters in D1 (82.50, 86.06 and 93.75) are the same as CS101, CS202 and CS501 in G1; the enrolled students of A2 are the same as G1; the three students curved in F1 are the three scores below 80 in the roster of D1; the 12 students of NEW_INTAKE are the same as the cohort of C1.
* We checked that the data was not changed by B1, B2 and F1.

## 7. Lessons learned

* The attributes of an implicit cursor (`SQL%FOUND`, `SQL%NOTFOUND`, `SQL%ROWCOUNT`) belong to the last statement, so we read them right after the UPDATE or DELETE. `SQL%ISOPEN` is always FALSE because Oracle closes the implicit cursor by itself.
* `%ROWCOUNT` is the number of rows fetched so far, not the number of rows in the table.
* `RANK()` leaves gaps after a tie (5, 5, 7). A second sort column (the id) keeps the order of equal values the same.
* `FOR UPDATE` locks the rows until COMMIT or ROLLBACK, and `WHERE CURRENT OF` changes only the row where the cursor is.
* A cursor variable lets one block open different queries with the same columns and print them with one loop.
* Comparing a task with another task is a fast way to find a wrong number.

## 8. Challenges
* **G1 without an aggregate query.** We needed two passes over the enrollments of each course.
* **Equal GPAs and dates.** We added the student id to the ORDER BY so the lists are always in the same order.
* **Long outputs.** D2, E1 and G1 print more than one screen, so each output is in several numbered screenshots in the PDF.
