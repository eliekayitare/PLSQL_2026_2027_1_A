 PL/SQL Assignment 4 -- Student Registration System

Name: Ntwari Prince\
Student ID: 20252SEN107295\
course:** PL/SQL Assignment 4

 1. Project Description

This assignment implements a Student Registration System using Oracle
PL/SQL.

The system manages student course registration, validates registration
requests, records student scores, calculates letter grades, recalculates
GPAs, generates course reports, and maintains a registrar activity log.

 2. Project Structure

The project contains the following SQL files:

  -----------------------------------------------------------------------
  File                                Description
  ----------------------------------- -----------------------------------
  `01_setup_and_baseline.sql`         Creates the registrar log table and
                                      sequence and executes baseline
                                      queries.

  `02_functions.sql`                  Implements the five required
                                      functions.

  `03_procedures.sql`                 Implements the required procedures.

  `04_batch_and_reports.sql`          Implements batch GPA recalculation
                                      and course reporting.

  `05_registration_day_test.sql`      Executes registration-day tests,
                                      score tests, GPA tests, reporting,
                                      and rollback verification.
  -----------------------------------------------------------------------

 3. Business Rules Implemented

  -----------------------------------------------------------------------
  Rule                                Description
  ----------------------------------- -----------------------------------
  R1                                  Only active students may enroll.

  R2                                  Students cannot enroll in the same
                                      course more than once.

  R3                                  Course capacity must not be
                                      exceeded.

  R4                                  Students enrolling in 599-level
                                      courses must have a GPA of at least
                                      3.0.

  R5                                  Scores must be between 0 and 100
                                      and rounded to the nearest 0.5.

  R6                                  Letter grades are calculated based
                                      on student scores.

  R7                                  GPA is recalculated using graded
                                      courses, rounded to two decimal
                                      places, with a maximum of 4.00.

  R8                                  Enrollments, rejections, score
                                      changes, and GPA changes are
                                      recorded in the registrar log.

  R9                                  No `COMMIT` or `ROLLBACK`
                                      statements are included inside
                                      stored procedures or functions.
  -----------------------------------------------------------------------

 4. Functions Implemented

The following five functions were implemented:

1.  `fn_letter_grade` -- Calculates the letter grade from a score.
2.  `fn_student_name` -- Returns a student's full name.
3.  `fn_seats_left` -- Calculates the remaining seats in a course.
4.  `fn_student_average` -- Calculates a student's average graded score.
5.  `fn_can_enroll` -- Checks whether a student is eligible to enroll in
    a course.

 5. Procedures Implemented

The procedures identified in the assignment summary include:

1.  `pr_log_action` -- Records activities in the registrar log.
2.  `pr_round_score` -- Rounds scores to the nearest 0.5.
3.  `pr_record_score` -- Validates and records students' scores and
    letter grades.
4.  `pr_recalculate_gpa` -- Recalculates a student's GPA and logs
    changes.

 6. Additional Procedures

Two additional procedures were implemented:

-   `pr_recalculate_all_gpas` -- Recalculates GPAs for eligible active
    students and reports the number of changed and unchanged GPAs.
-   `pr_course_report` -- Generates course reports showing instructors,
    available seats, graded enrollment counts, average scores, grade
    distributions, and department totals.

Course Report Test Results

The Computer Science department report returned the following results:

  Metric                       Result
  -------------------------- --------
  Total courses                    10
  Total graded enrollments         47
  Overall average               86.02
  Grade A                          22
  Grade B                          21
  Grade C                           0
  Grade D                           0
  Grade F                           0

 7. Phase 4 -- Registration Day Testing

 Enrollment Tests

    Student ID   Course ID Expected validation      Actual result
  ------------ ----------- ------------------------ ------------------------------
          1010         103 Duplicate enrollment     Rejected: already enrolled
          1001         101 Duplicate enrollment     Rejected: already enrolled
          1016         110 GPA below 3.0            Rejected: GPA too low
          1004         104 Student suspended        Rejected: student not active
          1020         115 Available capacity       Successfully enrolled
          9999         101 Student does not exist   Rejected: student not found
          1030         999 Course does not exist    Rejected: course not found

Student `1049`, specified in the original test scenario, was not
available in the database. Therefore, student `1004` was used instead.

Score Testing

  Test                   Input Result
  -------------------- ------- --------------------------------
  Valid score             87.3 Rounded to 87.3; Grade B
  Valid score             91.2 Rounded to 91.2; Grade A
  Invalid score            105 Rejected: invalid score
  Missing enrollment      9999 Rejected: enrollment not found

 GPA Recalculation Testing

GPA recalculation was tested for students `1001` and `1010`.

    Student ID   Old GPA   New GPA
  ------------ --------- ---------
          1001      3.57      3.57
          1010      3.50      3.50

 Registrar Log Results

  Action                Result
  ------------------- --------
  `enroll`                   1
  `enroll_rejected`          6
  `score`                    2
  `score_rejected`           2

All required functions and procedures were checked using `USER_OBJECTS`.

Result: All 12 functions and procedures were valid.

8. Rollback Verification

  Verification            Result
  --------------------- --------
  Total enrollments           61
  Student 1004 status     Active
  Course 115 capacity         35

All log records created during the test were rolled back.

 9. Conclusion

The Student Registration System was successfully implemented and tested
using Oracle PL/SQL. The required functions and procedures were created
and validated. The registration-day tests demonstrated that the system
correctly handles valid and invalid enrollment requests, score
validation, GPA recalculation, logging, and course reporting.

The final rollback verification confirmed that temporary test changes
did not remain in the database.
