

Developer: Justine Umutoniwase
Student ID: 28782
Course Name: Database Development with PL/SQL
Project Name: Assignment 4 – AUCA Registrar Module

1. Module Structure

This project contains five SQL scripts, and they must be executed in the correct order.

01_setup_and_baseline.SQL – (Phase 0)

This script creates the log table (REGISTRAR_LOG), including its constraints and sequence. It also records the initial data for course capacity, GPA issues, and courses without grades. This data will be used as a reference when testing the module.

02_functions.SQL – (Phase 1)

This script contains five functions. Their main purpose is to check different validation rules before allowing certain operations in the database. The functions include:

- fn_letter_grade
- fn_student_name
- fn_seats_left
- fn_student_average
- fn_can_enroll

03_procedures.SQL – (Phase 2)

This script contains the main procedures used to perform different operations in the database. These procedures are:

- pr_log_action
- pr_round_score
- pr_enroll_student
- pr_record_score
- pr_recalculate_gpa

04_batch_and_reports.SQL – (Phase 3)

This script handles batch processing and reporting. It includes the pr_recalculate_all_gpas procedure, which uses a cursor loop to process student GPAs. It also contains the pr_course_report procedure, which uses an explicit outer cursor to generate reports based on departments.

05_registration_day_test.SQL – (Phase 4)

This is the main testing script for the module. It tests the different business rules from T1 to T15. Each test result is printed with its corresponding task number so that it is easier to understand and follow. Rollback commands are also included where needed.

2. Design Decisions

Using VARCHAR2 instead of Boolean in the Function

In the fn_can_enroll function, I decided to use VARCHAR2 instead of the Boolean data type.

The reason for this choice is that Oracle SQL does not allow Boolean values to be used directly in SQL statements in the same way as PL/SQL. By using VARCHAR2, the function can also be called in SQL statements and used during database operations.

Another advantage is that it allows the function to return different messages depending on the validation rule that has failed (R1–R4). This makes it easier to understand why a student is not allowed to enroll.

Explicit Inner Cursor Filtering

In the pr_course_report procedure, I used a WHERE clause in the inner cursor to select only active enrollments.

I did this because inactive enrollments, such as dropped or suspended courses, should not be included in the report. This helps make sure that the grade information, available seats, and department totals are calculated using only the correct enrollment records.

No COMMIT or ROLLBACK Commands

According to rule R9, I did not include COMMIT or ROLLBACK commands inside any of the functions or procedures.

This allows the procedures to perform their tasks without controlling the whole transaction. Instead, the main calling block is responsible for deciding whether the changes should be committed or rolled back.

3. Problems and Resolutions

Using SQL%ROWCOUNT Instead of Exceptions

Problem:

In the pr_record_score procedure, I needed to use SQL%ROWCOUNT to check whether an enrollment ID exists before recording a score. I also needed to get the current score so that I could include it in the log table.

However, I was not allowed to use a SELECT INTO exception block.

Resolution:

To solve this, I changed the structure of my code by using an inner anonymous block to retrieve the student ID, course ID, and previous score.

If the enrollment record does not exist, the values will be returned as NULL. After that, the UPDATE statement is executed, and SQL%ROWCOUNT is used to check whether any row was updated.

If SQL%ROWCOUNT returns 0, it means that no matching enrollment was found, so the procedure records the rejection in the log table.

Dynamic Enrollments

Problem:

While testing the script, I needed to record a score for a newly created enrollment. However, the sequence numbers can be different depending on the database used in each lab. Because of this, using a fixed enrollment ID would not always work.

Resolution:

I solved this by using a dynamic inline SELECT statement just before recording the score.

The query searches for the new enrollment belonging to student 1010 and course 103. This allows the correct enrollment ID to be retrieved automatically instead of depending on a fixed value.

4. Data Analysis

Batch Testing

As required by the briefing criteria, the anonymous test block includes ROLLBACK commands.

I performed two batch tests:

Batch 1 – Graded Courses >= 1

In this test, the script checks all active students and shows how many GPAs have changed compared to the initial values recorded in Phase 0.

Batch 2 – Graded Courses >= 3

In this test, fewer GPAs are expected to change because students who have not completed at least three graded courses are skipped.

The rollback commands allow me to perform these tests without permanently changing the original database data. This means I can test the procedures and still keep the database in its initial state.

Difference in the Number of Rows Between the Local Database and Lab Database (70 vs 75)

Problem:

According to the briefing criteria, the ENROLLMENTS table should contain 75 baseline rows. With this data, student 1010 should have a GPA of 3.05 during T13.

However, my local database contains only 70 baseline enrollment rows. Because of this difference, T13 returns a GPA of 3.50, while T15 returns 70 rows instead of 75.

Reason:

After checking the results, I found that the difference comes from the seed data available in my local database. My database has fewer historical scores for student 1010 compared to the lab database.

The fn_student_average function calculates the average using the available graded courses.
 The calculations are performed using the data available in each database. the final results are different because the two databases do not contain the same initial data.
