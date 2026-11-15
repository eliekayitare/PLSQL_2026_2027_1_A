# AUCA Registrar Module – Assignment 4

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Elaf Omer Bakheet 
**Student ID:** 20251SEN471
**Project:** The AUCA Registrar Module – Procedures and Functions

## 1. About the project

This project is about using Oracle PL/SQL to handle some of the main tasks of the AUCA Registrar Module. These tasks include checking whether a student can register for a course, recording scores, calculating GPAs, and preparing course reports.

The work uses the existing `STUDENTS`, `COURSES`, and `ENROLLMENTS` tables. I also created a `REGISTRAR_LOG` table so that the system can keep a record of important actions, including requests that are rejected.

The main idea is to check the registrar's rules before making changes to the database and to keep a clear record of what happened.

## 2. Project files

All assignment files are kept in the `Assignment4/` folder. The SQL scripts are numbered to show the order in which they should be run.

```text
Assignment4/
├── 01_setup_and_baseline.sql
├── 02_functions.sql
├── 03_procedures.sql
├── 04_batch_and_reports.sql
├── 05_registration_day_test.sql
├── README.md
└── 28526_rawan_omer_assignment4.pdf
```

| File | What it contains |
|---|---|
| `01_setup_and_baseline.sql` | Creates the `REGISTRAR_LOG` table and its sequence, then runs the three starting queries. |
| `02_functions.sql` | Creates and tests the five functions used by the module. |
| `03_procedures.sql` | Creates the procedures for logging actions, rounding scores, enrolling students, recording scores, and recalculating a student's GPA. |
| `04_batch_and_reports.sql` | Creates and tests the procedure for recalculating several students' GPAs and the course report. |
| `05_registration_day_test.sql` | Runs the registration-day test cases, checks the log and database objects, and rolls back the test changes. |
| `README.md` | Explains the project, how it is organized, and the testing and learning process. |
| PDF report | Contains the code for the required objects, screenshots of the test results, and the completed Phase 4 results. |

Before submitting, I need to make sure that the PDF filename matches the branch name required by the assignment.

## 3. Rules covered by the module

The functions and procedures are used to apply the following rules:

- **R1 – Student status:** A student must be Active to register for a course.
- **R2 – Duplicate registration:** A student cannot register for the same course more than once.
- **R3 – Course capacity:** The number of Active enrollments must not go above the course's `MAX_STUDENTS` value.
- **R4 – 500-level courses:** A student must have a GPA of at least 3.0 to register for a 500-level course.
- **R5 – Score range and rounding:** A score must be from 0 to 100. A valid score is rounded to the nearest 0.5 before it is saved.
- **R6 – Letter grades:** The score is used to assign a letter grade from A to F according to the assignment's grade boundaries.
- **R7 – GPA:** The GPA is calculated by dividing the average of graded scores by 25. The result is rounded to two decimal places and cannot be higher than 4.00. If a student has no graded courses, the GPA is left unchanged.
- **R8 – Logging:** Successful and rejected enrollment and score actions, as well as GPA changes, are recorded in `REGISTRAR_LOG` with the database user and date/time.
- **R9 – Transactions:** The functions and procedures do not use `COMMIT` or `ROLLBACK`. The script that calls them controls the transaction.

## 4. How the solution is organized

### 4.1 Enrollment checks

I used `fn_can_enroll` to check the enrollment rules before adding a student to a course. It returns a message explaining the result, such as `OK`, `STUDENT NOT FOUND`, or `COURSE FULL`. Returning a text message also makes it possible to call the function from a normal SQL query and see the reason for the result.

### 4.2 Reusing functions and procedures

Instead of writing the same checks in several places, the solution uses helper functions and procedures:

- `fn_seats_left` checks how many places are still available in a course.
- `fn_letter_grade` converts a score into a letter grade.
- `fn_student_average` calculates a student's average from graded courses.
- `fn_can_enroll` checks whether an enrollment request meets the rules.
- `pr_log_action` adds an action to the log table.
- `pr_round_score` rounds a score before it is stored.

For example, `pr_enroll_student` uses `fn_can_enroll` before inserting an enrollment. This keeps the enrollment checks in one place and makes the procedure easier to follow.

### 4.3 Using `%TYPE`

I used `%TYPE` for parameters and variables that are based on table columns. This means their datatypes follow the related columns in the database. It also helps avoid datatype mismatches if a column's datatype changes later.

### 4.4 Transaction handling

The procedures do not commit or roll back changes themselves. This follows rule R9 and allows the calling script to decide when the changes should become permanent. In the Registration Day test, I used `ROLLBACK` at the end so that the test changes could be undone after checking the results.

### 4.5 Separate functions and procedures

I created the required functions and procedures as standalone database objects. I did not put them inside a package because the assignment asks for standalone objects.

## 5. Testing

I organized the tests by phase so that I could check each part of the solution after creating it.

| Phase | What I checked | Evidence for the PDF |
|---|---|---|
| Phase 0 | Creation of the log table and sequence, course capacity, GPA differences, and students waiting for grades. | Screenshots showing successful creation and the three query results. |
| Phase 1 | The five functions and their results when called from SQL. | Function test output and `USER_OBJECTS` showing that the functions are `VALID`. |
| Phase 2 | Score rounding, enrollment, score recording, GPA recalculation, and action logging. | Test output and procedure validity. |
| Phase 3 | Batch GPA recalculation using the default setting and `p_min_graded => 3`, plus the course reports for Computer Science, English, and all departments. | Output from both batch tests and the three course reports. |
| Phase 4 | The seven enrollment requests, four score operations, two GPA recalculations, course report, log counts, object validity, and rollback. | Screenshots of the test output, log counts, valid objects, and checks after rollback. |

### 5.1 Phase 4 results

The table below lists the results expected by the assignment. I will fill in the last column using the actual output from my own SQL Developer run. If a result is different, I will explain the difference rather than changing it to match the expected result.

| Test | Expected result | Actual result from my run |
|---|---|---|
| T1 – Enroll 1010 in 103 | Enrolled | [Enter the actual output] |
| T2 – Enroll 1001 in 101 | Rejected: ALREADY ENROLLED | [Enter the actual output] |
| T3 – Enroll 1016 in 110 | Rejected: GPA TOO LOW | [Enter the actual output] |
| T4 – Enroll 1049 in 104 | Rejected: STUDENT NOT ACTIVE | [Enter the actual output] |
| T5 – Enroll 1020 in 115 | Rejected: COURSE FULL | [Enter the actual output] |
| T6 – Enroll 9999 in 101 | Rejected: STUDENT NOT FOUND | [Enter the actual output] |
| T7 – Enroll 1030 in 999 | Rejected: COURSE NOT FOUND | [Enter the actual output] |
| T8 – Score 87.3 for 1010 in 103 | Score saved: 87.5 (B) | [Enter the actual output] |
| T9 – Score 91.2 for enrollment 3 | Score saved: 91 (A) | [Enter the actual output] |
| T10 – Score 105 for enrollment 5 | Rejected; score unchanged | [Enter the actual output] |
| T11 – Score 80 for enrollment 9999 | Rejected; enrollment not found | [Enter the actual output] |
| T12 – Recalculate GPA of 1001 | 3.80 → 3.57 | [Enter the actual output] |
| T13 – Recalculate GPA of 1010 | 2.80 → 3.05 | [Enter the actual output] |
| T14 – Log rows for this run | ENROLL 1; ENROLL_REJECTED 6; SCORE 2; SCORE_REJECTED 2; GPA_UPDATE 2 | [Enter the actual counts] |
| T15 – Rollback verification | 75 enrollment rows; 0 test log rows remaining | [Enter the actual output] |

**Test environment**

- Oracle connection/service: [Add if required]
- SQL tool/version: [Enter the SQL Developer version used]
- Date of final test: [Enter the date you ran the tests]

**How I ran the tests:** [Briefly explain the order in which you ran the scripts, whether they worked as expected, and any changes you had to make. Keep this description based on your actual run.]

## 6. What I learned

Use this section to describe what you understood while working on the assignment. The points below can help you write your own short reflections.

1. **Functions and procedures:** Explain what you learned about the difference between a function that returns a value and a procedure that performs an action.
2. **Parameter modes:** Explain how `IN`, `OUT`, and `IN OUT` were used in your code and what each one does.
3. **Cursors and loops:** Describe what you learned from processing records with cursor loops in the batch procedure and course report.
4. **SQL and PL/SQL together:** Explain how your code uses SQL statements inside PL/SQL blocks and calls functions from SQL queries.
5. **Transactions:** Describe what the final `ROLLBACK` did in the Registration Day test and why it was useful.
6. **Logging:** Explain why keeping a record of the action, database user, and time can help when checking database activity.

## 7. Challenges I faced

In this section, I will describe the problems I actually faced while doing the assignment and how I dealt with them. Some areas I can think about are:

- Errors that appeared when compiling a function or procedure.
- Differences between the table or column names in the assignment and the names in my database.
- Using `%TYPE`, `OUT`, or `IN OUT` parameters correctly.
- Writing cursor loops and displaying results with `DBMS_OUTPUT`.
- Running the scripts with SQL Developer's Run Script option (F5).
- Getting a result in Phase 4 that was different from the expected result.
- Checking that the rollback removed the test changes.

**My experience:** [Write about the issue you really encountered, the error or unexpected result, and what you did to fix it. If you did not face a particular issue, do not include it just to fill this section.]

