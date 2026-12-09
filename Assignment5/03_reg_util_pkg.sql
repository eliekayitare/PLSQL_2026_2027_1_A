-- ===========================================
-- package : reg_util_pkg
-- purpose : grade calculation, score rounding, student name and seat utilities
-- rules   : r3, r5, r6, r7
-- public  : letter_grade, round_score, student_name (overloaded),
--           seats_left (overloaded), student_average, can_enroll
-- author  : David Iyera
-- id      : 28055
-- ===========================================

-- Package specification
CREATE OR REPLACE PACKAGE reg_util_pkg AS
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    -- Overload 1: look up by student_id
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;

    -- Overload 2: format a first+last name pair directly
    FUNCTION student_name(p_first IN VARCHAR2, p_last IN VARCHAR2) RETURN VARCHAR2;

    -- Overload 1: look up by course_id
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;

    -- Overload 2: look up by course_code
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION student_average(p_student_id IN NUMBER) RETURN NUMBER;

    -- Returns 'ok' or the first enrollment rule failure
    FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

-- Package body
CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF    p_score IS NULL              THEN RETURN NULL;
        ELSIF p_score >= reg_constants_pkg.c_grade_a THEN RETURN 'A';
        ELSIF p_score >= reg_constants_pkg.c_grade_b THEN RETURN 'B';
        ELSIF p_score >= reg_constants_pkg.c_grade_c THEN RETURN 'C';
        ELSIF p_score >= reg_constants_pkg.c_grade_d THEN RETURN 'D';
        ELSE                                              RETURN 'F';
        END IF;
    END letter_grade;

    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN RETURN NULL; END IF;
        RETURN ROUND(p_score / reg_constants_pkg.c_rounding_step)
               * reg_constants_pkg.c_rounding_step;
    END round_score;

    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v VARCHAR2(201);
    BEGIN
        SELECT first_name || ' ' || last_name
          INTO v
          FROM students
         WHERE student_id = p_student_id;
        RETURN v;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'Unknown Student';
    END student_name;

    FUNCTION student_name(p_first IN VARCHAR2, p_last IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN TRIM(p_first) || ' ' || TRIM(p_last);
    END student_name;

    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max    NUMBER;
        v_active NUMBER;
    BEGIN
        SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
        SELECT COUNT(*) INTO v_active FROM enrollments
         WHERE course_id = p_course_id AND status = reg_constants_pkg.c_enrollment_active;
        RETURN v_max - v_active;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END seats_left;

    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT course_id INTO v_id FROM courses WHERE course_code = p_course_code;
        RETURN seats_left(v_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END seats_left;

    FUNCTION student_average(p_student_id IN NUMBER) RETURN NUMBER IS
        v_avg NUMBER;
    BEGIN
        SELECT ROUND(AVG(score), 2) INTO v_avg
          FROM enrollments
         WHERE student_id = p_student_id AND score IS NOT NULL;
        RETURN v_avg;
    END student_average;

    FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2 IS
        v_status      students.status%TYPE;
        v_gpa         students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_count       NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa INTO v_status, v_gpa
              FROM students WHERE student_id = p_student_id;
        EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'student not found'; END;

        IF v_status <> reg_constants_pkg.c_student_active THEN
            RETURN 'student not active';
        END IF;

        BEGIN
            SELECT course_code INTO v_course_code
              FROM courses WHERE course_id = p_course_id;
        EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'course not found'; END;

        SELECT COUNT(*) INTO v_count FROM enrollments
         WHERE student_id = p_student_id AND course_id = p_course_id;

        IF v_count > 0 THEN RETURN 'already enrolled'; END IF;

        IF NVL(seats_left(p_course_id), 0) <= 0 THEN RETURN 'course full'; END IF;

        IF SUBSTR(v_course_code, 3, 1) = '5'
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_gpa_500_min THEN
            RETURN 'gpa too low';
        END IF;

        RETURN 'ok';
    END can_enroll;

END reg_util_pkg;
/

-- Smoke test
BEGIN
    DBMS_OUTPUT.PUT_LINE(reg_util_pkg.letter_grade(87.3));
    DBMS_OUTPUT.PUT_LINE(TO_CHAR(reg_util_pkg.round_score(87.3)));
    DBMS_OUTPUT.PUT_LINE(reg_util_pkg.student_name(1001));
    DBMS_OUTPUT.PUT_LINE(TO_CHAR(reg_util_pkg.seats_left(103)));
END;
/
