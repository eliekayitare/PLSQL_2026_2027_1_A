SET SERVEROUTPUT ON;

UPDATE enrollments
SET score = score
WHERE score IS NOT NULL;

SELECT COUNT(*) AS grade_mismatches
FROM enrollments
WHERE grade <>
      CASE
          WHEN score >= 90 THEN 'A'
          WHEN score >= 80 THEN 'B'
          WHEN score >= 70 THEN 'C'
          WHEN score >= 60 THEN 'D'
          ELSE 'F'
      END;

ROLLBACK;
SELECT student_id
FROM students
WHERE student_id = 1050;
INSERT INTO students (
    student_id,
    first_name,
    last_name,
    email
)
VALUES (
    1051,
    '  jane ',
    ' DOE',
    'Jane.Doe@Email.com'
);

SELECT student_id, first_name, last_name, email, status
FROM students
WHERE student_id = 1051;

ROLLBACK;
BEGIN
    INSERT INTO students (
        student_id, first_name, last_name, email
    )
    VALUES (
        1051, 'Test', 'Student', 'invalidemail.com'
    );

    DBMS_OUTPUT.PUT_LINE('FAIL: Invalid email was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20101 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Invalid email rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || SQLERRM);
        END IF;
END;
/
BEGIN
    UPDATE students
    SET status = 'Expelled'
    WHERE student_id = 1001;

    DBMS_OUTPUT.PUT_LINE('FAIL: Invalid status was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20101 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Invalid status rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || SQLERRM);
        END IF;
END;
/
SELECT enrollment_id, student_id, course_id, status
FROM enrollments
WHERE student_id = 1010
  AND course_id = 103;
  SELECT student_id, gpa, status
FROM students
WHERE student_id = 1016;

SELECT course_id, course_code
FROM courses
WHERE course_id = 110;
SELECT student_id, first_name, last_name, status
FROM students
WHERE student_id = 1049;

SELECT enrollment_id, course_id, status
FROM enrollments
WHERE student_id = 1049;
SAVEPOINT before_g8;

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

BEGIN
    INSERT INTO enrollments (
        enrollment_id, student_id, course_id
    )
    VALUES (
        9997, 1049, 105
    );

    DBMS_OUTPUT.PUT_LINE('FAIL: Suspended student was enrolled.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20102 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Suspended student rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || SQLERRM);
        END IF;
END;
/

ROLLBACK TO before_g8;
SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

SELECT COUNT(*) AS active_enrollments
FROM enrollments
WHERE course_id = 115
  AND status = 'Active';
  SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;
SAVEPOINT before_g9;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

SELECT course_id, max_students
FROM courses
WHERE course_id = 115;

ROLLBACK TO before_g9;
SELECT student_id, status
FROM students
WHERE student_id = 1020;

SELECT enrollment_id
FROM enrollments
WHERE student_id = 1020
  AND course_id = 115;
  SELECT student_id, status
FROM students
WHERE student_id = 1020;

SELECT enrollment_id
FROM enrollments
WHERE student_id = 1020
  AND course_id = 115;
  SET SERVEROUTPUT ON;

SAVEPOINT before_g10;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

BEGIN
    INSERT INTO enrollments (
        enrollment_id, student_id, course_id
    )
    VALUES (
        9996, 1020, 115
    );

    DBMS_OUTPUT.PUT_LINE('FAIL: Full course accepted enrollment.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20103 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Full course rejected enrollment.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || SQLERRM);
        END IF;
END;
/

ROLLBACK TO before_g10;
SET SERVEROUTPUT ON;

BEGIN
    UPDATE courses
    SET max_students = 2
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('FAIL: Capacity was reduced below active enrollments.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20107 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Capacity reduction rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || SQLERRM);
        END IF;
END;
/
SELECT enrollment_id, score, grade
FROM enrollments
WHERE enrollment_id = 5;
SAVEPOINT before_g12;

UPDATE enrollments
SET score = 87.3
WHERE enrollment_id = 5;

SELECT enrollment_id, score, grade
FROM enrollments
WHERE enrollment_id = 5;

ROLLBACK TO before_g12;
SET SERVEROUTPUT ON;

BEGIN
    UPDATE enrollments
    SET score = 105
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('FAIL: Invalid score was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20104 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Invalid score rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || SQLERRM);
        END IF;
END;
/
SET SERVEROUTPUT ON;

BEGIN
    UPDATE enrollments
    SET grade = 'A'
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('FAIL: Grade-only change was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20105 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Grade-only change rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || SQLERRM);
        END IF;
END;
/
SET SERVEROUTPUT ON;

BEGIN
    DELETE FROM courses
    WHERE course_id = 101;

    DBMS_OUTPUT.PUT_LINE('FAIL: Course with enrollments was deleted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20106 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Course deletion rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || SQLERRM);
        END IF;
END;
/
SET SERVEROUTPUT ON;

BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = 75;

        DBMS_OUTPUT.PUT_LINE('FAIL: Delete was allowed.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20108 THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Maintenance mode blocked delete.');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || SQLERRM);
            END IF;
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);
END;
/
SELECT action, COUNT(*) AS total
FROM enrollment_audit
GROUP BY action
ORDER BY action;
SAVEPOINT before_g17;

UPDATE enrollments
SET score = score
WHERE score IS NOT NULL;

INSERT INTO enrollments (
    enrollment_id, student_id, course_id
)
VALUES (
    9999, 1010, 103
);

SELECT action, COUNT(*) AS total
FROM enrollment_audit
GROUP BY action
ORDER BY action;
ROLLBACK TO before_g17;

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT COUNT(*) AS total_students
FROM students;

SELECT max_students
FROM courses
WHERE course_id = 115;

SELECT COUNT(*) AS remaining_audit_rows
FROM enrollment_audit;
SELECT
    (SELECT COUNT(*) FROM enrollments) AS total_enrollments,
    (SELECT COUNT(*) FROM students) AS total_students,
    (SELECT max_students FROM courses WHERE course_id = 115) AS course_115_capacity,
    (SELECT COUNT(*) FROM enrollment_audit) AS remaining_audit_rows
FROM dual;