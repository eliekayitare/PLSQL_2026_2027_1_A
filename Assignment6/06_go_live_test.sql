
-- ============================================================
-- ASSIGNMENT 6 - PHASE 5
-- GO-LIVE TESTS G1 TO G18
-- Student ID: 29820
-- Student: Arnold Gusenga
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- ONE CONTROLLED TRANSACTION
-- Each test has its own inner PL/SQL block.
-- No COMMIT is performed.
-- ============================================================

DECLARE
    v_test_id       NUMBER;
    v_default_id    NUMBER;
    v_gpa_id        NUMBER;
    v_count         NUMBER;
    v_status        VARCHAR2(20);
    v_first_name    VARCHAR2(50);
    v_last_name     VARCHAR2(50);
    v_email         VARCHAR2(100);
    v_score         NUMBER;
    v_grade         VARCHAR2(2);
    v_enrollment_dt DATE;

BEGIN

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('ASSIGNMENT 6 - GO LIVE TESTS');
    DBMS_OUTPUT.PUT_LINE('========================================');


    -- ========================================================
    -- G1: STUDENT NAME AND EMAIL NORMALIZATION
    -- ========================================================

    BEGIN
        UPDATE students
        SET first_name = '  aLICE ',
            last_name = ' jOHNSON ',
            email = 'ALICE.JOHNSON@EXAMPLE.COM'
        WHERE student_id = 1001;

        SELECT first_name, last_name, email
        INTO v_first_name, v_last_name, v_email
        FROM students
        WHERE student_id = 1001;

        IF v_first_name = 'Alice'
           AND v_last_name = 'Johnson'
           AND v_email = 'alice.johnson@example.com'
        THEN
            DBMS_OUTPUT.PUT_LINE('PASS G1: Student details normalized');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL G1: Normalization incorrect');
        END IF;
    END;


    -- ========================================================
    -- G2: INVALID EMAIL REJECTION
    -- Expected: -20101
    -- ========================================================

    BEGIN
        UPDATE students
        SET email = 'invalid-email'
        WHERE student_id = 1001;

        DBMS_OUTPUT.PUT_LINE('FAIL G2: Invalid email was accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS G2: Invalid email rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G2: Unexpected error ' || SQLERRM);
            END IF;
    END;


    -- ========================================================
    -- G3: INVALID STUDENT STATUS REJECTION
    -- Expected: -20101
    -- ========================================================

    BEGIN
        UPDATE students
        SET status = 'Unknown'
        WHERE student_id = 1001;

        DBMS_OUTPUT.PUT_LINE('FAIL G3: Invalid status was accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS G3: Invalid status rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G3: Unexpected error ' || SQLERRM);
            END IF;
    END;


    -- ========================================================
    -- G4: ENROLLMENT DEFAULT VALUES
    -- Expected: Today's date and Active status
    -- ========================================================

    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_default_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_default_id,
            1001,
            115
        );

        SELECT enrollment_date, status
        INTO v_enrollment_dt, v_status
        FROM enrollments
        WHERE enrollment_id = v_default_id;

        IF v_enrollment_dt IS NOT NULL
           AND v_status = 'Active'
        THEN
            DBMS_OUTPUT.PUT_LINE('PASS G4: Enrollment defaults applied');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL G4: Enrollment defaults incorrect');
        END IF;
    END;


    -- ========================================================
    -- G5: INACTIVE STUDENT ENROLLMENT REJECTION
    -- Expected: -20102
    -- ========================================================

    BEGIN
        UPDATE students
        SET status = 'Inactive'
        WHERE student_id = 1010;

        BEGIN
            SELECT NVL(MAX(enrollment_id), 0) + 1
            INTO v_test_id
            FROM enrollments;

            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id
            )
            VALUES (
                v_test_id,
                1010,
                115
            );

            DBMS_OUTPUT.PUT_LINE('FAIL G5: Inactive student enrolled');

        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                    DBMS_OUTPUT.PUT_LINE('PASS G5: Inactive student rejected');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL G5: Unexpected error ' || SQLERRM);
                END IF;
        END;

        -- Restore status within this test transaction
        UPDATE students
        SET status = 'Active'
        WHERE student_id = 1010;

    END;


    -- ========================================================
    -- G6: LOW GPA REJECTION FOR 500-LEVEL COURSE
    -- Expected: -20109
    -- ========================================================

    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_test_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_test_id,
            1010,
            110
        );

        DBMS_OUTPUT.PUT_LINE('FAIL G6: Low GPA was accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS G6: Low GPA rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G6: Unexpected error ' || SQLERRM);
            END IF;
    END;


    -- ========================================================
    -- G7: HIGH GPA ACCEPTANCE FOR 500-LEVEL COURSE
    -- ========================================================

    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_gpa_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_gpa_id,
            1001,
            110
        );

        DBMS_OUTPUT.PUT_LINE('PASS G7: Qualified student enrolled in CS501');
    END;


    -- ========================================================
    -- G8: INVALID SCORE REJECTION
    -- Expected: -20104
    -- ========================================================

    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 76;

        DBMS_OUTPUT.PUT_LINE('FAIL G8: Invalid score was accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('PASS G8: Invalid score rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G8: Unexpected error ' || SQLERRM);
            END IF;
    END;


    -- ========================================================
    -- G9: SCORE ROUNDING AND AUTOMATIC GRADE
    -- 87.3 should become 87.5 and grade B
    -- ========================================================

    BEGIN
        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = 76;

        SELECT score, grade
        INTO v_score, v_grade
        FROM enrollments
        WHERE enrollment_id = 76;

        IF v_score = 87.5 AND v_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('PASS G9: Score rounded and grade derived');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL G9: Score or grade incorrect');
        END IF;
    END;


    -- ========================================================
    -- G10: INDEPENDENT GRADE CHANGE REJECTION
    -- Expected: -20105
    -- ========================================================

    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 76;

        DBMS_OUTPUT.PUT_LINE('FAIL G10: Independent grade change accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('PASS G10: Independent grade change rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G10: Unexpected error ' || SQLERRM);
            END IF;
    END;


    -- ========================================================
    -- G11: COURSE DELETION PROTECTION
    -- Expected: -20106
    -- ========================================================

    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE('FAIL G11: Course with enrollments deleted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('PASS G11: Course deletion rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G11: Unexpected error ' || SQLERRM);
            END IF;
    END;


    -- ========================================================
    -- G12: CAPACITY REDUCTION BELOW ACTIVE ENROLLMENTS
    -- Course 115 has 3 existing + 1 test enrollment.
    -- Setting capacity to 3 must fail.
    -- Expected: -20107
    -- ========================================================

    BEGIN
        UPDATE courses
        SET max_students = 3
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE('FAIL G12: Capacity reduced too far');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS G12: Unsafe capacity reduction rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G12: Unexpected error ' || SQLERRM);
            END IF;
    END;


    -- ========================================================
    -- G13: ENROLLMENT CAPACITY OVERFLOW
    -- Course 103 currently has 9 active enrollments.
    -- Set capacity to 9, then try adding one more.
    -- Expected: -20103
    -- ========================================================

    BEGIN
        UPDATE courses
        SET max_students = 9
        WHERE course_id = 103;

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_test_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_test_id,
            1010,
            103
        );

        DBMS_OUTPUT.PUT_LINE('FAIL G13: Course capacity exceeded');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS G13: Course capacity overflow rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G13: Unexpected error ' || SQLERRM);
            END IF;
    END;


    -- ========================================================
    -- G14: AUDIT INSERT VERIFICATION
    -- ========================================================

    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM enrollment_audit
        WHERE enrollment_id = v_default_id
          AND action = 'I';

        IF v_count > 0 THEN
            DBMS_OUTPUT.PUT_LINE('PASS G14: INSERT audit recorded');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL G14: INSERT audit missing');
        END IF;
    END;


    -- ========================================================
    -- G15: AUDIT UPDATE VERIFICATION
    -- ========================================================

    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM enrollment_audit
        WHERE enrollment_id = 76
          AND action = 'U';

        IF v_count > 0 THEN
            DBMS_OUTPUT.PUT_LINE('PASS G15: UPDATE audit recorded');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL G15: UPDATE audit missing');
        END IF;
    END;


    -- ========================================================
    -- G16: AUDIT DELETE VERIFICATION
    -- ========================================================

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = v_default_id;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollment_audit
        WHERE enrollment_id = v_default_id
          AND action = 'D';

        IF v_count > 0 THEN
            DBMS_OUTPUT.PUT_LINE('PASS G16: DELETE audit recorded');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL G16: DELETE audit missing');
        END IF;
    END;


    -- ========================================================
    -- G17: STUDENT STATUS CASCADE
    -- Student 1049 has active enrollment 134.
    -- ========================================================

    BEGIN
        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;

        SELECT status
        INTO v_status
        FROM enrollments
        WHERE enrollment_id = 134;

        IF v_status = 'Dropped' THEN
            DBMS_OUTPUT.PUT_LINE('PASS G17: Active enrollment dropped automatically');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL G17: Cascade did not work');
        END IF;
    END;


    -- ========================================================
    -- G18: MAINTENANCE MODE
    -- Expected: -20108
    -- ========================================================

    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN
            UPDATE enrollments
            SET status = 'Dropped'
            WHERE enrollment_id = 76;

            DBMS_OUTPUT.PUT_LINE('FAIL G18: Maintenance did not block update');

        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('PASS G18: Maintenance blocked enrollment update');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL G18: Unexpected error ' || SQLERRM);
                END IF;
        END;

        -- Always turn maintenance OFF after the test
        trg_support_pkg.set_maintenance_mode(FALSE);

    END;


    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('ALL 18 TESTS HAVE BEEN EXECUTED');
    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/

-- ============================================================
-- DISPLAY AUDIT REPORT BEFORE ROLLBACK
-- ============================================================

BEGIN
    report_pkg.audit_report;
END;
/

-- ============================================================
-- ROLLBACK ALL TEST DATA CHANGES
-- ============================================================

ROLLBACK;

PROMPT ========================================
PROMPT VERIFYING ROLLBACK
PROMPT ========================================

-- Original enrollment 76 should be restored
SELECT enrollment_id, score, grade, status
FROM enrollments
WHERE enrollment_id = 76;

-- Student 1049 should be Active again
SELECT student_id, status
FROM students
WHERE student_id = 1049;

-- Course 115 should have its original capacity
SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

-- Today's test audit records should be rolled back
SELECT COUNT(*) AS remaining_test_audit_records
FROM enrollment_audit
WHERE changed_at >= TRUNC(SYSTIMESTAMP);
