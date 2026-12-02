
-- =========================================================
-- Assignment 6: Go-Live Test
-- Student: Desiree Monconjay Jacobs
-- Student ID: 25902
-- Group: A
-- Schema: DESIREE
-- Database: XEPDB1
-- File: 06_go_live_test.sql
--
-- Purpose:
-- Verify that database triggers enforce rules R1-R11
-- using plain SQL statements, without registrar_pkg.
--
-- All tests run in one transaction.
-- The final step generates the audit report and rolls
-- back all test changes.
-- =========================================================

SET SERVEROUTPUT ON;

SAVEPOINT go_live_start;

-- =========================================================
-- G1: Recalculate grades for all scored enrollments
-- Expected: 71 rows updated and zero grade mismatches
-- =========================================================

DECLARE
    v_rows_updated NUMBER;
    v_mismatches   NUMBER;
BEGIN
    UPDATE enrollments
    SET score = score
    WHERE score IS NOT NULL;

    v_rows_updated := SQL%ROWCOUNT;

    SELECT COUNT(*)
    INTO v_mismatches
    FROM enrollments
    WHERE score IS NOT NULL
      AND NVL(grade, '#') <>
          CASE
              WHEN score >= 90 THEN 'A'
              WHEN score >= 80 THEN 'B'
              WHEN score >= 70 THEN 'C'
              WHEN score >= 60 THEN 'D'
              ELSE 'F'
          END;

    DBMS_OUTPUT.PUT_LINE('G1 rows updated: ' || v_rows_updated);
    DBMS_OUTPUT.PUT_LINE('G1 grade mismatches remaining: ' || v_mismatches);

    IF v_rows_updated = 71 AND v_mismatches = 0 THEN
        DBMS_OUTPUT.PUT_LINE('G1: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G1: FAIL');
    END IF;
END;
/

-- =========================================================
-- G2: Insert student with formatted names and default status
-- Expected: Jane / Doe / jane.doe@email.com / Active
-- =========================================================

DECLARE
    v_student_id NUMBER;
    v_first_name VARCHAR2(50);
    v_last_name  VARCHAR2(50);
    v_email      VARCHAR2(100);
    v_status     VARCHAR2(20);
BEGIN
    v_student_id := student_seq.NEXTVAL;

    INSERT INTO students (
        student_id,
        first_name,
        last_name,
        email
    )
    VALUES (
        v_student_id,
        ' jane ',
        ' DOE',
        'Jane.Doe@Email.com'
    );

    SELECT first_name, last_name, email, status
    INTO v_first_name, v_last_name, v_email, v_status
    FROM students
    WHERE student_id = v_student_id;

    DBMS_OUTPUT.PUT_LINE('G2 Student ID: ' || v_student_id);
    DBMS_OUTPUT.PUT_LINE('First name: ' || v_first_name);
    DBMS_OUTPUT.PUT_LINE('Last name: ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Email: ' || v_email);
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);

    IF v_first_name = 'Jane'
       AND v_last_name = 'Doe'
       AND v_email = 'jane.doe@email.com'
       AND v_status = 'Active'
    THEN
        DBMS_OUTPUT.PUT_LINE('G2: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G2: FAIL');
    END IF;
END;
/

-- =========================================================
-- G3: Reject invalid student email
-- Expected: Error -20101
-- =========================================================

DECLARE
BEGIN
    INSERT INTO students (
        student_id,
        first_name,
        last_name,
        email
    )
    VALUES (
        student_seq.NEXTVAL,
        'Invalid',
        'Email',
        'jane.doe-at-email'
    );

    DBMS_OUTPUT.PUT_LINE('G3: FAIL - Invalid email was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G3: PASS - Invalid email rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G3: FAIL - Unexpected error: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G4: Reject invalid student status
-- Expected: Error -20101
-- =========================================================

DECLARE
BEGIN
    UPDATE students
    SET status = 'Expelled'
    WHERE student_id = 1001;

    DBMS_OUTPUT.PUT_LINE('G4: FAIL - Invalid status was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G4: PASS - Invalid status rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G4: FAIL - Unexpected error: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G5: Insert enrollment with default date and status
-- Expected: Today's date and Active status
-- =========================================================

DECLARE
    v_enrollment_id   NUMBER;
    v_enrollment_date DATE;
    v_status          VARCHAR2(20);
BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        enrollment_seq.NEXTVAL,
        1010,
        103
    )
    RETURNING enrollment_id INTO v_enrollment_id;

    SELECT enrollment_date, status
    INTO v_enrollment_date, v_status
    FROM enrollments
    WHERE enrollment_id = v_enrollment_id;

    DBMS_OUTPUT.PUT_LINE('G5 Enrollment ID: ' || v_enrollment_id);
    DBMS_OUTPUT.PUT_LINE('Enrollment date: ' ||
                         TO_CHAR(v_enrollment_date, 'YYYY-MM-DD'));
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);

    IF TRUNC(v_enrollment_date) = TRUNC(SYSDATE)
       AND v_status = 'Active'
    THEN
        DBMS_OUTPUT.PUT_LINE('G5: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G5: FAIL');
    END IF;
END;
/

-- =========================================================
-- G6: Reject low-GPA student from a 500-level course
-- Expected: Error -20109
-- =========================================================

DECLARE
BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        enrollment_seq.NEXTVAL,
        1016,
        110
    );

    DBMS_OUTPUT.PUT_LINE('G6: FAIL - Low-GPA enrollment was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G6: PASS - Low-GPA enrollment rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G6: FAIL - Unexpected error: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G7: Change student status and cascade active enrollments
-- Expected: Student 1049 becomes Suspended;
--           one active enrollment becomes Dropped
-- =========================================================

DECLARE
    v_dropped NUMBER;
BEGIN
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    SELECT COUNT(*)
    INTO v_dropped
    FROM enrollments
    WHERE student_id = 1049
      AND status = 'Dropped';

    DBMS_OUTPUT.PUT_LINE('G7 dropped enrollments: ' || v_dropped);

    IF v_dropped = 1 THEN
        DBMS_OUTPUT.PUT_LINE('G7: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G7: FAIL');
    END IF;
END;
/

-- =========================================================
-- G8: Reject enrollment by a non-Active student
-- Expected: Error -20102
-- =========================================================

DECLARE
BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        enrollment_seq.NEXTVAL,
        1049,
        105
    );

    DBMS_OUTPUT.PUT_LINE('G8: FAIL - Non-Active student enrolled');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
            DBMS_OUTPUT.PUT_LINE('G8: PASS - Enrollment rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G8: FAIL - Unexpected error: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G9: Set course 115 capacity to its current active count
-- Expected: Update to 3 seats is allowed
-- =========================================================

DECLARE
    v_capacity NUMBER;
BEGIN
    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    SELECT max_students
    INTO v_capacity
    FROM courses
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('G9 course capacity: ' || v_capacity);

    IF v_capacity = 3 THEN
        DBMS_OUTPUT.PUT_LINE('G9: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G9: FAIL');
    END IF;
END;
/

-- =========================================================
-- G10: Reject enrollment when course is full
-- Expected: Error -20103
-- =========================================================

DECLARE
BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        enrollment_seq.NEXTVAL,
        1020,
        115
    );

    DBMS_OUTPUT.PUT_LINE('G10: FAIL - Enrollment exceeded capacity');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_full THEN
            DBMS_OUTPUT.PUT_LINE('G10: PASS - Course capacity enforced');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G10: FAIL - Unexpected error: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G11: Reject capacity below active enrollment count
-- Expected: Error -20107
-- =========================================================

DECLARE
BEGIN
    UPDATE courses
    SET max_students = 2
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('G11: FAIL - Capacity was lowered too far');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G11: PASS - Capacity reduction rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G11: FAIL - Unexpected error: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G12: Round score and derive grade
-- Expected: 87.3 becomes 87.5 and grade B
-- =========================================================

DECLARE
    v_enrollment_id NUMBER;
    v_score         NUMBER;
    v_grade         VARCHAR2(2);
BEGIN
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    UPDATE enrollments
    SET score = 87.3
    WHERE enrollment_id = v_enrollment_id;

    SELECT score, grade
    INTO v_score, v_grade
    FROM enrollments
    WHERE enrollment_id = v_enrollment_id;

    DBMS_OUTPUT.PUT_LINE('G12 stored score: ' || v_score);
    DBMS_OUTPUT.PUT_LINE('G12 stored grade: ' || v_grade);

    IF v_score = 87.5 AND v_grade = 'B' THEN
        DBMS_OUTPUT.PUT_LINE('G12: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G12: FAIL');
    END IF;
END;
/

-- =========================================================
-- G13: Reject score outside the permitted range
-- Expected: Error -20104
-- =========================================================

DECLARE
BEGIN
    UPDATE enrollments
    SET score = 105
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('G13: FAIL - Invalid score accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('G13: PASS - Invalid score rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G13: FAIL - Unexpected error: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G14: Reject a grade change without a score change
-- Expected: Error -20105
-- =========================================================

DECLARE
BEGIN
    UPDATE enrollments
    SET grade = 'A'
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('G14: FAIL - Independent grade change accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
            DBMS_OUTPUT.PUT_LINE('G14: PASS - Independent grade change rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G14: FAIL - Unexpected error: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G15: Reject deletion of a course with enrollments
-- Expected: Error -20106
-- =========================================================

DECLARE
BEGIN
    DELETE FROM courses
    WHERE course_id = 101;

    DBMS_OUTPUT.PUT_LINE('G15: FAIL - Course with enrollments deleted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
            DBMS_OUTPUT.PUT_LINE('G15: PASS - Course deletion rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G15: FAIL - Unexpected error: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G16: Block enrollment changes during maintenance mode
-- Expected: Error -20108
-- =========================================================

DECLARE
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = 75;

        DBMS_OUTPUT.PUT_LINE('G16: FAIL - Delete allowed during maintenance');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16: PASS - Maintenance mode blocked delete');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16: FAIL - Unexpected error: ' || SQLERRM);
            END IF;
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);

EXCEPTION
    WHEN OTHERS THEN
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('G16: FAIL - Unexpected error: ' || SQLERRM);
END;
/

-- =========================================================
-- G17: Verify audit records generated by this test run
-- Expected: I = 1, U = 73, D = 0
-- =========================================================

DECLARE
    v_inserts NUMBER;
    v_updates NUMBER;
    v_deletes NUMBER;
BEGIN
    SELECT
        COUNT(CASE WHEN action = 'I' THEN 1 END),
        COUNT(CASE WHEN action = 'U' THEN 1 END),
        COUNT(CASE WHEN action = 'D' THEN 1 END)
    INTO v_inserts, v_updates, v_deletes
    FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('G17 audit INSERT records: ' || v_inserts);
    DBMS_OUTPUT.PUT_LINE('G17 audit UPDATE records: ' || v_updates);
    DBMS_OUTPUT.PUT_LINE('G17 audit DELETE records: ' || v_deletes);

    IF v_inserts = 1 AND v_updates = 73 AND v_deletes = 0 THEN
        DBMS_OUTPUT.PUT_LINE('G17: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G17: FAIL - Audit counts differ from expected');
    END IF;
END;
/

-- =========================================================
-- Display audit report before rolling back test changes
-- =========================================================

BEGIN
    report_pkg.audit_report;
END;
/

-- =========================================================
-- Roll back all Go-Live test changes
-- =========================================================

ROLLBACK;

-- =========================================================
-- G18: Verify original database state is restored
-- Expected:
-- 75 enrollments, 50 students, course 115 capacity 35,
-- zero audit records and 13 original grade mismatches
-- =========================================================

DECLARE
    v_enrollments      NUMBER;
    v_students         NUMBER;
    v_capacity         NUMBER;
    v_audit            NUMBER;
    v_grade_mismatches NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_enrollments
    FROM enrollments;

    SELECT COUNT(*)
    INTO v_students
    FROM students;

    SELECT max_students
    INTO v_capacity
    FROM courses
    WHERE course_id = 115;

    SELECT COUNT(*)
    INTO v_audit
    FROM enrollment_audit;

    SELECT COUNT(*)
    INTO v_grade_mismatches
    FROM enrollments
    WHERE score IS NOT NULL
      AND NVL(grade, '#') <>
          CASE
              WHEN score >= 90 THEN 'A'
              WHEN score >= 80 THEN 'B'
              WHEN score >= 70 THEN 'C'
              WHEN score >= 60 THEN 'D'
              ELSE 'F'
          END;

    DBMS_OUTPUT.PUT_LINE('G18 enrollment count: ' || v_enrollments);
    DBMS_OUTPUT.PUT_LINE('G18 student count: ' || v_students);
    DBMS_OUTPUT.PUT_LINE('G18 course 115 capacity: ' || v_capacity);
    DBMS_OUTPUT.PUT_LINE('G18 audit record count: ' || v_audit);
    DBMS_OUTPUT.PUT_LINE('G18 original grade mismatches: ' ||
                         v_grade_mismatches);

    IF v_enrollments = 75
       AND v_students = 50
       AND v_capacity = 35
       AND v_audit = 0
       AND v_grade_mismatches = 13
    THEN
        DBMS_OUTPUT.PUT_LINE('G18: PASS - Original state restored');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G18: FAIL - Database state differs from baseline');
    END IF;
END;
/
