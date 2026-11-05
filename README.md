
- NAMES: DUSHIMIMANA DANIEL
- ID: 29496
- EMAIL: danieldushimimana96@gmail.com
- COURSE: Database development with PL/SQL
- COURSE CODE: INSY 8311
- GROUP: A
- DATE: 2rd November 2026


# Registrar Module Assignment

## Purpose

This assignment builds and tests an Oracle PL/SQL registration module. It begins with SQL queries that capture the database’s starting state, adds helper functions and procedures, produces cursor-based reports, and finishes with a registration-day integration test that rolls back its changes.

The work practices SQL joins and subqueries, PL/SQL functions and procedures, cursors, exception handling, transaction control, and testing.

## Before running the scripts

Run the scripts in order:

1. Create `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ`.
2. Run the Phase 0 baseline queries and save their output.
3. Create and test the helper functions.
4. Create the core procedures.
5. Create the batch procedure and course report.
6. Run `05_registration_day_test.sql`.

The examples use the schema names `STUDENTS`, `COURSES`, `ENROLLMENTS`, `DEPARTMENTS`, and `EMPLOYEES`. Table names alone do not confirm column names. Check the columns in your own schema and adjust scripts where necessary.

## Phase 0: Setup and SQL baseline

### 0.1 — Logging table and sequence

`REGISTRAR_LOG` records important actions taken by the module. Its primary key is `LOG_ID`; the action is required and restricted by a `CHECK` constraint to:

- `ENROLL`
- `ENROLL_REJECTED`
- `SCORE`
- `SCORE_REJECTED`
- `GPA_UPDATE`

`LOGGED_BY` and `LOGGED_AT` have defaults, so an insert can omit them and Oracle supplies the current user and date. `REGISTRAR_LOG_SEQ` supplies new log IDs.

The sequence and table setup prepares the module to keep a record of successful and rejected operations. The sequence is not transactional: rolling back an insert does not roll back a sequence value, so gaps in log IDs are normal.

### 0.2 — Baseline queries

These plain SQL queries capture the state of the data before the module changes anything. Save the actual output and compare it with later results.

- **Capacity overview:** Uses a `LEFT JOIN` so courses with no enrollments still appear. Conditional counting includes only Active enrollments. Seats left is capacity minus active enrollments; fill rate is the active count divided by capacity.
- **GPA check:** Compares each student’s stored GPA with a calculated GPA and lists differences greater than `0.5`.
- **Waiting for grades:** Uses a correlated subquery and `EXISTS` to list students with ungraded enrollments and count those enrollments. It intentionally does not join `STUDENTS` and `ENROLLMENTS`.

The baseline is useful only if its GPA calculation matches the GPA rule used by the later procedures.

## Phase 1: Helper functions

Functions return values and should not change database data.

### `FN_LETTER_GRADE`

Converts a score into a letter grade according to R6 and returns `NULL` when its input score is `NULL`. The score thresholds in the function must match the assignment’s actual R6 rule.

### `FN_STUDENT_NAME`

Looks up a student and returns their first and last name. If the ID does not exist, it catches `NO_DATA_FOUND` and returns `Unknown student`.

### `FN_SEATS_LEFT`

Returns the course capacity minus its number of Active enrollments. It returns `NULL` when the course ID does not exist. This function is reused by enrollment checks and course reports.

### `FN_STUDENT_AVERAGE`

Returns the average of a student’s graded scores, rounded to two decimal places. Since SQL `AVG` ignores `NULL`, the function considers only graded enrollments. It returns `NULL` when there are no graded scores.

### `FN_CAN_ENROLL`

Checks enrollment requirements in the required order and returns either `OK` or the first failure reason. Returning `VARCHAR2` makes the result usable in ordinary SQL expressions and gives the caller a readable reason to display or log.

On Oracle versions before 23c, PL/SQL `BOOLEAN` is not a SQL data type. A function returning `BOOLEAN` generally cannot be called as a SQL `SELECT` expression on those versions. Use the behavior supported by your Oracle version and the requirements of your course.

### Testing the functions

The Phase 1 `SELECT` calls each function using rows from the database. This checks that the functions compile and can be called from SQL. A test query returning a row does not by itself prove every edge case; also test cases such as a missing student, missing course, and `NULL` score where practical.

## Phase 2: Core procedures

Procedures perform operations and may update data. These procedures do not commit, so the caller controls whether changes are committed or rolled back.

### 2.1 — `PR_LOG_ACTION`

Inserts one row into `REGISTRAR_LOG` using `REGISTRAR_LOG_SEQ`. Other module procedures call this procedure rather than inserting log rows themselves. The logging columns with defaults are omitted from the insert.

### 2.2 — `PR_ROUND_SCORE`

Rounds an input score to the nearest `0.5` and returns the result through its `IN OUT` parameter. The test block demonstrates that `87.3` becomes `87.5`.

### 2.3 — `PR_ENROLL_STUDENT`

Calls `FN_CAN_ENROLL`. If enrollment is allowed, it inserts an Active enrollment with today’s date and no score or grade, logs `ENROLL`, and returns a success message. If enrollment is rejected, it inserts nothing, logs `ENROLL_REJECTED` with the reason, and returns a rejection message.

The procedure’s insert column names must match the actual `ENROLLMENTS` table.

### 2.4 — `PR_RECORD_SCORE`

Rejects scores outside the permitted 0–100 range. For a valid score, it rounds the score with `PR_ROUND_SCORE`, updates the enrollment’s score and letter grade, and checks `SQL%ROWCOUNT` to detect a nonexistent enrollment ID.

A successful update is logged as `SCORE`, with the old and new scores in the details. Invalid scores and missing enrollment IDs are logged as `SCORE_REJECTED`.

### 2.5 — `PR_RECALCULATE_GPA`

Reads the current GPA and calculates a replacement using R7. If there are no graded courses, it returns the current GPA in both OUT parameters and makes no update. If the GPA changes, it updates `STUDENTS` and logs `GPA_UPDATE` with the old and new values.

**Important: make the R7 calculation consistent throughout the assignment.** The baseline example calculates the average of converted grade points for each scored enrollment:

```sql
AVG(
    CASE
        WHEN score >= 90 THEN 4
        WHEN score >= 80 THEN 3
        WHEN score >= 70 THEN 2
        WHEN score >= 60 THEN 1
        ELSE 0
    END
)
```

That is not the same calculation as taking the average raw score and converting that single average into a grade-point value. `FN_STUDENT_AVERAGE` returns an average raw score, so using only that function and then assigning or converting the result may not implement the baseline R7 calculation.

Use the exact R7 rule from the assignment in the baseline query and `PR_RECALCULATE_GPA`. This matters especially because the expected results include decimal GPAs such as `3.57`; the example whole-number bands in the earlier procedure draft would not produce that kind of result.

## Phase 3: Batch processing and cursor report

### 3.1 — `PR_RECALCULATE_ALL_GPAS`

Uses a cursor `FOR` loop to select Active students who have at least the requested number of graded enrollments. It calls `PR_RECALCULATE_GPA` for each selected student and counts how many GPAs changed and how many stayed the same.

The procedure is tested twice: once with the default minimum of one graded course, and once with named notation setting `p_min_graded => 3`. Compare the results with the Phase 0 GPA check in the README or report.

The counts may not equal the number of students in the baseline GPA check: the batch procedure filters by Active status and minimum graded courses, and may count any GPA change rather than only changes greater than `0.5`. Explain differences using the actual filters and calculations used.

### 3.2 — `PR_COURSE_REPORT`

Uses an explicit outer cursor (`OPEN`, `FETCH`, `CLOSE`) over courses and a parameterized inner cursor over each course’s enrollments. It prints each course’s code, name, instructor, seats left, graded count, average score, and letter-grade distribution.

The report’s grade counts use a `CASE` statement for each graded enrollment. It finishes with a department total. The total average is weighted across graded enrollments, rather than calculated as an average of course averages.

In this schema, the course columns shown in the report include `COURSE_ID`, `COURSE_NAME`, `COURSE_CODE`, `INSTRUCTOR`, `DEPARTMENT`, and `MAX_STUDENTS`. The report therefore filters on `COURSES.DEPARTMENT` and uses `COURSES.INSTRUCTOR` directly. Confirm the `ENROLLMENTS` columns—especially `COURSE_ID` and `SCORE`—against your schema.

The three required calls demonstrate positional notation, named notation, and the default argument that reports all departments.

## Phase 4: Registration-day integration test

`05_registration_day_test.sql` tests the module as a whole in one transaction.

1. Changes student 1049’s status and course 115’s capacity for the test.
2. Loops through the seven enrollment requests and prints each procedure message.
3. Finds the enrollment ID for the new enrollment of student 1010 in course 103, then records the requested scores.
4. Recalculates GPAs for students 1001 and 1010 and prints the old and new values.
5. Runs the Computer Science course report.
6. Displays log counts by action for the test and checks module objects in `USER_OBJECTS`.
7. Rolls back the test data and displays post-rollback counts.

Run the test in a session where you are comfortable rolling back the session’s pending work. A `ROLLBACK` undoes all uncommitted changes in that session, not only changes made by the test block. It also undoes the test’s table inserts and updates, but sequence increments remain consumed.

The final enrollment count should return to 75 if that was the count before the test and no other work changed it. The total log count after rollback is zero only if the log table was empty before the test. If it already contained rows, verify that the test’s rows were rolled back rather than expecting the entire table to be empty.

For the report, record actual output rather than assuming it will match the expected results. If a result differs, investigate the relevant data, rule implementation, and schema before explaining the difference.

## What I learned

- SQL joins, grouping, conditional aggregation, correlated subqueries, and `EXISTS` can answer different kinds of reporting questions.
- Functions are useful for reusable calculations and checks; procedures are useful for coordinated actions such as inserting, updating, and logging.
- Explicit and parameterized cursors let a report process parent rows and their related child rows.
- Exceptions such as `NO_DATA_FOUND`, and attributes such as `SQL%ROWCOUNT`, help handle missing data.
- OUT and IN OUT parameters pass results back to the caller.
- A shared logging procedure keeps audit behavior consistent.
- `ROLLBACK` supports repeatable integration tests, but transaction scope and nontransactional sequences must be understood.
- Validation queries and saved baseline results help detect whether later changes behave as intended.

## Important points to remember

- Check actual table and column names; a list of tables does not reveal their columns.
- Keep the implementation, baseline SQL, and reports consistent with the exact R1–R8 rules.
- In particular, implement R7 identically in both the baseline GPA check and GPA recalculation.
- Validate score limits and rounding before updating data.
- Check `SQL%ROWCOUNT` immediately after the statement whose affected rows you need to test.
- Log through `PR_LOG_ACTION` and do not commit inside these procedures unless the assignment explicitly requires it.
- Run the integration test in a safe session and review its actual output.

## Important lesson

The most important lesson from this assignment is that a working PL/SQL module depends on consistency: the schema, business rules, reusable functions, procedures, reports, and tests must all agree. A procedure can compile and still calculate the wrong result if it interprets a rule differently from the baseline query. Verify the rules and columns, test edge cases, and compare actual output with a saved baseline before concluding that the module is correct.

# END OF ASSIGNMENT 4
