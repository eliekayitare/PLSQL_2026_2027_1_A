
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

trg_students_validate
Requirement: Clean names and email, provide a default status, and reject invalid email addresses or statuses using error -20101.

trg_enrollments_before_insert
Requirement:

When a new enrollment is inserted:
1. Fill missing enrollment_date.
2. Fill missing status.
3. Retrieve the student's status and GPA.
4. Retrieve the course code.
5. Reject students who are not Active (-20102).
6. Reject students with GPA below 3.0 enrolling in a 500-level course (-20109).


