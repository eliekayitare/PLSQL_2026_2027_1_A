-- ===========================================
-- SCRIPT  : Go-Live Integration Tests
-- Purpose : Execute and verify Go-Live tests (G1–G18)
-- Author  : Alaa Balhusn | ID: 28530
-- Part    : 5
-- ===========================================
--G1 — Recalculate grades
SET SERVEROUTPUT ON;

BEGIN
    UPDATE enrollments
    SET score = score
    WHERE score IS NOT NULL;

    DBMS_OUTPUT.PUT_LINE('G1 - Rows updated: ' || SQL%ROWCOUNT);
END;
/
SELECT
    e.enrollment_id,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END AS expected_grade
FROM enrollments e
WHERE e.score IS NOT NULL
  AND e.grade <> CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
      END;
--G2 — Student formatting and default status
SAVEPOINT g2_test;

INSERT INTO students (
    student_id,
    first_name,
    last_name,
    email
)
VALUES (
    9001,
    '  jane ',
    ' DOE',
    'Jane.Doe@Email.com'
);

SELECT
    student_id,
    first_name,
    last_name,
    email,
    status
FROM students
WHERE student_id = 9001;
--G3 — Invalid student email
SAVEPOINT g3_test;

BEGIN
    INSERT INTO students (
        student_id,
        first_name,
        last_name,
        email
    )
    VALUES (
        9002,
        'John',
        'Smith',
        'jane.doe-at-email'
    );

    DBMS_OUTPUT.PUT_LINE('FAIL: Invalid email was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Invalid email rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
        END IF;
END;
/
--G4 — Invalid student status
SAVEPOINT g4_test;

BEGIN
    UPDATE students
    SET status = 'Expelled'
    WHERE student_id = 1001;

    DBMS_OUTPUT.PUT_LINE('FAIL: Invalid status was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Invalid status rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
        END IF;
END;
/
--G5 — Enrollment defaults
SAVEPOINT g5_test;

INSERT INTO enrollments (
    enrollment_id,
    student_id,
    course_id
)
VALUES (
    (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
    1010,
    103
);

SELECT
    enrollment_id,
    student_id,
    course_id,
    enrollment_date,
    status
FROM enrollments
WHERE student_id = 1010
  AND course_id = 103
ORDER BY enrollment_id DESC
FETCH FIRST 1 ROW ONLY;
--G6 — GPA requirement for 500-level courses
SAVEPOINT g6_test;

BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
        1016,
        110
    );

    DBMS_OUTPUT.PUT_LINE('FAIL: Enrollment was allowed');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
            DBMS_OUTPUT.PUT_LINE('PASS: GPA requirement enforced');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
        END IF;
END;
/
--G7 — Student status cascade
SAVEPOINT g7_test;

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

SELECT
    enrollment_id,
    student_id,
    status
FROM enrollments
WHERE student_id = 1049;
--G8 — Inactive student enrollment
SAVEPOINT g8_test;

BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
        1049,
        105
    );

    DBMS_OUTPUT.PUT_LINE('FAIL: Suspended student was enrolled');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Non-active student rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
        END IF;
END;
/
--G9 — Reduce course capacity to current enrollment count
UPDATE courses
SET max_students = 3
WHERE course_id = 115;
SAVEPOINT g9_test;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;
--G10 — Course capacity exceeded
SAVEPOINT g10_test;

BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
        1020,
        115
    );

    DBMS_OUTPUT.PUT_LINE('FAIL: Enrollment exceeded course capacity');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_full THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Course capacity enforced');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
        END IF;
END;
/
--G11 — Capacity cannot be reduced below active enrollments
SAVEPOINT g11_test;

BEGIN
    UPDATE courses
    SET max_students = 2
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('FAIL: Capacity reduction was allowed');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Capacity reduction rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
        END IF;
END;
/
--G12 — Score rounding and automatic grade
SAVEPOINT g12_test;

UPDATE enrollments
SET score = 87.3
WHERE enrollment_id = 77;

SELECT enrollment_id, score, grade
FROM enrollments
WHERE enrollment_id = 77;
--G13 — Reject invalid score
SAVEPOINT g13_test;

BEGIN
    UPDATE enrollments
    SET score = 105
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('FAIL: Invalid score was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Invalid score rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
        END IF;
END;
/
--G14 — Grade cannot be changed independently
SAVEPOINT g14_test;

BEGIN
    UPDATE enrollments
    SET grade = 'A'
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('FAIL: Independent grade change was allowed');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Independent grade change rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
        END IF;
END;
/
--G15 — Prevent deleting a course with enrollments
SAVEPOINT g15_test;

BEGIN
    DELETE FROM courses
    WHERE course_id = 101;

    DBMS_OUTPUT.PUT_LINE('FAIL: Course deletion was allowed');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Course deletion rejected');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
        END IF;
END;
/
--G16 — Maintenance mode
SET SERVEROUTPUT ON;

SAVEPOINT g16_test;

BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = 75;

        DBMS_OUTPUT.PUT_LINE('FAIL: DELETE was allowed');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('PASS: DELETE blocked by maintenance mode');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
            END IF;
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);

EXCEPTION
    WHEN OTHERS THEN
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('TEST ERROR: ' || SQLERRM);
END;
/
--G17 — Count audit records by action
SELECT
    action,
    COUNT(*) AS total
FROM enrollment_audit
WHERE changed_at >= TIMESTAMP '2026-12-03 01:36:35'
GROUP BY action
ORDER BY action;
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.audit_report(
        TIMESTAMP '2026-12-03 01:36:35'
    );
END;
/
--G18 — Final rollback
ROLLBACK;
--A)
SELECT COUNT(*) AS total_enrollments
FROM enrollments;
--B)
SELECT COUNT(*) AS total_students
FROM students;
--C)
SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;
--D)
SELECT COUNT(*) AS total_audit_records
FROM enrollment_audit;
COMMIT;