# Assignment 4 — Registrar Module

**Student:** Ishimwe Divin  
**Student ID:** 29524  
**Branch:** `ishimwe_divin_29524_assignment4`

## 1. Project overview

Task creates a simple Registrar Module utilizing Oracle PL/SQL. It helps students in enrolling, recording their scores, updating GPA, and also gives a report on the courses.

The project consists of five SQL scripts. Each script uses objects defined in the preceding one; therefore, all scripts must be run in the following order.

## 2. Files and execution order

| Script | What it does |
|---|---|
| `01_setup_and_baseline.sql` | Creates the registrar log table and its sequence, then runs baseline queries on course capacity, student GPAs and courses without grades. |
| `02_functions.sql` | Creates the functions used to obtain student names, calculate letter grades and averages, check available seats, and decide whether enrolment is allowed. |
| `03_procedures.sql` | Adds the procedures for logging actions, rounding scores, enrolling students, recording scores and recalculating an individual GPA. It also contains basic procedure tests. |
| `04_batch_and_reports.sql` | Recalculates GPAs for eligible active students and produces course reports, including department totals. |
| `05_registration_day_test.sql` | Runs the combined registration-day scenario, checks the log and object status, and rolls back the test changes. |

Execute the scripts when logged in with the appropriate course schema and plug-in database. In the present scenario, this implies ensuring that the login is done through the `LECTURER` user in `XEPDB1`.

## 3. How the module is organized

### Enrolment checks

The fn_can_enroll function verifies the student and the course before enrolling the student to the class. The function validates that the student is active, the existence of the course, existence of previous enrollment of the same student in that course, seat availability, and lastly, the GPA eligibility for a 500-level course.

Rather than outputting either "TRUE" or "FALSE," it returns "OK" if the student is allowed to enrol, otherwise it will return a brief description of the error encountered. This provides the `pr_enroll_student` function with a definite reason to incorporate into its output.

### Scores and grades

The `pr_record_score` function ensures the validity of the entered score before updating the enrolment record with the new score. The valid score is rounded off to the nearest half point using the `pr_round_score` function. The letter grade is then calculated using the `fn_letter_grade` function.

The score validation process will be performed using a local copy of the input score since the input parameter is read-only. It is declared as `NUMBER` in order for the abnormal score value to pass through the validation process with the appropriate rejection message instead of being assigned a narrow column value.

### GPA calculation

The `fn_student_average` function computes the average of the recorded marks for the student, but excluding any enrolment without a mark. The GPA is calculated using the `pr_recalculate_gpa` procedure based on the assignment requirement using the average obtained above. The GPA is updated and recorded only when it differs from the current one.

The batch function `pr_recalculate_all_gpas` runs the calculation for all the enrolled students that satisfy the threshold condition of minimum grade course count. It provides details of students who have changes and those that do not.

### Course reporting

`pr_course_report` employs a parent cursor to iterate on the chosen courses, and a parameterized child cursor to fetch their enrolments. For each course, it prints out the instructor name, available seats, the number of graded enrolments, and average score and grade distributions.

The report also classifies its totals into departments. Grades are computed using the score using the `fn_letter_grade` function and not from any stored grade which might differ from the scores.

## 4. Logging and transaction handling

Enrolments, unsuccessful enrolments, scores change, rejected scores and GPA modification are stored in the `registrar_log` table. The `pr_log_action` procedure consolidates logging operations in order to ensure uniformity in all procedures' logs.

These procedures do not make `COMMIT` or `ROLLBACK`. It will be done in the script or by the person who invokes the procedure. This is significant because of the registration day test which can perform various actions, check the outcome and then make just one `ROLLBACK`.

Log ID at the start of the test is stored in Script 05. After this, the verification queries make use of the stored Log ID to differentiate the log entries for the current test from older ones.

## 5. Important implementation choices

- - **Column-based declarations:** `%TYPE` is employed in declaring variables and parameters related to table columns to ensure compatibility between variable data types and database columns. - **Reusable functions:** Seat calculations and letter grades evaluation are performed using functions in order not to repeat the same code. - **Rejection reasons provided:** Enrollment procedures produce rejection reason in the form of the first failed rule to give the procedure the opportunity to inform about the refusal. - **Safe score verification:** Score range checking occurs before updating the enrolment row. Thus, a rejected score is not going to override an old one. - **Protection from duplicate enrolment:** The enrolment check searches for duplicate student/course pairs. The procedure is also able to handle the duplicate key error in case some other session creates the same enrolment pair. - **Logging only the GPA updates:** GPA calculation procedure logs GPA updates only if there was a change in the value stored in the table. - **Departmental totals grouping:** Small local procedure prints out the departmental totals.

## 6. Testing and verification

The script has some tests for compiling and samples of good and failed operations. Script 05 compiles all the operations into one scenario on the registration day.

The scripts having been run, consider the following:

1. Ensure that the procedure is listed as `VALID` in `USER_OBJECTS`. 2. Examine the `DBMS_OUTPUT` messages for the answers provided by the enrolment and score procedures. 3. Inspect the logs produced in the testing process. 4. Verify the output of the final query in Script 05 to confirm the rollback of the test transaction.

For the last question in Script 05, it is expected that the initial enrolment will be **75** while the test log count will be **0** due to rollback. This is based on the data provided at the start of the assignment. You should verify the initial count of rows in the database to avoid assuming that the expected count is the correct one. The test will temporarily set the maximum class size of course 115 to 3 and student 1049 to `Suspended`.

* *Record your results for the above tests after executing the scripts: **Compilation status: [your result here] Registration-day test: [your result here] Number of enrolments after rollback: [your result here] Number of rows in test log after rollback: [your result here]*

## 7. Running the scripts again

The Script 01 creates the `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ` from scratch after dropping them. Re-executing the same will result in the elimination of existing registrar log entries. This script should only be run when resetting the assignment log is necessary.

Both Scripts 03 and 04 contain test queries. Both test sections contain the `ROLLBACK` keyword because the changes made during testing should not be intended to stay in the database. Execute the scripts consecutively, reading Oracle error messages if necessary before continuing to the next stage.

## 8. What I learned

By going through this module, I have learned how PL/SQL functions and procedures can interact and complement each other rather than performing everything in one single block. The other thing I have learned is about parameter modes, exception handling, cursor, SQL aggregates, and transactions.

One valuable learning is that an algorithm can do multiple tasks at once and does not have to define when to commit all of its work together. The separation of `COMMIT` and `ROLLBACK` commands from the algorithm makes testing and rollback easier.
