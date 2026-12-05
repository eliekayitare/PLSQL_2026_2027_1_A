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


-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- UPDATING('GRADE') without UPDATING('SCORE') means someone tries to change the grade on its
-- own (R6). A score outside the range is rejected; otherwise the score is rounded and the
-- grade is always derived from it, so the stored grade can never disagree with the score.
-- FOLLOWS makes this trigger run after trg_enrollments_before_insert on an INSERT, so the
-- order of the two BEFORE row triggers is fixed instead of left to Oracle.
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                    'enrollment ' || :OLD.enrollment_id || ': change the score and the grade follows');
    END IF;

    IF :NEW.score IS NOT NULL
       AND (:NEW.score < reg_constants_pkg.c_min_score
            OR :NEW.score > reg_constants_pkg.c_max_score) THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                    'score ' || :NEW.score || ' is outside '
                                    || reg_constants_pkg.c_min_score || '-' || reg_constants_pkg.c_max_score);
    END IF;

    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END trg_enrollments_score;
/

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- DELETING and UPDATING tell the two events apart. Deleting a course that has any enrollment
-- gives a clear -20106 instead of the foreign-key error ORA-02292. A new max_students lower
-- than the current Active enrollments gives -20107. ENROLLMENTS is another table, so reading
-- it from this row trigger is safe.
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_total  NUMBER;
    v_active NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
        INTO   v_total
        FROM   enrollments
        WHERE  course_id = :OLD.course_id;

        IF v_total > 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                        :OLD.course_code || ' still has ' || v_total || ' enrollment(s)');
        END IF;

    ELSIF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
        INTO   v_active
        FROM   enrollments
        WHERE  course_id = :OLD.course_id
        AND    status = reg_constants_pkg.c_enrollment_active;

        IF :NEW.max_students < v_active THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                        :OLD.course_code || ' has ' || v_active || ' Active enrollments, new limit is '
                                        || :NEW.max_students);
        END IF;
    END IF;
END trg_courses_protect;
/

-- ===========================================
-- SMOKE TEST (Phase 2): quick check of the four triggers, ends with ROLLBACK
-- ===========================================
DECLARE
    v_first  students.first_name%TYPE;
    v_last   students.last_name%TYPE;
    v_email  students.email%TYPE;
    v_status students.status%TYPE;
    v_score  enrollments.score%TYPE;
    v_grade  enrollments.grade%TYPE;
BEGIN
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (student_seq.NEXTVAL, ' jane ', ' DOE', 'Jane.Doe@Email.com');
    SELECT first_name, last_name, email, status
    INTO   v_first, v_last, v_email, v_status
    FROM   students
    WHERE  email = 'jane.doe@email.com';
    DBMS_OUTPUT.PUT_LINE('student stored as: ' || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);

    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = 16;
    SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = 16;
    DBMS_OUTPUT.PUT_LINE('enrollment 16 now: score ' || v_score || ', grade ' || v_grade);

    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('grade only   : ' || SQLERRM);
    END;

    BEGIN
        DELETE FROM courses WHERE course_id = 101;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('delete course : ' || SQLERRM);
    END;

    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1016, 110);
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('low GPA      : ' || SQLERRM);
    END;

    ROLLBACK;
END;
/
