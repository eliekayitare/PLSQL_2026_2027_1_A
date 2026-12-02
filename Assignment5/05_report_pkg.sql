-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0 - Packages
-- Phase 4: report_pkg - Reports and Tuition (15 pts)
-- Script : 05_report_pkg.sql
-- Run as : HUSSINA (XEPDB1)
-- Author : Umutoni Hussina | ID: 28222
-- ============================================================

-- PACKAGE SPECIFICATION
-- Public: tuition_for_student, tuition_for_credits,
-- student_transcript, course_report.
-- Tuition functions are read-only and SQL-callable.

CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

-- PACKAGE BODY
CREATE OR REPLACE PACKAGE BODY report_pkg AS

-- FUNCTION: tuition_for_credits
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) *
               reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

-- FUNCTION: tuition_for_student
-- Calls tuition_for_credits so the rate calculation is centralized.
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_credits
        FROM enrollments e
        JOIN courses c ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND UPPER(e.status) = UPPER(reg_constants_pkg.c_active_status);

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

-- PROCEDURE: student_transcript
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_name VARCHAR2(120);
        v_gpa NUMBER;
        v_total_credits NUMBER := 0;
        v_found NUMBER := 0;
    BEGIN
        SELECT TRIM(first_name || ' ' || last_name), gpa
        INTO v_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('==============================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_name || ' (ID: ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('==============================================');

        FOR r IN (
            SELECT c.course_code, c.course_name, c.credits,
                   e.score, e.grade, e.status
            FROM enrollments e
            JOIN courses c ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        ) LOOP
            v_found := v_found + 1;

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' || r.course_name ||
                ' | Credits: ' || r.credits ||
                ' | Score: ' || NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' || NVL(r.grade, 'Not graded') ||
                ' | Status: ' || r.status
            );

            IF UPPER(r.status) = UPPER(reg_constants_pkg.c_active_status) THEN
                v_total_credits := v_total_credits + NVL(r.credits, 0);
            END IF;
        END LOOP;

        IF v_found = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments found.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa, '0.00'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total Active Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition: ' ||
            reg_util_pkg.format_rwf(tuition_for_credits(v_total_credits)));
        DBMS_OUTPUT.PUT_LINE('==============================================');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found.');
    END student_transcript;

-- PROCEDURE: course_report
-- Displays seats remaining and grade distribution for each course.
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, credits, department
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY course_code;

        CURSOR c_enrollments(p_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_id;

        v_course c_courses%ROWTYPE;
        v_seats NUMBER;
        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;
        v_ungraded NUMBER;
        v_grade VARCHAR2(1);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('==============================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' ||
            NVL(p_department, 'ALL DEPARTMENTS'));
        DBMS_OUTPUT.PUT_LINE('==============================================');

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0; v_b := 0; v_c := 0;
            v_d := 0; v_f := 0; v_ungraded := 0;
            v_seats := reg_util_pkg.seats_left(v_course.course_id);

            OPEN c_enrollments(v_course.course_id);
            LOOP
                DECLARE
                    v_score NUMBER;
                BEGIN
                    FETCH c_enrollments INTO v_score;
                    EXIT WHEN c_enrollments%NOTFOUND;

                    IF v_score IS NULL THEN
                        v_ungraded := v_ungraded + 1;
                    ELSE
                        v_grade := reg_util_pkg.letter_grade(v_score);
                        CASE v_grade
                            WHEN 'A' THEN v_a := v_a + 1;
                            WHEN 'B' THEN v_b := v_b + 1;
                            WHEN 'C' THEN v_c := v_c + 1;
                            WHEN 'D' THEN v_d := v_d + 1;
                            WHEN 'F' THEN v_f := v_f + 1;
                        END CASE;
                    END IF;
                END;
            END LOOP;
            CLOSE c_enrollments;

            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' - ' || v_course.course_name ||
                ' | Credits: ' || v_course.credits ||
                ' | Seats left: ' || NVL(TO_CHAR(v_seats), 'N/A')
            );
            DBMS_OUTPUT.PUT_LINE(
                'Grades: A=' || v_a || ', B=' || v_b ||
                ', C=' || v_c || ', D=' || v_d ||
                ', F=' || v_f || ', Ungraded=' || v_ungraded
            );
        END LOOP;
        CLOSE c_courses;

    EXCEPTION
        WHEN OTHERS THEN
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;
            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;
            RAISE;
    END course_report;

END report_pkg;
/

-- ============================================================
-- TESTS
-- ============================================================
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;

-- Tuition comparison for students 1001 through 1010.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       report_pkg.tuition_for_student(s.student_id) AS tuition_rwf
FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

-- Transcript example.
BEGIN
    report_pkg.student_transcript(1010);
END;
/

BEGIN
    report_pkg.course_report('Computer Science');
END;
/
