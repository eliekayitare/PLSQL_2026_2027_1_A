-- 2.1 trg_students_validate (Rule R1)
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
/*
TRIGGER: trg_students_validate
Table  : STUDENTS
Timing : BEFORE  Level: ROW
Events : INSERT OR UPDATE
Rules  : R1
Author : [Your Name]  ID: [Your ID]
*/
BEGIN
    -- Clean names and email
    IF :NEW.first_name IS NOT NULL THEN
        :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    END IF;

    IF :NEW.last_name IS NOT NULL THEN
        :NEW.last_name := INITCAP(TRIM(:NEW.last_name));
    END IF;

    IF :NEW.email IS NOT NULL THEN
        :NEW.email := LOWER(TRIM(:NEW.email));
    END IF;

    -- Default status to 'Active' if omitted
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Validate email format: must contain '@' and a '.' after '@'
    IF :NEW.email IS NULL
       OR INSTR(:NEW.email, '@') <= 1
       OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@')) = 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Malformed email address "' || :NEW.email || '"'
        );
    END IF;

    -- Validate allowed status values
    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status "' || :NEW.status || '"'
        );
    END IF;
END;
/

-- 2.2 trg_enrollments_before_insert (Rules R2, R3, R11)
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
/*
TRIGGER: trg_enrollments_before_insert
Table  : ENROLLMENTS
Timing : BEFORE  Level: ROW
Events : INSERT
Rules  : R2, R3, R11
Author : [Your Name]  ID: [Your ID]
*/
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- R2: Default enrollment_date and status
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Fetch student status and GPA (FK handles missing student_id)
    BEGIN
        SELECT status, gpa
          INTO v_student_status, v_student_gpa
          FROM students
         WHERE student_id = :NEW.student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN; -- Let FK constraint handle invalid student_id
    END;

    -- R3: Only 'Active' students may be enrolled
    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' has status ' || v_student_status
        );
    END IF;

    -- Fetch course code (FK handles missing course_id)
    BEGIN
        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN; -- Let FK constraint handle invalid course_id
    END;

    -- R11: 500-level courses require GPA >= 3.0
    IF REGEXP_LIKE(TRIM(v_course_code), '^[A-Za-z]+5[0-9]{2}$') THEN
        IF NVL(v_student_gpa, 0) < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Course ' || v_course_code || ' requires GPA >= 3.0 (student GPA: ' || NVL(TO_CHAR(v_student_gpa, '0.00'), 'NULL') || ')'
            );
        END IF;
    END IF;
END;
/

-- 2.3 trg_enrollments_score (Rules R5, R6)
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
/*
TRIGGER: trg_enrollments_score
Table  : ENROLLMENTS
Timing : BEFORE  Level: ROW
Events : INSERT OR UPDATE OF score, grade
Rules  : R5, R6
Author : [Your Name]  ID: [Your ID]
*/
BEGIN
    -- R6: Reject direct grade modification when score was not updated
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        IF NVL(:NEW.grade, 'X') <> NVL(:OLD.grade, 'X') THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Attempted to change grade from ' || NVL(:OLD.grade, 'NULL') || ' to ' || NVL(:NEW.grade, 'NULL')
            );
        END IF;
    END IF;

    -- R5: Validate score range, round to nearest 0.5, and derive grade
    IF :NEW.score IS NULL THEN
        :NEW.grade := NULL;
    ELSE
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score ' || :NEW.score || ' is outside 0..100'
            );
        END IF;

        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    END IF;
END;
/

-- 2.4 trg_courses_protect (Rule R9)
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
/*
TRIGGER: trg_courses_protect
Table  : COURSES
Timing : BEFORE  Level: ROW
Events : DELETE OR UPDATE OF max_students
Rules  : R9
Author : [Your Name]  ID: [Your ID]
*/
DECLARE
    v_total_enrollments  NUMBER;
    v_active_enrollments NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
          INTO v_total_enrollments
          FROM enrollments
         WHERE course_id = :OLD.course_id;

        IF v_total_enrollments > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' still has ' || v_total_enrollments || ' enrollment(s)'
            );
        END IF;

    ELSIF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
          INTO v_active_enrollments
          FROM enrollments
         WHERE course_id = :OLD.course_id
           AND status = 'Active';

        IF :NEW.max_students < v_active_enrollments THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' currently has ' || v_active_enrollments || ' Active enrollments (requested max: ' || :NEW.max_students || ')'
            );
        END IF;
    END IF;
END;
/