NAMES:INEZA Hope
ID:20252SEN107

ASSIGNMENT 6-GUARDING THE REGISTAR DATA WITH TRIGGERS

1.OVERVIEW
THIS ASSIGNMENT FOCUSED ON USING ORACLE TRIGGERS AND PL/SQL PACKAGES TO PROTECT REGISTAR DATA AND AUTOMATICALLY ENFORCE BUSINESS RULES

THE MAIN OBJECTIVE WAS TO MAKE SURE THAT IMPORTANT RULES ARE ENFORCED AUTOMATICALLY WHEN STUDENTS,COURSES,AND ENROLLMENTS ARE INSERTED,UPDATED,OR DELETED.


2.WHAT I IMPLEMENTED

the main objects implemented in this assignment were:
. trg_support_pkg
. trg_students_validate
. trg_enrollments_before_insert
. trg_enrollments_score
. trg_courses_protect
. trg_enrollments-audit
. trg_students_status_cascade
. trg_enrollments_capacity
. trg_enrollments_maintenance
. report_pkg.audit_report

the triggers enforce rules such as student validation,enrollment restrictions,score validation.course capacity,auditing,status cascading and maintenance mode

3.phase 0---set up and baseline
i checked the existing registar database and created the required enrollment audit table and sequence


the baseline checks looked for:

1.grade mismatches
2.course capacity violations
3.students formatting problems

the baseline was important because it showed the condition of database before new trigger roles were applied

4.phase1---trigger support package

i created trg_support_pkg to centralize the error codes and mantainance_mode logic.

the package contains error constants from -20101 to -20109.

for example:
. -20101-invalid student data
. -20101-student not active
. -20103-course is full
. -20104-invalid score
. -20105-grade can not be changed independently
. -20106-course is in use
. -20107-capacity is too low
. -20108-maintenance mode
. -20109-gpa is too low
using one support package makes trigger errore easier to mantain

5.phase2---validation triggers

i created four before row_level triggers.

trg_student_validate
this triger validates student information.

it:

.trims and formats student names;
. converts email addresses to lowercase;
. validates the email format;
. gives new students the default status active;
. allows only the required student statuses.

this implements R1
trg_enrollments_before_insert

this trigger handles new enrollment defaults and checks.

it:
. sets the enrollments date when it is not provided;
. sets the enrollments status to active;
. checks that the student is active;
. checks the gpa requirement for 500-level courses

this implements R2,R3,R11

TRG_ENROLLMENTS_SCORE

this trigger validates score and grades.

it uses reg_util_pkd to round scores and calculate the correct letter grade.

it also prevents auser from changing the grade independently of the score.

this implements R5 and R6.

trg_courses_protect

this trigger protects courses from invalid changes  
it prevents:

. deleting a course that has enrollments;
. reducing maximum capacity below the current active enrollment count

this implements R9.

6.phase3---Audit,cascade,capacity,and maintenance

four additional triggers were created

trg_enrollment_audit

this trigger records enrollment insert,update,and delete operations in enrollment_audit

it stores information such as the old and new status,score and grade

this implements R7


trg_students_status_cascade

when student's status changes from active to anon active status,the trigger changes the student's active enrollments to dropped.

this implement R8

trg_enrollment_capacity

this is a statement_level trigger used to chaeck course capacity after enrollment changes

using a statement-level trigger avoids the mutating-table problem that can happen when a row-level trigger tries to query the table currently being changed.

this implements R4.

trg_enrollments_maintenance
this trigger prevents enrollment insert,update or delete operations when maintenance mode is enabled

this implements R10
7. phase 4---audit report

i added audit_report to report_pkg

the procedure displays enrollment audit history from a specified timestamp and provides summary counts for
. inserts
. updates.
. deletes

it uses an outer cursor for enrollments and a parameterized inner cursor for their audit records

the audit records are ordered by the change time and audit id

8.phase 5- go-live-testing

the go-live test file contains tests for the trigger rules

the test cover:
.student validation
.enrollment defaults
.inactive students
.course capacity
.gpa restrictions
.score and grade validations
.course protection
.maintenance mode
.enrollment auditing
.rollback and restoration of the original database state

the tests were designed as normal sql operations instead of using the registar package so that the triggers themselves could be verified

the final rollback is important because it returns the database to its original state after the tests

9.mutating table experiment

i first considered putting the course-capacitiy check directly inside a row-level enrollment trigger.

the problem is that the row-level trigger fires while the enrollments table is still being modified.if the trigger tries to query the same enrollments table,oracle can raise a mutating-table error

the solution is to use a ststement-level trigger for the capacity check

a statement-level trigger runs after the aststement has completed its row-level changes,so it can safely examine the enrollment data
this is why trg_enrollments_capacity is a statement-level trigger.

10.trigger management

the 07_trigger_management.sql file was used to insepct and manage triggers

i checked the triggers names,tables,trigger types,events and statuses

i also temporarily disabled trg_enrollments_audit
performed an enrollment update and checked that no new audit record was created whilethe trigger was disabled

the transaction was then rolled back and the trigger was enabled again

finally,i checked the validity of the package and triggers and repeated the phase 0 baseline checks

11. why alter trigger was kept separate

alter trigger is a DDL operation in oracle
ddl can cause an implicit commit,which means it can affect uncommitted changes in current transaction

because the go-live tests needs to run in one transaction and finish with a rollback,trigger management was kept in a separate file

this prevents trigger enable/disable operations from interfering with the transaction used for the go-live tets


12.Assignment 5 checks that became redundant

some checks that were previously performed manually in registar_pkg became less necessary after the triggers were introduced

for example,checks for
. whether a student is active;
. whether a course has reached capacity;
. whether a student meets the gpa requirements for a 500-level course.

the triggers now enforce these rules automatically even when someone uses direct sql instead of the registar package.

however,application-level checks can still be useful for giving users friendly messages before attempting an operation.


CONCLUSION:
Assignment 6 improved the registrar database by using triggers to protect and control important data. The triggers validate student and enrollment information, enforce business rules, record changes for auditing, prevent invalid operations, and handle maintenance mode. Testing showed that the rules work as expected and help keep the database accurate, secure, and consistent.


 
