-- =============================================================================
-- FILE: 06_go_live_test.sql
-- Phase 5.1: Go-Live plain SQL tests (G1 to G18) in a single rolled-back tx
-- Author: Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

VARIABLE g5_enrollment_id NUMBER
VARIABLE g2_student_id    NUMBER
VARIABLE audit_boundary   NUMBER
VARIABLE audit_since      TIMESTAMP

BEGIN
    SELECT NVL(MAX(audit_id), 0) INTO :audit_boundary FROM enrollment_audit;
    SELECT SYSTIMESTAMP INTO :audit_since FROM dual;
END;
/

PROMPT === G1: Normalize all existing scored rows ===
DECLARE
    v_rows       PLS_INTEGER;
    v_mismatches PLS_INTEGER;
BEGIN
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    v_rows := SQL%ROWCOUNT;

    SELECT COUNT(*)
      INTO v_mismatches
      FROM enrollments
     WHERE score IS NOT NULL
       AND NVL(grade, '#') <> CASE
               WHEN score >= 90 THEN 'A'
               WHEN score >= 80 THEN 'B'
               WHEN score >= 70 THEN 'C'
               WHEN score >= 60 THEN 'D'
               ELSE 'F'
           END;

    DBMS_OUTPUT.PUT_LINE('G1 ACTUAL: rows updated=' || v_rows || ', grade mismatches=' || v_mismatches);
END;
/

PROMPT === G2: Student fields normalized and status defaults to Active ===
DECLARE
    v_first  students.first_name%TYPE;
    v_last   students.last_name%TYPE;
    v_email  students.email%TYPE;
    v_status students.status%TYPE;
BEGIN
    SELECT NVL(MAX(student_id), 1000) + 1 INTO :g2_student_id FROM students;

    INSERT INTO students(student_id, first_name, last_name, email)
    VALUES (:g2_student_id, '  jane', 'DOE', 'Jane.Doe@Email.com');

    SELECT first_name, last_name, email, status
      INTO v_first, v_last, v_email, v_status
      FROM students
     WHERE student_id = :g2_student_id;

    DBMS_OUTPUT.PUT_LINE('G2 ACTUAL: ' || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);
END;
/

PROMPT === G3: Invalid e-mail must raise -20101 ===
DECLARE
    v_id NUMBER;
BEGIN
    SELECT NVL(MAX(student_id), 1000) + 1 INTO v_id FROM students;
    BEGIN
        INSERT INTO students(student_id, first_name, last_name, email)
        VALUES (v_id, 'Jane', 'Doe', 'jane.doe-at-email');
        DBMS_OUTPUT.PUT_LINE('G3 FAIL: insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3 FAIL: ' || SQLERRM);
            END IF;
    END;
END;
/

PROMPT === G4: Invalid student status must raise -20101 ===
BEGIN
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4 FAIL: update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4 FAIL: ' || SQLERRM);
            END IF;
    END;
END;
/

PROMPT === G5: Enrollment defaults (today date and Active status) ===
DECLARE
    v_date   enrollments.enrollment_date%TYPE;
    v_status enrollments.status%TYPE;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1 INTO :g5_enrollment_id FROM enrollments;

    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (:g5_enrollment_id, 1010, 103);

    SELECT enrollment_date, status
      INTO v_date, v_status
      FROM enrollments
     WHERE enrollment_id = :g5_enrollment_id;

    DBMS_OUTPUT.PUT_LINE('G5 ACTUAL: id=' || :g5_enrollment_id
                         || ', date=' || TO_CHAR(v_date, 'YYYY-MM-DD')
                         || ', status=' || v_status);
END;
/

PROMPT === G6: 500-level GPA rule must raise -20109 ===
DECLARE
    v_new_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_new_id FROM enrollments;
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_id, 1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6 FAIL: insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6 FAIL: ' || SQLERRM);
            END IF;
    END;
END;
/

PROMPT === G7: Changing student status to Suspended drops active enrollments ===
BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    DBMS_OUTPUT.PUT_LINE('G7 ACTUAL: student rows updated=' || SQL%ROWCOUNT);
END;
/

PROMPT === G8: Inactive/Suspended student enrollment must raise -20102 ===
DECLARE
    v_new_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_new_id FROM enrollments;
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_id, 1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8 FAIL: insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8 FAIL: ' || SQLERRM);
            END IF;
    END;
END;
/

PROMPT === G9: Capacity equal to Active count is allowed ===
BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('G9 ACTUAL: course rows updated=' || SQL%ROWCOUNT);
END;
/

PROMPT === G10: Over-capacity insert must raise -20103 ===
DECLARE
    v_new_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_new_id FROM enrollments;
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_id, 1020, 115);
        DBMS_OUTPUT.PUT_LINE('G10 FAIL: insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLERRM);
            END IF;
    END;
END;
/

PROMPT === G11: Capacity below Active count must raise -20107 ===
BEGIN
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11 FAIL: update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
            END IF;
    END;
END;
/

PROMPT === G12: Score rounds to nearest 0.5 and derives grade ===
DECLARE
    v_score NUMBER;
    v_grade VARCHAR2(2);
BEGIN
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = :g5_enrollment_id;

    SELECT score, grade
      INTO v_score, v_grade
      FROM enrollments
     WHERE enrollment_id = :g5_enrollment_id;

    DBMS_OUTPUT.PUT_LINE('G12 ACTUAL: score=' || v_score || ', grade=' || v_grade);
END;
/

PROMPT === G13: Out-of-range score must raise -20104 ===
BEGIN
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13 FAIL: update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM);
            END IF;
    END;
END;
/

PROMPT === G14: Grade-only update must raise -20105 ===
BEGIN
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14 FAIL: update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM);
            END IF;
    END;
END;
/

PROMPT === G15: Deleting a course in use must raise -20106 ===
BEGIN
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('G15 FAIL: delete succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM);
            END IF;
    END;
END;
/

PROMPT === G16: Maintenance mode blocks enrollment DML with -20108 ===
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);
    BEGIN
        DELETE FROM enrollments WHERE enrollment_id = 75;
        DBMS_OUTPUT.PUT_LINE('G16 FAIL: delete succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
            END IF;
    END;
    trg_support_pkg.set_maintenance_mode(FALSE);
END;
/

PROMPT === G17: Count ENROLLMENT_AUDIT rows by action and run audit_report ===
SELECT action, COUNT(*) AS rows_logged
  FROM enrollment_audit
 WHERE audit_id > :audit_boundary
 GROUP BY action
 ORDER BY action;

BEGIN
    report_pkg.audit_report(:audit_since);
END;
/

PROMPT === G18: ROLLBACK and verify original state ===
ROLLBACK;

SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) AS students_after_rollback FROM students;
SELECT max_students AS course_115_capacity_after_rollback FROM courses WHERE course_id = 115;
SELECT COUNT(*) AS audit_rows_after_rollback
  FROM enrollment_audit
 WHERE audit_id > :audit_boundary;