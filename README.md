#Names: Eric KAYIHURA
#ID: 29719
#Assignment 6: Guarding the Registrar Data - Triggers


## How the Triggers Work Together
The triggers are organized according to their responsibilities:

#Student validation: trg_students_validate checks student information before insertion or updating. It formats names and email addresses, assigns a default status, and validates the data.

#Enrollment validation: trg_enrollments_before_insert checks whether the student exists, is active, and is eligible to enroll in the selected course. It also supplies default enrollment values.

#Score validation: trg_enrollments_score validates scores, rounds them using reg_util_pkg, and automatically calculates the corresponding grade.

#Course protection: trg_courses_protect prevents deleting courses that have enrollments and prevents reducing course capacity below the number of active enrollments.

#Capacity protection: trg_enrollments_capacity checks the total number of active enrollments after a statement to ensure that course capacity is not exceeded.

#Audit logging: trg_enrollments_audit records enrollment insertions, updates, and deletions in ENROLLMENT_AUDIT.

#Student status cascade: trg_students_status_cascade automatically changes active enrollments to Dropped when a student's status changes from Active to a non-Active status.

#Maintenance protection: The maintenance-mode trigger prevents INSERT, UPDATE, and DELETE operations on ENROLLMENTS while maintenance mode is enabled.

## Order of Trigger Execution for an INSERT on ENROLLMENTS

#When an INSERT statement is executed on the ENROLLMENTS table, Oracle processes the relevant triggers in the following order:

#BEFORE STATEMENT - Maintenance protection: Checks whether maintenance mode is enabled. If it is enabled, the operation is rejected.

#BEFORE EACH ROW - trg_enrollments_before_insert: Supplies default enrollment date and status, checks that the student exists and is active, checks that the course exists, and verifies the GPA requirement for 500-level courses.

#BEFORE EACH ROW - trg_enrollments_score: If the INSERT includes a score or grade, validates the score, rounds it, and calculates the correct grade.

#AFTER EACH ROW - trg_enrollments_audit: Records the successful insertion in the ENROLLMENT_AUDIT table.

#AFTER STATEMENT - trg_enrollments_capacity: Counts active enrollments and checks that the course capacity has not been exceeded.

##The two BEFORE EACH ROW triggers belong to the same timing point. Oracle does not guarantee their relative execution order unless an explicit ordering mechanism such as FOLLOWS is defined. Their responsibilities are designed to work independently.

## Design Decisions

I used BEFORE triggers for validation and data correction, and AFTER triggers for auditing and related operations. I separated responsibilities to make each trigger easier to understand and maintain.

I also used packages to centralize error codes and reuse score-rounding and grade-calculation functions. Statement-level validation was used for course capacity to check the final result of a statement.

## README QUESTIONS

#README question 1: first try to put the capacity check of rule R4 inside trg_enrollments_before_insert, and test it with an INSERT ... SELECT statement. Include a screenshot of the error you get, explain what it means, and explain why the statement-level trigger solves the problem.

#Answer: I first placed the R4 capacity check inside the BEFORE EACH ROW trigger. When I tested it using an INSERT ... SELECT statement, Oracle returned ORA-04091: table ENROLLMENTS is mutating.

This means a row-level trigger cannot query the same table that is currently being modified.

I solved this by moving the capacity check to trg_enrollments_capacity, an AFTER STATEMENT trigger. It runs after the statement finishes processing its rows, allowing it to safely check the total active enrollments and enforce course capacity.

#README question 2: ALTER TRIGGER is a DDL statement. Explain what that means for any uncommitted changes in your session, and why trigger management is therefore kept out of the Go-Live test script.

#Answer: ALTER TRIGGER is a DDL (Data Definition Language) statement because it changes the database structure or trigger definition.

DDL statements cause an implicit COMMIT, meaning any uncommitted changes in the current session are saved automatically.

Therefore, trigger management is kept separate from the Go-Live test script to prevent accidental commits of test data that should be rolled back.

#README question 3: now that the triggers enforce rules R3, R4 and R11, which checks inside your Assignment 5 registrar_pkg have become redundant? Explain whether you would remove them or keep them, and why.

#Answer: The checks for student eligibility (R3), course capacity (R4), and minimum GPA for 500-level courses (R11) inside registrar_pkg have become redundant 

because database triggers now enforce these rules automatically. I would keep the checks in registrar_pkg because they provide clear error messages to users 

before attempting an operation. The triggers provide an additional layer of protection, ensuring that the rules are enforced even when users modify the tables 

directly.