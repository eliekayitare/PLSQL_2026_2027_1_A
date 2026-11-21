-- ===========================================
-- PACKAGE4 : report_pkg
-- Purpose : tuition and registrar reports
-- Public : tuition_for_student, tuition_for_credits
--Author:Gashemeza James  | 20252SEN062
--=============================================

CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

END report_pkg;
/



-- PACKAGE BODY : report_pkg
-- Purpose : implements tuition functions
--author:Gashemeza James | 20252SEN062


CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- =========================================
    -- 1. Calculate tuition from credits
    -- Rule: R10

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0)
               * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- 2. Calculate tuition for one student

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    -- 3. Display student transcript
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(120);
        v_gpa NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER := 0;

        CURSOR c_transcript IS
            SELECT
                c.course_code,
                c.course_name,
                c.credits,
                e.score,
                e.grade
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code;

    BEGIN
        SELECT
            reg_util_pkg.student_name(p_student_id),
            gpa
        INTO
            v_student_name,
            v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('========== STUDENT TRANSCRIPT ==========');
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);

        FOR rec IN c_transcript LOOP

            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || rec.course_code ||
                ' | ' || rec.course_name ||
                ' | Credits: ' || rec.credits ||
                ' | Score: ' ||
                CASE
                    WHEN rec.score IS NULL THEN 'Not graded'
                    ELSE TO_CHAR(rec.score)
                END ||
                ' | Grade: ' || NVL(rec.grade, 'Not graded')
            );

            v_total_credits := v_total_credits + rec.credits;

        END LOOP;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available'));
        DBMS_OUTPUT.PUT_LINE('Total credits: ' || v_total_credits);

        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );

        DBMS_OUTPUT.PUT_LINE('========================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student not found.');

    END student_transcript;

   -- 4. Display course report

    PROCEDURE course_report(
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name
        FROM courses
        WHERE p_department IS NULL
           OR UPPER(department) = UPPER(p_department)
        ORDER BY course_code;

    CURSOR c_enrollments(p_course_id NUMBER) IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_course_id;

    v_course_id   NUMBER;
    v_course_code VARCHAR2(10);
    v_course_name VARCHAR2(100);

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;
    v_ungraded NUMBER;

BEGIN
    DBMS_OUTPUT.PUT_LINE('========== COURSE REPORT ==========');

    OPEN c_courses;

    LOOP
        FETCH c_courses
        INTO v_course_id, v_course_code, v_course_name;

        EXIT WHEN c_courses%NOTFOUND;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;
        v_ungraded := 0;

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code || ' - ' || v_course_name
        );

        DBMS_OUTPUT.PUT_LINE(
            'Seats left: ' || reg_util_pkg.seats_left(v_course_id)
        );

        FOR rec IN c_enrollments(v_course_id) LOOP

            IF rec.score IS NULL THEN
                v_ungraded := v_ungraded + 1;
            ELSE
                CASE reg_util_pkg.letter_grade(rec.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                END CASE;
            END IF;

        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            'A: ' || v_a ||
            ' | B: ' || v_b ||
            ' | C: ' || v_c ||
            ' | D: ' || v_d ||
            ' | F: ' || v_f ||
            ' | Ungraded: ' || v_ungraded
        );

        DBMS_OUTPUT.PUT_LINE('-----------------------------------');

    END LOOP;

    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('===================================');

EXCEPTION
    WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;
        RAISE;
END course_report;

END report_pkg;
/

---comparison

SELECT
    student_id,
    first_name,
    last_name,
    report_pkg.tuition_for_student(student_id) AS tuition
FROM students
WHERE student_id BETWEEN 1001 AND 1010
ORDER BY student_id;