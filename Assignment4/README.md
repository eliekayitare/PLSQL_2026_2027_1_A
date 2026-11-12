# AUCA Registrar Module – Assignment 4

- Name: MUTWARE Shammah
- Student ID:20253SEN015
- Course: INSY 8311 – Database Development with PL/SQL
- Assignment: Assignment 4
- Database Used: Oracle Database 21c XE

## 1. Introduction

In this assignment, I worked on developing an AUCA Registrar Module using Oracle PL/SQL.

The main purpose of this project was to practice how PL/SQL can be used to manage student registration and other activities in a university database.

I worked on different functions and procedures that help to check whether students can register for courses, calculate grades, record scores, update GPAs, and generate course reports.

I also created a logging system to keep records of different actions performed in the registrar module.

## 2. Files Included in This Assignment

I organized my work into different SQL files so that each part of the assignment could be managed separately.

- **01_setup_and_baseline.sql:** I used this file to create the registrar log table and sequence and to perform the initial database queries.
- **02_functions.sql:** This file contains the five functions I created and tested.
- **03_procedures.sql:** This file contains the procedures used for logging, enrollment, score recording, and GPA recalculation.
- **04_batch_and_reports.sql:** I used this file to work on recalculating GPAs for multiple students and generating course reports.
- **05_registration_day_test.sql:** This file contains the registration-day test that I used to check whether the registrar module was working correctly.
- **README.md:** This file explains my work and how I tested the project.
- **20253SEN015_mutware_shammah_assignment4.pdf:** This is my assignment report containing the implementation results and testing evidence.

## 3. Functions Implemented

In this assignment, I created five functions:

1. `FN_LETTER_GRADE` – I used this function to convert a student's score into a letter grade such as A, B, C, D, or F.
2. `FN_STUDENT_NAME` – This function returns the student's name when a student ID is provided.
3. `FN_SEATS_LEFT` – I used it to calculate how many seats are still available in a course.
4. `FN_STUDENT_AVERAGE` – This function calculates the average score of a student.
5. `FN_CAN_ENROLL` – This function checks whether a student meets the requirements for registering for a particular course.

For `FN_CAN_ENROLL`, I used `VARCHAR2` as the return type instead of `BOOLEAN`. I did this because I wanted to use the function in SQL queries and return clear messages such as `OK`, `STUDENT NOT FOUND`, or `ALREADY ENROLLED`.

## 4. Procedures Implemented

I also created the following procedures:

1. `PR_LOG_ACTION` – Used to save registrar activities in the log table.
2. `PR_ROUND_SCORE` – Used to round scores to the nearest half-point.
3. `PR_ENROLL_STUDENT` – Checks registration eligibility before inserting a student into a course.
4. `PR_RECORD_SCORE` – Checks and records student scores and their corresponding grades.
5. `PR_RECALCULATE_GPA` – Calculates and updates the GPA of an individual student.

I also created two additional procedures:

- `PR_RECALCULATE_ALL_GPAS` – Used to recalculate the GPAs of multiple students using a cursor.
- `PR_COURSE_REPORT` – Used to display information about courses, including enrollment, available seats, average scores, and grade distribution.

## 5. How I Executed the Assignment

I used Oracle Database 21c XE and the `LECTURER` schema to develop and test my work.

I executed the SQL files in order, starting with the database setup and baseline queries, followed by the functions, procedures, batch processing, and registration-day test.

Before testing procedures that display output, I enabled server output using:

```sql
SET SERVEROUTPUT ON;
```

I also used SQL queries to check the results and confirm that the database objects were created successfully.

## 6. Testing and Results

I tested the functions and procedures using records available in my database.

During testing, I checked successful registration, rejected registration, duplicate enrollment, students with insufficient GPA, invalid scores, and students or courses that could not be found.

I also tested GPA recalculation and course reporting.

After completing the implementation, I checked the status of the functions and procedures using `USER_OBJECTS`. All 12 assignment functions and procedures showed a `VALID` status.

## 7. Registration-Day Test

For the final registration-day test, I noticed that the records in my database were different from some of the student IDs and enrollment records provided in the expected test examples.

My database contained student IDs from 1021 to 1070 and had 30 enrollments before the test. Because of this difference, I used available records to perform equivalent tests instead of using records that were not available.

The test included successful and rejected enrollment requests, score recording, invalid score handling, GPA recalculation, and course reporting.

The log results from my test were:

| Action | Number of records |
|---|---:|
| ENROLL | 2 |
| ENROLL_REJECTED | 5 |
| SCORE | 2 |
| SCORE_REJECTED | 2 |
| GPA_UPDATE | 1 |

After the test, I executed `ROLLBACK` to return the database records to their previous state.

I checked the database again and confirmed that:

- The total number of enrollments was 30.
- The total number of registrar log records was 36.
- Student 1049 was back to Active status.
- Course 115 had its original maximum capacity of 35.

This helped me understand how transactions and rollback work in Oracle. I also learned that sequence numbers are not returned to their previous values after a rollback.

## 8. Challenges I Faced and What I Learned

While working on this assignment, I faced some challenges when writing and testing SQL and PL/SQL statements.

I had to correct errors in some queries and procedures and make sure that the functions were returning the expected results. I also learned how to use cursors, exception handling, output parameters, and SQL%ROWCOUNT.

Another important thing I learned was how to use transactions to test database operations without permanently changing the original records.

Overall, this assignment helped me understand better how functions and procedures can work together in a real database system.

## 9. Conclusion

Through this assignment, I was able to develop and test different parts of the AUCA Registrar Module.

I gained more experience in using PL/SQL to handle student registration, scores, grades, GPA calculations, logging, and course reports.

I also improved my understanding of database transactions, cursors, and error handling. The final verification showed that all 12 assignment functions and procedures were valid.