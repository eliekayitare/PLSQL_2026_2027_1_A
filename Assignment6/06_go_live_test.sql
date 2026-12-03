-- ============================================================
-- FILE: 06_go_live_test.sql
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- AUTHOR: Umutoni Hussina
-- STUDENT ID: 28222
-- ============================================================

-- ============================================================
-- PHASE 5: GO-LIVE TEST
-- PURPOSE: Verify that all database triggers enforce rules
--          R1 to R11 using plain SQL statements.
-- ============================================================

SET SERVEROUTPUT ON;

PROMPT ====================================
PROMPT ASSIGNMENT 6 - GO LIVE TEST
PROMPT ====================================
-- =========================================
-- G1: Correct all existing enrollment grades
-- =========================================

DECLARE
    v_rows NUMBER;
BEGIN
    UPDATE enrollments
    SET score = score
    WHERE score IS NOT NULL;

    v_rows := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE('G1 - Rows updated: ' || v_rows);

    IF v_rows = 71 THEN
        DBMS_OUTPUT.PUT_LINE('G1: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G1: CHECK RESULT - Expected 71 rows');
    END IF;
END;
/

-- Check whether any grade mismatches remain
SELECT COUNT(*) AS remaining_grade_mismatches
FROM enrollments
WHERE score IS NOT NULL
  AND grade <> CASE
      WHEN score >= 90 THEN 'A'
      WHEN score >= 80 THEN 'B'
      WHEN score >= 70 THEN 'C'
      WHEN score >= 60 THEN 'D'
      ELSE 'F'
  END;
  
  
  -- ============================================================
-- G2: STUDENT INFORMATION FORMATTING
-- PURPOSE: Check that names and email are automatically
--          cleaned and missing status defaults to Active.
-- RULE: R1
-- ============================================================

DECLARE
    v_student_id NUMBER;
BEGIN
    SELECT NVL(MAX(student_id), 0) + 1
    INTO v_student_id
    FROM students;

    INSERT INTO students (
        student_id,
        first_name,
        last_name,
        email
    )
    VALUES (
        v_student_id,
        '   jane ',
        ' DOE',
        'Jane.Doe@Email.com'
    );

    DBMS_OUTPUT.PUT_LINE('G2: Student inserted successfully.');

    FOR r IN (
        SELECT first_name, last_name, email, status
        FROM students
        WHERE student_id = v_student_id
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('First name: ' || r.first_name);
        DBMS_OUTPUT.PUT_LINE('Last name: ' || r.last_name);
        DBMS_OUTPUT.PUT_LINE('Email: ' || r.email);
        DBMS_OUTPUT.PUT_LINE('Status: ' || r.status);

        IF r.first_name = 'Jane'
           AND r.last_name = 'Doe'
           AND r.email = 'jane.doe@email.com'
           AND r.status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G2: PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2: FAIL');
        END IF;
    END LOOP;

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G2: FAIL - ' || SQLERRM);
END;
/

-- ============================================================
-- G3: INVALID STUDENT EMAIL
-- PURPOSE: Reject a student with an invalid email address.
-- RULE: R1
-- EXPECTED ERROR: c_err_invalid_student
-- ============================================================

DECLARE
    v_student_id NUMBER;
BEGIN
    SELECT NVL(MAX(student_id), 0) + 1
    INTO v_student_id
    FROM students;

    BEGIN
        INSERT INTO students (
            student_id,
            first_name,
            last_name,
            email
        )
        VALUES (
            v_student_id,
            'Jane',
            'Doe',
            'jane.doe-at-email'
        );

        DBMS_OUTPUT.PUT_LINE('G3: FAIL - Invalid email was accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3: PASS - Invalid email rejected.');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/

-- ============================================================
-- G4: INVALID STUDENT STATUS
-- PURPOSE: Reject a status that is not in the allowed list.
-- RULE: R1
-- EXPECTED ERROR: c_err_invalid_student
-- ============================================================

BEGIN
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;

        DBMS_OUTPUT.PUT_LINE('G4: FAIL - Invalid status was accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4: PASS - Invalid status rejected.');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/

-- ============================================================
-- G5: ENROLLMENT DEFAULT VALUES
-- PURPOSE: Check automatic enrollment date and status.
-- RULE: R2
-- ============================================================

DECLARE
    v_enrollment_id NUMBER;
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

    DBMS_OUTPUT.PUT_LINE('G5: Enrollment inserted.');
    DBMS_OUTPUT.PUT_LINE('Enrollment ID: ' || v_enrollment_id);

    FOR r IN (
        SELECT enrollment_date, status
        FROM enrollments
        WHERE enrollment_id = v_enrollment_id
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('Date: ' || TO_CHAR(r.enrollment_date, 'DD-MON-YYYY'));
        DBMS_OUTPUT.PUT_LINE('Status: ' || r.status);

        IF TRUNC(r.enrollment_date) = TRUNC(SYSDATE)
           AND r.status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G5: PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5: FAIL');
        END IF;
    END LOOP;

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G5: FAIL - ' || SQLERRM);
END;
/


-- ============================================================
-- G6: GPA REQUIREMENT FOR 500-LEVEL COURSES
-- PURPOSE: Reject enrollment when GPA is below 3.0.
-- RULE: R11
-- EXPECTED ERROR: c_err_gpa_too_low
-- ============================================================

DECLARE
    v_enrollment_id NUMBER;
BEGIN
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

        DBMS_OUTPUT.PUT_LINE('G6: FAIL - Low GPA was accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6: PASS - Low GPA rejected.');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/

-- ============================================================
-- G8: INACTIVE STUDENT ENROLLMENT
-- PURPOSE: Prevent a suspended student from enrolling.
-- RULE: R3
-- EXPECTED ERROR: c_err_student_not_active
-- ============================================================

DECLARE
    v_enrollment_id NUMBER;
BEGIN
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

        DBMS_OUTPUT.PUT_LINE('G8: FAIL - Suspended student was enrolled.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8: PASS - Suspended student rejected.');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/

-- ============================================================
-- G9: COURSE CAPACITY REDUCTION
-- PURPOSE: Allow capacity to be set to the current number
--          of Active enrollments.
-- RULE: R9
-- ============================================================

BEGIN
    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('G9: PASS - Capacity updated to 3.');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G9: FAIL - ' || SQLERRM);
END;
/

-- ============================================================
-- G10: COURSE CAPACITY PROTECTION
-- PURPOSE: Reject an enrollment that exceeds course capacity.
-- RULE: R4
-- EXPECTED ERROR: c_err_course_full
-- ============================================================

DECLARE
    v_enrollment_id NUMBER;
BEGIN
    BEGIN
        INSERT INTO enrollments (
            enrollment_id, student_id, course_id
        )
        VALUES (
            enrollment_seq.NEXTVAL, 1020, 115
        );

        DBMS_OUTPUT.PUT_LINE('G10: FAIL - Enrollment was accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10: PASS - Full course protected.');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/

-- ============================================================
-- G11: CAPACITY TOO LOW
-- PURPOSE: Prevent capacity from being reduced below the
--          current number of Active enrollments.
-- RULE: R9
-- EXPECTED ERROR: c_err_capacity_too_low
-- ============================================================

BEGIN
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE('G11: FAIL - Capacity reduction accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11: PASS - Capacity reduction rejected.');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/

-- ============================================================
-- G12: SCORE ROUNDING
-- PURPOSE: Check that 87.3 is rounded to 87.5 and grade B.
-- RULE: R5
-- ============================================================

DECLARE
    v_score NUMBER;
    v_grade VARCHAR2(2);
BEGIN
    UPDATE enrollments
    SET score = 87.3
    WHERE enrollment_id = (
        SELECT MAX(enrollment_id)
        FROM enrollments
        WHERE student_id = 1010
          AND course_id = 103
    );

    SELECT score, grade
    INTO v_score, v_grade
    FROM enrollments
    WHERE enrollment_id = (
        SELECT MAX(enrollment_id)
        FROM enrollments
        WHERE student_id = 1010
          AND course_id = 103
    );

    DBMS_OUTPUT.PUT_LINE('G12 - Score: ' || v_score);
    DBMS_OUTPUT.PUT_LINE('G12 - Grade: ' || v_grade);

    IF v_score = 87.5 AND v_grade = 'B' THEN
        DBMS_OUTPUT.PUT_LINE('G12: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G12: FAIL');
    END IF;
END;
/

-- ============================================================
-- G12: SCORE ROUNDING
-- PURPOSE: Check that 87.3 is rounded to 87.5 and grade B.
-- RULE: R5
-- ============================================================

DECLARE
    v_score NUMBER;
    v_grade VARCHAR2(2);
BEGIN
    UPDATE enrollments
    SET score = 87.3
    WHERE enrollment_id = (
        SELECT MAX(enrollment_id)
        FROM enrollments
        WHERE student_id = 1010
          AND course_id = 103
    );

    SELECT score, grade
    INTO v_score, v_grade
    FROM enrollments
    WHERE enrollment_id = (
        SELECT MAX(enrollment_id)
        FROM enrollments
        WHERE student_id = 1010
          AND course_id = 103
    );

    DBMS_OUTPUT.PUT_LINE('G12 - Score: ' || v_score);
    DBMS_OUTPUT.PUT_LINE('G12 - Grade: ' || v_grade);

    IF v_score = 87.5 AND v_grade = 'B' THEN
        DBMS_OUTPUT.PUT_LINE('G12: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G12: FAIL');
    END IF;
END;
/

-- ============================================================
-- G14: GRADE CHANGE PROTECTION
-- PURPOSE: Prevent changing a grade without changing score.
-- RULE: R6
-- EXPECTED ERROR: c_err_grade_change
-- ============================================================

BEGIN
    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('G14: FAIL - Grade-only change accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14: PASS - Grade-only change rejected.');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/

-- ============================================================
-- G15: COURSE DELETION PROTECTION
-- PURPOSE: Prevent deleting a course that has enrollments.
-- RULE: R9
-- EXPECTED ERROR: c_err_course_in_use
-- ============================================================

BEGIN
    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE('G15: FAIL - Course deletion accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15: PASS - Course deletion rejected.');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15: FAIL - ' || SQLERRM);
            END IF;
    END;
END;
/

-- ============================================================
-- G16: MAINTENANCE MODE
-- PURPOSE: Block enrollment changes during maintenance.
-- RULE: R10
-- EXPECTED ERROR: c_err_maintenance_mode
-- ============================================================

BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = 75;

        DBMS_OUTPUT.PUT_LINE('G16: FAIL - Delete was allowed.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16: PASS - Maintenance mode blocked delete.');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16: FAIL - ' || SQLERRM);
            END IF;
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);

EXCEPTION
    WHEN OTHERS THEN
        trg_support_pkg.set_maintenance_mode(FALSE);
        RAISE;
END;
/

-- ============================================================
-- G17: ENROLLMENT AUDIT VERIFICATION
-- PURPOSE: Count INSERT, UPDATE and DELETE audit records.
-- RULE: R7
-- ============================================================

DECLARE
    v_inserts NUMBER := 0;
    v_updates NUMBER := 0;
    v_deletes NUMBER := 0;
BEGIN
    SELECT
        NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
    INTO v_inserts, v_updates, v_deletes
    FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('G17 - INSERTS: ' || v_inserts);
    DBMS_OUTPUT.PUT_LINE('G17 - UPDATES: ' || v_updates);
    DBMS_OUTPUT.PUT_LINE('G17 - DELETES: ' || v_deletes);

    IF v_inserts = 1 AND v_updates = 73 AND v_deletes = 0 THEN
        DBMS_OUTPUT.PUT_LINE('G17: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G17: CHECK COUNTS AGAINST EXPECTED RESULTS.');
    END IF;
END;
/

-- Display the audit report before rollback
BEGIN
    report_pkg.audit_report;
END;
/


-- ============================================================
-- G18: ROLLBACK AND BASELINE VERIFICATION
-- PURPOSE: Restore the database to its original state.
-- ============================================================

ROLLBACK;

PROMPT ====================================
PROMPT G18 - VERIFY ORIGINAL DATA
PROMPT ====================================

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT COUNT(*) AS total_students
FROM students;

SELECT max_students AS course_115_capacity
FROM courses
WHERE course_id = 115;

SELECT COUNT(*) AS remaining_audit_rows
FROM enrollment_audit;
