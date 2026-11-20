
-- ==========================================
-- ASSIGNMENT 5: PHASE 4
-- PACKAGE: report_pkg
-- Student: MUTWARE Shammah
-- ID: 20253SEN015
-- ==========================================

-- 1. PACKAGE SPECIFICATION
CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_student(
        p_student_id NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

END report_pkg;
/

-- 2. PACKAGE BODY
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- Calculate tuition from the number of credits.
    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- Calculate tuition for a student's Active enrollments.
    FUNCTION tuition_for_student(
        p_student_id NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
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


    -- Display a student's academic transcript.
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(200);
        v_gpa NUMBER;
    BEGIN
        SELECT first_name || ' ' || last_name, gpa
        INTO v_student_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('GPA: ' || v_gpa);
        DBMS_OUTPUT.PUT_LINE('================================');

        FOR rec IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade,
                   e.status
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
              AND e.status = reg_constants_pkg.c_enrollment_active
            ORDER BY c.course_code
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                rec.course_code || ' | ' ||
                rec.course_name || ' | Credits: ' ||
                rec.credits || ' | Score: ' ||
                NVL(TO_CHAR(rec.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(rec.grade, 'N/A')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            'Total Tuition: RWF ' ||
            TO_CHAR(tuition_for_student(p_student_id), 'FM999,999,999')
        );

        DBMS_OUTPUT.PUT_LINE('================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student not found: ' || p_student_id);
    END student_transcript;

END report_pkg;
/

-- 3. TEST TUITION FUNCTIONS
SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Tuition for 3 credits: ' ||
        report_pkg.tuition_for_credits(3)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Tuition for student 1021: ' ||
        report_pkg.tuition_for_student(1021)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Tuition for student 1023: ' ||
        report_pkg.tuition_for_student(1023)
    );
END;
/

-- 4. TEST STUDENT TRANSCRIPT
BEGIN
    report_pkg.student_transcript(1021);
END;
/

-- Course report using an explicit outer cursor
-- and a parameterized inner cursor.

PROCEDURE course_report(
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, department
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department
        ORDER BY course_id;

    v_course c_courses%ROWTYPE;

    CURSOR c_enrollments(cp_course_id NUMBER) IS
        SELECT score
        FROM enrollments
        WHERE course_id = cp_course_id;

    v_grade VARCHAR2(2);
    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;
    v_ungraded NUMBER;

BEGIN
    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;
        v_ungraded := 0;

        DBMS_OUTPUT.PUT_LINE('--------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );

        DBMS_OUTPUT.PUT_LINE(
            'Seats Left: ' ||
            reg_util_pkg.seats_left(v_course.course_id)
        );

        FOR rec IN c_enrollments(v_course.course_id)
        LOOP
            IF rec.score IS NULL THEN
                v_ungraded := v_ungraded + 1;
            ELSE
                v_grade := reg_util_pkg.letter_grade(rec.score);

                CASE v_grade
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    ELSE v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('A: ' || v_a);
        DBMS_OUTPUT.PUT_LINE('B: ' || v_b);
        DBMS_OUTPUT.PUT_LINE('C: ' || v_c);
        DBMS_OUTPUT.PUT_LINE('D: ' || v_d);
        DBMS_OUTPUT.PUT_LINE('F: ' || v_f);
        DBMS_OUTPUT.PUT_LINE('Ungraded: ' || v_ungraded);

    END LOOP;

    CLOSE c_courses;
END course_report;
-- test for course report using the course of computer science department
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.course_report('Computer Science');
END;
/