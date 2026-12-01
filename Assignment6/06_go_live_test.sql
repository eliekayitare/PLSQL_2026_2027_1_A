UPDATE enrollments
SET score = score
WHERE score IS NOT NULL;

SELECT COUNT(*) AS grade_mismatches
FROM enrollments e
WHERE e.score IS NOT NULL
  AND e.grade <> CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
      END;
      -- ===========================================
-- G2: Student name and email formatting
-- Expected: Jane / Doe / jane.doe@email.com / Active
-- ===========================================

INSERT INTO students (
    student_id,
    first_name,
    last_name,
    email
)
SELECT
    NVL(MAX(student_id), 0) + 1,
    '  jane ',
    ' DOE',
    'Jane.Doe@Email.com'
FROM students;

SELECT student_id, first_name, last_name, email, status
FROM students
WHERE LOWER(email) = 'jane.doe@email.com';
-- ===========================================
-- G3: Reject invalid student email
-- Expected: -20101 (invalid student)
-- ===========================================

SET SERVEROUTPUT ON;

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
            'Test',
            'Invalid',
            'jane.doe-at-email'
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Invalid email was accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Invalid email rejected');
                DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLCODE || ' ' || SQLERRM);
            END IF;
    END;
END;
/
-- ===========================================
-- G4: Reject invalid student status
-- Expected: -20101 (invalid student)
-- ===========================================

BEGIN
    UPDATE students
    SET status = 'Expelled'
    WHERE student_id = 1001;

    DBMS_OUTPUT.PUT_LINE('FAIL: Invalid status was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Invalid status rejected');
            DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/
-- ===========================================
-- G5: Enrollment default date and status
-- Expected: Today's date and Active status
-- ===========================================

INSERT INTO enrollments (
    enrollment_id,
    student_id,
    course_id
)
SELECT
    NVL(MAX(enrollment_id), 0) + 1,
    1010,
    103
FROM enrollments;

SELECT
    enrollment_id,
    student_id,
    course_id,
    enrollment_date,
    status
FROM enrollments
WHERE student_id = 1010
  AND course_id = 103;
  -- ===========================================
-- G6: Reject low GPA for 500-level course
-- Expected: -20109 (GPA too low)
-- ===========================================

DECLARE
    v_enrollment_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1
    INTO v_enrollment_id
    FROM enrollments;

    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_enrollment_id,
            1016,
            110
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Low GPA enrollment accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Low GPA enrollment rejected');
                DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLCODE || ' ' || SQLERRM);
            END IF;
    END;
END;
/
-- ===========================================
-- G7: Cascade Active enrollments to Dropped
-- Expected: Willow's Active enrollment becomes Dropped
-- ===========================================

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

SELECT
    enrollment_id,
    student_id,
    course_id,
    status
FROM enrollments
WHERE student_id = 1049;
-- ===========================================
-- G8: Reject enrollment for non-Active student
-- Expected: -20102
-- ===========================================

DECLARE
    v_enrollment_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1
    INTO v_enrollment_id
    FROM enrollments;

    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_enrollment_id,
            1049,
            105
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Suspended student was enrolled');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Non-Active student rejected');
                DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLCODE || ' ' || SQLERRM);
            END IF;
    END;
END;
/
-- ===========================================
-- G9: Reduce capacity to current Active count
-- Expected: Allowed when capacity equals 3
-- ===========================================

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;
-- ===========================================
-- G10: Reject enrollment when course is full
-- Expected: -20103; INSERT undone
-- ===========================================

DECLARE
    v_enrollment_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1
    INTO v_enrollment_id
    FROM enrollments;

    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_enrollment_id,
            1020,
            115
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Enrollment was accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Course-full enrollment rejected');
                DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLCODE || ' ' || SQLERRM);
            END IF;
    END;
END;
/
-- ===========================================
-- G11: Reject capacity below current Active count
-- Expected: -20107
-- ===========================================

BEGIN
    UPDATE courses
    SET max_students = 2
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('FAIL: Capacity was reduced below Active count');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Capacity reduction rejected');
            DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/
-- ===========================================
-- G12: Round score and derive grade
-- Expected: Score 87.5, Grade B
-- ===========================================

UPDATE enrollments
SET score = 87.3
WHERE enrollment_id = 262;

SELECT enrollment_id, score, grade
FROM enrollments
WHERE enrollment_id = 262;
-- ===========================================
-- G13: Reject score above 100
-- Expected: -20104
-- ===========================================

BEGIN
    UPDATE enrollments
    SET score = 105
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('FAIL: Invalid score was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Invalid score rejected');
            DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/
-- ===========================================
-- G14: Reject grade change without score change
-- Expected: -20105
-- ===========================================

BEGIN
    UPDATE enrollments
    SET grade = 'A'
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('FAIL: Grade changed without score change');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_without_score THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Grade-only change rejected');
            DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/
-- ===========================================
-- G15: Reject deleting a course with enrollments
-- Expected: -20106
-- ===========================================

BEGIN
    DELETE FROM courses
    WHERE course_id = 101;

    DBMS_OUTPUT.PUT_LINE(
        'FAIL: Course with enrollments was deleted'
    );

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: Course deletion rejected'
            );
            DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'FAIL: ' || SQLCODE || ' ' || SQLERRM
            );
        END IF;
END;
/
-- ===========================================
-- G16: Maintenance mode blocks enrollment DML
-- Expected: -20108
-- ===========================================

-- Turn maintenance mode ON
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('Maintenance mode: ON');
END;
/

-- Attempt to delete enrollment while maintenance is ON
BEGIN
    DELETE FROM enrollments
    WHERE enrollment_id = 75;

    DBMS_OUTPUT.PUT_LINE(
        'FAIL: Enrollment deleted during maintenance'
    );

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: Enrollment DML blocked during maintenance'
            );
            DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'FAIL: ' || SQLCODE || ' ' || SQLERRM
            );
        END IF;
END;
/

-- Turn maintenance mode OFF
BEGIN
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('Maintenance mode: OFF');
END;
/
-- ===========================================
-- G17: Verify enrollment audit records
-- Expected:
-- INSERT = 1
-- UPDATE = 73
-- DELETE = 0
-- ===========================================

PROMPT G17: Enrollment Audit Summary

SELECT action,
       COUNT(*) AS audit_rows
FROM enrollment_audit
GROUP BY action
ORDER BY action;

PROMPT G17: Expected Audit Counts

SELECT 'I' AS action,
       1 AS expected_rows
FROM dual

UNION ALL

SELECT 'U',
       73
FROM dual

UNION ALL

SELECT 'D',
       0
FROM dual;

PROMPT G17: Audit Report

BEGIN
    report_pkg.audit_report;
END;
/

PROMPT ========================================
PROMPT G18: ROLLBACK AND VERIFY BASELINE
PROMPT ========================================

-- Roll back all Go-Live test changes
ROLLBACK;

PROMPT
PROMPT Checking baseline data...

-- Check students count
SELECT COUNT(*) AS total_students
FROM students;

-- Check enrollments count
SELECT COUNT(*) AS total_enrollments
FROM enrollments;

-- Check course 115 capacity
SELECT course_id, max_students
FROM courses
WHERE course_id = 115;

-- Check audit table
SELECT COUNT(*) AS audit_rows
FROM enrollment_audit;

-- Student 1049 should be Active
SELECT student_id, status
FROM students
WHERE student_id = 1049;

-- Enrollment 59 should be Active
SELECT enrollment_id, status
FROM enrollments
WHERE enrollment_id = 59;

-- Student 1051 from G2 should no longer exist
SELECT COUNT(*) AS student_1051_exists
FROM students
WHERE student_id = 1051;

-- Enrollment 262 from G5 should no longer exist
SELECT COUNT(*) AS enrollment_262_exists
FROM enrollments
WHERE enrollment_id = 262;

PROMPT
PROMPT G18 baseline verification completed.
