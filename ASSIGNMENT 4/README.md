NAMES :INEZA Hope
ID:20252SEN107

 PL/SQL ASSIGNMENT 4

1. Project Description

This assignment implements a Student Registration System using Oracle PL/SQL.

The system manages student course registration, validates registration requests, records student scores, calculates letter grades, recalculates GPAs, generates course reports, and maintains a registrar activity log.


2. Project Structure

The project contains the following SQL files:

File

Description

01_setup_and_baseline.sql

Creates the registrar log table and sequence and executes baseline queries.

02_functions.sql

Implements the five required functions.

03_procedures.sql

Implements the five required procedures.

04_batch_and_reports.sql

Implements batch GPA recalculation and course reporting.

05_registration_day_test.sql

Executes registration-day tests, score tests, GPA tests, reporting, and rollback verification.

3.business rules implemented
rule     description

R1         only active students may enroll
R2         students cannot enroll in the same course more than once
R3         course capacity must not be exceed
R4         students enrolling in 599-level courses must have a gpa of at least 3.0.
R5         scores must be between 0 and 100 and rounded to the nearest 0.5
R6         letter grades are calculated based on student scrores.
R7          gpa is recalculated using graded courses,rounded to two decimal places,with a minimum of 4.00
R8         enrollment,rejection,scorechanges and gpa changes are recorded in registar log
R9         no commit or rollback statements are included inside stored procedures or functions




4.functions implemented

1.fn_letter_grade_calculates the letter grade from a score
2.fn_student_name_returns a students full name
3.fn_seats_left_calculates the remaining seats in a course
4.fn_student_average_calculates a students average graded score
5.fn_can_enroll_checks whether a student is eligible to enroll in a course


5.procedures implemented

1.pr_log_action_records activities in the registar log
2.pr_round_score_rounds scores to the  nearest 0.5.
3.pr_record_score_validates and records students score and letter grades
5.pr_recalculate_gpa_recalculates a students'sgpa and logs changes



6.two additional procedures were implemented 
.pr_recalculate_all_gpas_recalculates gpas for eligible active students and reports the number of changed and unchanged gpas
.pr_course_report_generates course reports showing instructors,availableseats,graded enrollmentscounts,average scores,grade distributions and department totals

course report test results

the computer science department repost returned:

metric                  result
total courses             10
total graded enrollments   47
overall average             86.02
GradeA                      22
grade B                     21
grade C                     0
grade D                     0
grade F                     0


7.phase 4-registration day_testig


student_id    couse_id  expected validation resultd    actual results
1010            103        duplicate enrollment        rejected:already enrolled
1001            101        duplicate enrollment        rejected :already enrolled
1016            110        gpa below 3.0               rejected:gpa too low
1004            104        student suspended           rejected:student not active
1020            115        available capacity          successfully enrolled
9999            101        student does not exist      rejected:student not found
1030            999        course does not exist       rejected:course not found

student 1049 specified in original test scenario was not available in my database . so i used student 1004


score testing
 
test                input     results
valid                 87.3     rounded to 87.3,grade B
valid                 91.2     rounded to 91.2,grade A
invalid                 105      reject:invalid score
missing enrollment      9999     rejected:enrollment not found

 GPA recalculation testing

gpa recalculation was tested for students 1001 and 1010

student id            old gpa    new gpa
1001                   3.57        3.57
1010                   3.50        3.50



registar log results


action            results
enroll              1
enroll_rejected     6
score               2
score_rejected      2
        

all required functions and procedures were checked using user_objects

reult:all 12 functions and procedures were valid




8  rollback verification

verification                result
total enrollments            61
students 1004 status          active
course 115 capacity           35
   

all log records were rolled back


conclusion

student registration system was successfully implemented and tested using oraclepl/sql the required functions an dprocedures  were created and validated the registration day tests demonstrated that the system correctly handles valid and invalid enrollment requests,score validation,gpa recalculation,loggingand course reporting .....  the final rollback confirmed that temporary test changes did not remain in the database.






