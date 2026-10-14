# INSY 28841_ Assignment 3: Cursors and Advanced Data Processing

Institution: Adventist University of Central Africa (AUCA)  
Department: Information Technology  
Course: INSY 8311 Database Development with PL/SQL  
Student name: Benjamin B. Shumbusho  
Student ID: 28841  

## 1. Assignment overview

This assignment practices SQL and PL/SQL fundamentals, implicit and explicit cursors, cursor attributes, cursor `FOR` loops, parameterized cursors, `SYS_REFCURSOR`, `FOR UPDATE`, and `WHERE CURRENT OF`.

## 4. How to run the SQL file in Oracle SQL Developer

1. Open Oracle SQL Developer.
2. Connect to the correct database service/PDB (`XEPDB1`) using the credentials provided for the assignment.
3. Open the assignment `.sql` file, or paste its contents into a SQL Worksheet.
4. Enable the DBMS Output panel: **View → DBMS Output**, click the *+* icon, and select your active connection.
5. Run the script using **Run Script (F5) so that `SET SERVEROUTPUT ON` and output from `DBMS_OUTPUT.PUT_LINE` are displayed.
6. Execute the tasks in order and inspect both the Script Output and any result grids.
7. For each task, save a screenshot showing the task label and the real output. Make sure the text is readable and the connection/output panel is visible where useful.
8. If an error occurs, correct the code and rerun it. Capture the successful output only after you have verified it.
9. Check that B1, B2, and F1 finish with `ROLLBACK`, so changes made by those tests do not remain in the database.
10. Record the actual A1 row count below and in the report.

## 5. Task checklist

- [ ] A1 — SQL query: graded-enrollment performance and ranking.
- [ ] A2 — PL/SQL fundamentals: course fill rates and demand labels.
- [ ] B1 — implicit cursor: update graded Mathematics enrollments; rollback.
- [ ] B2 — implicit cursor: delete matching enrollment test cases; rollback each run.
- [ ] C1 — explicit cursor using `OPEN`, `FETCH`, `CLOSE`, and `%ROWTYPE`.
- [ ] C2 — explicit cursor attributes and top five earners.
- [ ] D1 — parameterized course-roster cursor for courses 101, 103, and 110.
- [ ] D2 — employees earning above their department average.
- [ ] E1 — `SYS_REFCURSOR` reports: `HONOURS`, `PROBATION`, `NEW_INTAKE`, and unknown type.
- [ ] F1 — score curve for course 101 using `FOR UPDATE` and `WHERE CURRENT OF`; rollback.
- [ ] G1 — Computer Science course performance report.

## 6. Verification notes

**A1: number of students returned:** ``

**Tasks successfully tested:** `all tasks are successfully tested`

**Issues fixed during testing:** `[none`

**Screenshots captured:** `they are `

## 7. Git workflow

`28841_assignment3`

git switch -c 28841_assignment3
mkdir Assignment3
# Put the SQL file, README.md, and PDF report inside Assignment3/
git add Assignment3
git commit -m "Complete INSY 8311 Assignment 3"
git push -u origin 28841_assignment3
```

If your branch already exists, switch to it instead of creating it again. Confirm the branch name with `git branch --show-current` before committing. Do not push this assignment to `main`, and do not open a pull request that merges it into `main` yourself.

## 8. Final submission check

- [ ] Correct branch name and assignment folder.
- [ ] SQL filename and PDF filename match the required student-ID naming convention.
- [ ] Every task block has a comment header and explanatory comments.
- [ ] Every query/block is included in the PDF with its real output screenshot.
- [ ] Approach, lessons learned, and challenges are described in your own words.
- [ ] A1 result count is filled in from the actual run.
- [ ] No unverified or fabricated output is presented as real.
- [ ] Changes for B1, B2, and F1 are rolled back.
- [ ] Branch pushed to the class repository; nothing pushed to `main`.
