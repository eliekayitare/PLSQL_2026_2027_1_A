# Assignment 4: AUCA Registrar Module

**Procedures and Functions**

Benitha Uwituze Rutagengwa
ID: 20253SEN054
Branch: 20253SEN054_benitha_uwituze_assignment4

## 1. How the module is organised

I organised the module into five SQL scripts, each handling a different part of the assignment:

- **01_setup_and_baseline.sql:** Creates the `REGISTRAR_LOG` table and sequence, then runs three queries to check course capacity, GPA differences, and students waiting for grades.
- **02_functions.sql:** Creates the five helper functions: `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, and `fn_can_enroll`. It also includes SELECT statements to test them.
- **03_procedures.sql:** Creates the main procedures for logging actions, rounding scores, enrolling students, recording scores, and recalculating individual GPAs.
- **04_batch_and_reports.sql:** Creates `pr_recalculate_all_gpas` for recalculating multiple students' GPAs and `pr_course_report` for generating course reports. It also includes tests for both.
- **05_registration_day_test.sql:** Tests how the functions and procedures work together through different enrollment requests, score updates, GPA recalculations, and reports. It ends with a `ROLLBACK` to undo the test changes.

### How the objects call each other

The functions and procedures work together, with some handling specific checks and calculations while others use their results to perform operations.

- `pr_enroll_student` calls `fn_can_enroll`, which calls `fn_seats_left` to check course capacity. It also calls `fn_student_name` to get the student's name and `pr_log_action` to record the result.
- `pr_record_score` calls `pr_round_score` to round the score and `fn_letter_grade` to get its letter grade. It then calls `pr_log_action`.
- `pr_recalculate_gpa` calls `fn_student_average` to calculate the student's average and `pr_log_action` to record GPA updates.
- `pr_recalculate_all_gpas` calls `pr_recalculate_gpa` for each eligible student.
- `pr_course_report` calls `fn_letter_grade` and `fn_seats_left` to display grade distributions and available seats.

This helped me avoid repeating the same calculations and checks in different procedures.

## 2. Design decisions

### 2.1 Why fn_can_enroll returns VARCHAR2 instead of BOOLEAN

I used `VARCHAR2` because I needed the function to explain why an enrollment was rejected, not just return TRUE or FALSE.

There are six possible rejection reasons:

- STUDENT NOT FOUND
- STUDENT NOT ACTIVE
- COURSE NOT FOUND
- ALREADY ENROLLED
- COURSE FULL
- GPA TOO LOW

The function returns `OK` if all conditions are met. Otherwise, it returns the first reason that prevents enrollment. `pr_enroll_student` then uses this result to log the rejection and display the appropriate message.

Another reason is that BOOLEAN is a PL/SQL data type and is not supported in SELECT statements in some Oracle versions. Since I also wanted to call this function from a SELECT statement, `VARCHAR2` was a suitable choice.

**BOOLEAN experiment:**

I created a small function that returns BOOLEAN and tried calling it using:

`SELECT test_boolean(1) FROM dual;`

The error I received was:
[
Error starting at line : 1 in command -
SELECT test_boolean(1) FROM dual
Error at Command Line : 1 Column : 8
Error report -
SQL Error: ORA-00904: "TEST_BOOLEAN": invalid identifier
]

### 2.2 Why the functions only read data

I kept the functions focused on retrieving information and performing calculations without changing database records.

For example:

- `fn_student_name` retrieves a student's name.
- `fn_seats_left` calculates the remaining seats.
- `fn_student_average` calculates a student's average score.

This is important because the functions are also called from SELECT statements. Functions used in SQL queries cannot perform data-changing operations such as INSERT, UPDATE, or DELETE.

I therefore used procedures for operations that change data, such as enrolling students, recording scores, and updating GPAs.

### 2.3 Why there is no COMMIT or ROLLBACK inside the objects (R9)

I left `COMMIT` and `ROLLBACK` out of the procedures so that the caller can decide whether to save or undo the changes.

For example, the Registration Day test performs several operations within one transaction and ends with a single `ROLLBACK`. This allows me to undo all the test changes together.

After the rollback, I confirmed that:

- `REGISTRAR_LOG` had 0 rows.
- Student 1049 was back to `Active`.
- Course 115 had its original capacity of 35.
- `ENROLLMENTS` had returned to its original 70 rows.

If the procedures had committed their changes, I would not have been able to undo the entire test this way.

### 2.4 Why pr_record_score checks the score range before updating and then uses SQL%ROWCOUNT

I first check whether the score is within the allowed range of 0 to 100. This prevents invalid scores from being saved.

For example, in T10, I tried recording a score of 105 for enrollment 5. The procedure rejected it without changing the existing score.

After validation, the procedure rounds the score, gets its letter grade, and updates the enrollment.

I then use `SQL%ROWCOUNT` to check whether the UPDATE affected any rows:

- If it returns 0, the enrollment ID does not exist.
- Otherwise, the score was successfully updated.

The SELECT at the start is only there to get the old score and the student and course IDs for the log. I use `SQL%ROWCOUNT`after the UPDATE to find out whether the enrollment really exists: if it is 0, nothing was updated, so the procedure returns`Rejected: enrollment not found`, as in T11 with ID 9999.

## 3. Phase 0 GPA check vs pr_recalculate_all_gpas

In Phase 0, I compared the stored GPAs with the calculated GPAs using rule R7. The query only displayed students whose GPA difference was greater than 0.5.

It returned one student:

| Student ID | Name          | Stored GPA | Calculated GPA |
| ---------- | ------------- | ---------: | -------------: |
| 1050       | Xander Morris |       3.00 |           3.62 |

In Phase 3, I tested `pr_recalculate_all_gpas` with two different minimum numbers of graded courses.

| Check                             | Changed | Unchanged |
| --------------------------------- | ------: | --------: |
| Default (minimum 1 graded course) |      47 |         0 |
| Minimum 3 graded courses          |       5 |         0 |

The difference is because the Phase 0 query only showed GPA differences greater than 0.5, while the procedure updates any GPA that does not exactly match the calculated value.

When I set `p_min_graded => 3`, only five students qualified because they had at least three graded courses.

Both calls returned 0 unchanged students, meaning none of the eligible students had an exactly matching stored GPA.

I also used `ROLLBACK` after each call so that both tests started with the same original data.

## 4. Lessons learned

- I learned to follow the correct order when running scripts and check which ones should not be run twice. Running the setup script again, for example, causes errors because the table and sequence already exist. Not following the order initially gave me some trouble.
- I also learned to pay closer attention to SQL and PL/SQL syntax. Small mistakes can sometimes be difficult to identify, so checking the syntax carefully is important.

## 5. Challenges

- The assignment was quite big, and some parts were confusing at first, especially understanding how the different functions and procedures worked together.
- There were also some PL/SQL concepts I didn't know well, especially in the 04 file. I discussed them with classmates I am close to, who shared some information that helped me understand them better.

Overall, I was able to work through the different phases, test my code, and complete the assignment.
