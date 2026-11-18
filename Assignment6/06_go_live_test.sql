
-- ===========================================
-- PHASE 5.1: GO-LIVE TESTS (G1 - G16)
-- Purpose : Test trigger enforcement using plain SQL
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_g5_enrollment_id NUMBER;
BEGIN


    -- G1: Recalculate existing grades
    DECLARE
        v_rows NUMBER;
    BEGIN
        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_rows := SQL%ROWCOUNT;

        IF v_rows = 71 THEN
            DBMS_OUTPUT.PUT_LINE('G1 PASS: 71 rows updated');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G1 FAIL: Expected 71 rows, got ' || v_rows);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1 FAIL: ' || SQLERRM);
    END;


    -- G2: Insert student with details requiring formatting
    DECLARE
        v_first_name students.first_name%TYPE;
        v_last_name students.last_name%TYPE;
        v_email students.email%TYPE;
        v_status students.status%TYPE;
    BEGIN
        INSERT INTO students (
            student_id, first_name, last_name, email
        )
        VALUES (
            1099, ' jane ', ' DOE', 'Jane.Doe@Email.com'
        );

        SELECT first_name, last_name, email, status
        INTO v_first_name, v_last_name, v_email, v_status
        FROM students
        WHERE student_id = 1099;

        IF v_first_name = 'Jane'
           AND v_last_name = 'Doe'
           AND v_email = 'jane.doe@email.com'
           AND v_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G2 PASS: Student details formatted correctly');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2 FAIL: Incorrect student details');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
    END;


    -- G3: Reject invalid student email
    DECLARE
        v_student_id NUMBER;
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_student_id
        FROM students;

        INSERT INTO students (
            student_id, first_name, last_name, email
        )
        VALUES (
            v_student_id, 'John', 'Doe', 'jane.doe-at-email'
        );

        DBMS_OUTPUT.PUT_LINE('G3 FAIL: Invalid email was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3 PASS: Invalid email rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3 FAIL: ' || SQLERRM);
            END IF;
    END;


    -- G4: Reject invalid student status
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;

        DBMS_OUTPUT.PUT_LINE('G4 FAIL: Invalid status was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4 PASS: Invalid student status rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4 FAIL: ' || SQLERRM);
            END IF;
    END;


    -- G5: Insert enrollment with default date and status
    DECLARE
        v_date DATE;
        v_status VARCHAR2(20);
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_g5_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id, student_id, course_id
        )
        VALUES (
            v_g5_enrollment_id, 1010, 103
        );

        SELECT enrollment_date, status
        INTO v_date, v_status
        FROM enrollments
        WHERE enrollment_id = v_g5_enrollment_id;

        IF TRUNC(v_date) = TRUNC(SYSDATE)
           AND v_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G5 PASS: Default date and Active status applied');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5 FAIL: Incorrect defaults');
        END IF;

        DBMS_OUTPUT.PUT_LINE('G5 Enrollment ID: ' || v_g5_enrollment_id);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLERRM);
    END;


    -- G6: Reject enrollment in a 500-level course for low GPA
    DECLARE
        v_enrollment_id NUMBER;
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id, student_id, course_id
        )
        VALUES (
            v_enrollment_id, 1016, 110
        );

        DBMS_OUTPUT.PUT_LINE('G6 FAIL: Low-GPA enrollment was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6 PASS: Low-GPA enrollment rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6 FAIL: ' || SQLERRM);
            END IF;
    END;


    -- G7: Change student status and drop active enrollment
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

        IF v_dropped = 1 THEN
            DBMS_OUTPUT.PUT_LINE('G7 PASS: One enrollment set to Dropped');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G7 FAIL: Expected 1 Dropped enrollment, found ' || v_dropped);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLERRM);
    END;


    -- G8: Reject enrollment for an inactive student
    DECLARE
        v_enrollment_id NUMBER;
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id, student_id, course_id
        )
        VALUES (
            v_enrollment_id, 1049, 105
        );

        DBMS_OUTPUT.PUT_LINE('G8 FAIL: Inactive student was enrolled');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8 PASS: Inactive student rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8 FAIL: ' || SQLERRM);
            END IF;
    END;


    -- G9: Reduce course capacity to 3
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

        IF v_capacity = 3 THEN
            DBMS_OUTPUT.PUT_LINE('G9 PASS: Capacity changed to 3');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G9 FAIL: Capacity was not changed');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLERRM);
    END;


    -- G10: Reject enrollment when course is full
    DECLARE
        v_enrollment_id NUMBER;
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id, student_id, course_id
        )
        VALUES (
            v_enrollment_id, 1020, 115
        );

        DBMS_OUTPUT.PUT_LINE('G10 FAIL: Full course accepted enrollment');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10 PASS: Full course rejected enrollment');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLERRM);
            END IF;
    END;


    -- G11: Reject capacity below active enrollment count
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE('G11 FAIL: Capacity reduced below active enrollment count');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11 PASS: Capacity reduction rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
            END IF;
    END;


    -- G12: Round score and calculate grade
    DECLARE
        v_score NUMBER;
        v_grade VARCHAR2(2);
    BEGIN
        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_g5_enrollment_id;

        SELECT score, grade
        INTO v_score, v_grade
        FROM enrollments
        WHERE enrollment_id = v_g5_enrollment_id;

        IF v_score = 87.5 AND v_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('G12 PASS: Score 87.5 and grade B');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G12 FAIL: Score=' || v_score || ', Grade=' || v_grade);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
    END;


    -- G13: Reject score above 100
    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('G13 FAIL: Invalid score was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 PASS: Invalid score rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM);
            END IF;
    END;


    -- G14: Reject independent grade change
    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('G14 FAIL: Independent grade change was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14 PASS: Independent grade change rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM);
            END IF;
    END;


    -- G15: Prevent deletion of a course with enrollments
    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE('G15 FAIL: Course with enrollments was deleted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15 PASS: Course deletion rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM);
            END IF;
    END;


    -- G16: Prevent enrollment deletion during maintenance mode
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN
            DELETE FROM enrollments
            WHERE enrollment_id = 75;

            DBMS_OUTPUT.PUT_LINE('G16 FAIL: Delete was allowed during maintenance');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('G16 PASS: Delete rejected during maintenance');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
                END IF;
        END;

        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('G16 Maintenance mode OFF');

    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
    END;

        -- G17: Count audit records generated during this test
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

        DBMS_OUTPUT.PUT_LINE('G17 Audit Summary');
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts);
        DBMS_OUTPUT.PUT_LINE('Updates: ' || v_updates);
        DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_deletes);

        IF v_inserts = 1 AND v_updates = 73 AND v_deletes = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G17 PASS: Audit counts match expected results');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G17 FAIL: Audit counts do not match expected results');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G17 FAIL: ' || SQLERRM);
    END;


END;
/


    -- Display audit report before rollback
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.audit_report(
        TIMESTAMP '2026-11-18 00:00:00'
    );
END;
/

--G18 ROLLBACK
ROLLBACK;

-- VERYFY AFTER ROLLBACK
-- Check students
SELECT COUNT(*) AS total_students
FROM students;

-- Check enrollments
SELECT COUNT(*) AS total_enrollments
FROM enrollments;

-- Check course 115 capacity
SELECT max_students
FROM courses
WHERE course_id = 115;

-- Check audit records
SELECT COUNT(*) AS audit_rows
FROM enrollment_audit;

-- Check temporary student
SELECT COUNT(*) AS temporary_student
FROM students
WHERE student_id = 1099;

-- Check G5 enrollment
SELECT COUNT(*) AS temporary_enrollment
FROM enrollments
WHERE enrollment_id = 76;
