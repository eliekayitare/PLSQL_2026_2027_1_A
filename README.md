
PHASE 0: Setup and SQL Baseline 
===
01. The audit table

Column   	    Purpose

audit_id	    Unique identifier for each audit record
enrollment_id	Identifies the affected enrollment
student_id	    Identifies the student
course_id	    Identifies the course
action	        I = Insert, U = Update, D = Delete
old_status	    Status before the change
new_status	    Status after the change
old_score	    Score before the change
new_score	    Score after the change
old_grade	    Grade before the change
new_grade   	Grade after the change
changed_by	    Database user who performed the change
changed_at	    Date and time of the change

02. SQL baseline
Grade missmatch check
the db returned 13 row from different courses

Capcity check
No course that had an enrollment number greater than what it supposed to handle.

Formatting check 
No name or email was returned

PHASE 1: trg_support_pkg, Error Codes and Maintenance Mode
===
trg_surpport_pkg testing

SET SERVEROUTPUT ON

DECLARE
BEGIN

    -- TEST 1: Course full error
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('TEST 1:');
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);

            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Correct error code');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: Incorrect error code');
            END IF;
    END;


    -- TEST 2: Invalid score error
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_score,
            'Score must be between 0 and 100'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 2:');
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);

            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Correct error code');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: Incorrect error code');
            END IF;
    END;


    -- TEST 3: Maintenance mode
    trg_support_pkg.set_maintenance_mode(TRUE);

    IF trg_support_pkg.is_maintenance_mode() THEN
        DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Maintenance mode: ON');
    END IF;

    trg_support_pkg.set_maintenance_mode(FALSE);

    IF NOT trg_support_pkg.is_maintenance_mode() THEN
        DBMS_OUTPUT.PUT_LINE('Maintenance mode: OFF');
    END IF;

END;
/


Phase 2: Row-Level Validation Triggers, BEFORE

1. trg_students_validate
Requirement: Clean names and email, provide a default status, and reject invalid email addresses or statuses using error -20101.

Testing
INSERT INTO students (
    student_id,
    first_name,
    last_name,
    email,
    status
)
VALUES (
    999,
    '  pRINCE  ',
    '  mUGISHA  ',
    ' PRINCE@GMAIL.COM ',
    NULL
);

Checking the table
SELECT * FROM STUDENTS
WHERE STUDENT_ID = 999;

2. trg_enrollments_before_insert
Requirement:

When a new enrollment is inserted:
1. Fill missing enrollment_date.
2. Fill missing status.
3. Retrieve the student's status and GPA.
4. Retrieve the course code.
5. Reject students who are not Active (-20102).
6. Reject students with GPA below 3.0 enrolling in a 500-level course (-20109).

3. trg_enrollments_score
This trigger is particularly important because it maintains data consistency between score and grade.

Requirement:
- Reject a grade change without a score change (-20105).
- Reject scores outside 0–100 (-20104).
- Round the score using reg_util_pkg.round_score.
- Calculate the grade using reg_util_pkg.letter_grade.

4. trg_courses_protect
This trigger protects courses from two dangerous operations.

Requirement 1: Prevent deleting a course that has enrollments (-20106).

Requirement 2: Prevent reducing max_students below the current number of Active enrollments (-20107).

Different testing

--Invalid score
UPDATE enrollments
SET score = 105
WHERE enrollment_id = 1001;

--Grade independate upgrade
UPDATE enrollments
SET grade = 'A'
WHERE enrollment_id = 1001;

--Course capacity protectioon
UPDATE courses
SET max_students = 1
WHERE course_id = 201;

--Course deletion protection
DELETE FROM courses
WHERE course_id = 201;


Phase 3: Audit, Cascade and Statement-Level Triggers

1. trg_enrollments_audit
Objective: Every time an enrollment is inserted, updated, or deleted, record the operation in ENROLLMENT_AUDIT.

2. trg_students_status_cascade
Objective: When a student's status changes from Active to another status, automatically change all their Active enrollments to Dropped.

There is one special requirement, I used a WHEN clause.

3. trg_enrollments_capacity
Objective: After an INSERT or UPDATE of enrollment status has finished, check whether any course has more Active enrollments than its max_students.

If a course exceeds its capacity, raise error -20103 and undo the entire SQL statement.

4. trg_enrollments_maintenance
Objective: Prevent any INSERT, UPDATE or DELETE on ENROLLMENTS while maintenance mode is enabled.

You already implemented maintenance mode in trg_support_pkg.

The mutating table

testing code
INSERT INTO enrollments (
    enrollment_id,
    student_id,
    course_id,
    enrollment_date,
    status
)
SELECT
    9000 + s.student_id,
    s.student_id,
    201,
    SYSDATE,
    'Active'
FROM students s
WHERE s.status = 'Active'
  AND s.student_id IN (1001, 1002, 1003);


While Oracle is processing the INSERT statement, the ENROLLMENTS table is considered mutating.
A row-level trigger cannot safely query the same table that is currently being modified.
In other words Oracle starts inserting an enrollment, the row-level trigger executes, the trigger attempts to SELECT from ENROLLMENTS, Oracle detects that the table is mutating Oracle raises ORA-04091.
This restriction protects data consistency.

While the row level trigger excutes at every row the statement level triggers executes after the entire SQL statement finishes at that point, Oracle allows the trigger to query ENROLLMENTS after the modification is complited.



Phase 4: Audit Report

testing the audit procedure
BEGIN
    report_pkg.audit_report;
END;
/


Phase 5: Go-Live Test and Trigger Management
