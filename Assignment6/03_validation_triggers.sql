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

