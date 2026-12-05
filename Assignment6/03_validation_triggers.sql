SET SERVEROUTPUT ON;

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The names and the e-mail are cleaned by assigning to :NEW before the row is stored.
-- A missing status becomes 'Active'. An e-mail without '@' (or without a '.' after the '@')
-- and a status outside the four allowed values are rejected with error -20101.
-- An empty e-mail (NULL) is allowed, because the column itself is optional.
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_student_active;
    END IF;

    IF :NEW.email IS NOT NULL
       AND (INSTR(:NEW.email, '@') = 0
            OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@') + 1) = 0) THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                    'e-mail "' || :NEW.email || '" must contain @ and a . after it');
    END IF;

    IF :NEW.status NOT IN (reg_constants_pkg.c_student_active, 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                    'status "' || :NEW.status || '" is not allowed');
    END IF;
END trg_students_validate;
/


-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- Fills a missing date and status (R2), then reads the student's status and GPA and the course
-- code. Only STUDENTS and COURSES are queried, never ENROLLMENTS itself, so there is no
-- mutating-table problem. Unknown students or courses are left to the foreign keys.
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := TRUNC(SYSDATE);
    END IF;
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_enrollment_active;
    END IF;

    SELECT status, gpa
    INTO   v_status, v_gpa
    FROM   students
    WHERE  student_id = :NEW.student_id;

    SELECT course_code
    INTO   v_code
    FROM   courses
    WHERE  course_id = :NEW.course_id;

    IF NVL(v_status, 'none') <> reg_constants_pkg.c_student_active THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                    'student ' || :NEW.student_id || ' has status ' || v_status);
    END IF;

    IF SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1) = reg_constants_pkg.c_advanced_level
       AND v_gpa < reg_constants_pkg.c_min_gpa_500 THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    v_code || ' needs a GPA of at least ' || reg_constants_pkg.c_min_gpa_500
                                    || ' but student ' || :NEW.student_id || ' has ' || v_gpa);
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL;  -- unknown student or course: the foreign key reports it
END trg_enrollments_before_insert;
/