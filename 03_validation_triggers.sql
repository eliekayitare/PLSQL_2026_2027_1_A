

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN

    -- Clean first name
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));

    -- Clean last name
    :NEW.last_name := INITCAP(TRIM(:NEW.last_name));

    -- Clean email
    :NEW.email := LOWER(TRIM(:NEW.email));

    -- Default missing status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Validate email
    IF :NEW.email IS NULL
       OR NOT REGEXP_LIKE(
           :NEW.email,
           '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'
       )
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student email address'
        );
    END IF;

    -- Validate student status
    IF UPPER(TRIM(:NEW.status)) NOT IN ('ACTIVE', 'INACTIVE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status'
        );
    END IF;

    -- Normalize status
    :NEW.status := INITCAP(TRIM(:NEW.status));

END;
/



CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN

    -- R2: Default enrollment date
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    -- R2: Default enrollment status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Retrieve student information
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = :NEW.student_id;

    -- Retrieve course code
    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    -- R3: Student must be Active
    IF UPPER(v_student_status) <> 'ACTIVE' THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID ' || :NEW.student_id || ' is not Active'
        );

    END IF;

    -- R11: GPA requirement for 500-level courses
    IF REGEXP_LIKE(v_course_code, '(^|[^0-9])5[0-9]{2}([^0-9]|$)')
       AND v_student_gpa < 3.0 THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student GPA is ' || v_student_gpa ||
            '; minimum GPA for ' || v_course_code || ' is 3.0'
        );

    END IF;

END;
/