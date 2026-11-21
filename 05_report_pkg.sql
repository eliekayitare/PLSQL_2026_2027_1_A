-- Name: NZIZA Ian | ID: 29188

-- ============================================
-- PACKAGE : report_pkg
-- Purpose : tuition, student transcript and course report
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Author  : NZIZA Ian | ID: 29188
-- ============================================
CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_student (
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_credits (
        p_credits IN NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript (
        p_student_id IN NUMBER
    );

    PROCEDURE course_report (
        p_department IN VARCHAR2 DEFAULT NULL
    );
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- ============================================
    -- FUNCTION: tuition_for_credits
    -- Purpose : tuition for a number of credits
    -- Params  : p_credits IN
    -- Returns : credits times the rate per credit
    -- Rules   : R10
    -- ============================================
    FUNCTION tuition_for_credits (
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ============================================
    -- FUNCTION: tuition_for_student
    -- Purpose : tuition over the student's Active enrollments
    -- Params  : p_student_id IN
    -- Returns : the tuition, 0 if no Active enrollment
    -- Rules   : R10
    -- ============================================
    FUNCTION tuition_for_student (
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_credits
        FROM enrollments e
        JOIN courses c ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- ============================================
    -- PROCEDURE: student_transcript
    -- Purpose : prints one line per course, then GPA, credits and tuition
    -- Params  : p_student_id IN
    -- Rules   : R6, R7, R10
    -- ============================================
    PROCEDURE student_transcript (
        p_student_id IN NUMBER
    )
    IS
        v_gpa     students.gpa%TYPE;
        v_credits NUMBER := 0;
    BEGIN
        SELECT gpa
        INTO v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT - ' || reg_util_pkg.student_name(p_student_id)
                             || ' (ID ' || p_student_id || ')');

        FOR r IN (SELECT c.course_code,
                         c.course_name,
                         c.credits,
                         e.score,
                         e.status
                  FROM enrollments e
                  JOIN courses c ON c.course_id = e.course_id
                  WHERE e.student_id = p_student_id
                  ORDER BY c.course_code)
        LOOP
            DBMS_OUTPUT.PUT_LINE(r.course_code || ' | ' || r.course_name
                || ' | ' || NVL(r.credits, 0) || ' credits | '
                || CASE WHEN r.score IS NULL THEN 'Not graded' ELSE TO_CHAR(r.score) END
                || ' | ' || NVL(reg_util_pkg.letter_grade(r.score), '-'));

            IF r.status = reg_constants_pkg.c_enrollment_active THEN
                v_credits := v_credits + NVL(r.credits, 0);
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa), 'n/a'));
        DBMS_OUTPUT.PUT_LINE('Total credits (Active): ' || v_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student not found: ' || p_student_id);
    END student_transcript;

    -- ============================================
    -- PROCEDURE: course_report
    -- Purpose : prints seats left and grade distribution per course
    -- Params  : p_department IN (NULL = all departments)
    -- Rules   : R3, R6
    -- ============================================
    PROCEDURE course_report (
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        CURSOR c_courses IS
            SELECT c.course_id,
                   c.course_code,
                   c.course_name,
                   emp.first_name || ' ' || emp.last_name AS instructor
            FROM courses c
            JOIN departments d ON d.department_id = c.department_id
            LEFT JOIN employees emp ON emp.employee_id = c.instructor_id
            WHERE p_department IS NULL
               OR d.department_name = p_department
            ORDER BY c.course_code;

        CURSOR c_scores (p_course_id courses.course_id%TYPE) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id;

        v_course_id    courses.course_id%TYPE;
        v_code         courses.course_code%TYPE;
        v_name         courses.course_name%TYPE;
        v_instructor   VARCHAR2(200);
        v_graded       NUMBER;
        v_ungraded     NUMBER;
        v_total_score  NUMBER;
        v_a            NUMBER;
        v_b            NUMBER;
        v_c            NUMBER;
        v_d            NUMBER;
        v_f            NUMBER;
        v_courses      NUMBER := 0;
        v_dept_graded  NUMBER := 0;
        v_dept_total   NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' || NVL(p_department, 'All departments'));

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course_id, v_code, v_name, v_instructor;
            EXIT WHEN c_courses%NOTFOUND;

            v_graded := 0;
            v_ungraded := 0;
            v_total_score := 0;
            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;

            FOR r IN c_scores(v_course_id) LOOP
                IF r.score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    v_graded := v_graded + 1;
                    v_total_score := v_total_score + r.score;
                    CASE reg_util_pkg.letter_grade(r.score)
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        ELSE v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(v_code || ' - ' || v_name
                || ' | Instructor: ' || NVL(v_instructor, 'n/a')
                || ' | Seats left: ' || reg_util_pkg.seats_left(v_course_id)
                || ' | Graded: ' || v_graded
                || ' | Ungraded: ' || v_ungraded
                || ' | Average: ' || CASE WHEN v_graded = 0 THEN 'n/a' ELSE TO_CHAR(ROUND(v_total_score / v_graded, 2)) END
                || ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c || ' D=' || v_d || ' F=' || v_f);

            v_courses := v_courses + 1;
            v_dept_graded := v_dept_graded + v_graded;
            v_dept_total := v_dept_total + v_total_score;
        END LOOP;
        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE('TOTAL: ' || v_courses || ' courses | Graded: ' || v_dept_graded
            || ' | Average: ' || CASE WHEN v_dept_graded = 0 THEN 'n/a' ELSE TO_CHAR(ROUND(v_dept_total / v_dept_graded, 2)) END);
    END course_report;

END report_pkg;
/

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id) AS student_name,
       report_pkg.tuition_for_student(s.student_id) AS tuition
FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

SET SERVEROUTPUT ON

BEGIN
    report_pkg.student_transcript(1001);
    report_pkg.course_report('Computer Science');
    report_pkg.course_report;
END;
/
