
-- =========================================================
-- Assignment 4: AUCA Registrar Module
-- File: 04_batch_and_reports.sql
-- Phase 3: Batch Processing and Reports with Cursors
-- =========================================================


-- =========================================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculates GPA for all Active students who
--           have at least the required number of graded courses.
-- Params  : p_min_graded IN NUMBER DEFAULT 1,
--           p_changed OUT NUMBER,
--           p_unchanged OUT NUMBER
-- Rules   : R7, R8, R9
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR student_rec IN (
        SELECT s.student_id
        FROM students s
        JOIN enrollments e
            ON s.student_id = e.student_id
        WHERE s.status = 'Active'
          AND e.score IS NOT NULL
        GROUP BY s.student_id
        HAVING COUNT(e.score) >= NVL(p_min_graded, 1)
    )
    LOOP
        pr_recalculate_gpa(
            student_rec.student_id,
            v_old_gpa,
            v_new_gpa
        );

        IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- =========================================================
-- PROCEDURE: pr_course_report
-- Purpose : Displays course information, instructor,
--           seats left, graded count, average score
--           and grade distribution.
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
--           NULL means all departments.
-- Rules   : R3, R6, R9
-- =========================================================

-- =========================================================
-- PROCEDURE: pr_course_report
-- Purpose : Displays course information, instructor,
--           seats left, graded count, average score
--           and grade distribution.
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
--           NULL means all departments.
-- Rules   : R3, R6, R9
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Explicit outer cursor over courses.
    CURSOR c_courses IS
        SELECT c.course_id,
               c.course_code,
               c.course_name,
               c.department,
               c.instructor
        FROM courses c
        WHERE p_department IS NULL
           OR UPPER(c.department) = UPPER(p_department)
        ORDER BY c.course_code;

    -- Parameterized inner cursor over enrollments.
    CURSOR c_enrollments (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = 'Active';

    v_course_id courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_department_name courses.department%TYPE;
    v_instructor_name courses.instructor%TYPE;

    v_seats_left NUMBER;
    v_graded NUMBER;
    v_course_score NUMBER;
    v_average NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    v_total_courses NUMBER := 0;
    v_total_graded NUMBER := 0;
    v_department_score NUMBER := 0;
    v_total_a NUMBER := 0;
    v_total_b NUMBER := 0;
    v_total_c NUMBER := 0;
    v_total_d NUMBER := 0;
    v_total_f NUMBER := 0;

    v_department_average NUMBER;

BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('AUCA COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || NVL(p_department, 'ALL DEPARTMENTS')
    );
    DBMS_OUTPUT.PUT_LINE('========================================');

    OPEN c_courses;

    LOOP
        FETCH c_courses INTO
            v_course_id,
            v_course_code,
            v_course_name,
            v_department_name,
            v_instructor_name;

        EXIT WHEN c_courses%NOTFOUND;

        v_total_courses := v_total_courses + 1;

        v_graded := 0;
        v_course_score := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        v_seats_left := fn_seats_left(v_course_id);

        FOR enrollment_rec IN c_enrollments(v_course_id)
        LOOP
            IF enrollment_rec.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_course_score :=
                    v_course_score + enrollment_rec.score;

                CASE
                    WHEN enrollment_rec.score >= 90 THEN
                        v_a := v_a + 1;
                    WHEN enrollment_rec.score >= 80 THEN
                        v_b := v_b + 1;
                    WHEN enrollment_rec.score >= 70 THEN
                        v_c := v_c + 1;
                    WHEN enrollment_rec.score >= 60 THEN
                        v_d := v_d + 1;
                    ELSE
                        v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;

        IF v_graded > 0 THEN
            v_average := ROUND(v_course_score / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code || ' - ' || v_course_name
        );
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(v_department_name, 'Not assigned')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Instructor: ' || NVL(v_instructor_name, 'Not assigned')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Seats left: ' || NVL(TO_CHAR(v_seats_left), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE(
            'Average score: ' || NVL(TO_CHAR(v_average), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Grades: A=' || v_a ||
            ', B=' || v_b ||
            ', C=' || v_c ||
            ', D=' || v_d ||
            ', F=' || v_f
        );

        v_total_graded := v_total_graded + v_graded;
        v_department_score := v_department_score + v_course_score;

        v_total_a := v_total_a + v_a;
        v_total_b := v_total_b + v_b;
        v_total_c := v_total_c + v_c;
        v_total_d := v_total_d + v_d;
        v_total_f := v_total_f + v_f;

    END LOOP;

    CLOSE c_courses;

    IF v_total_graded > 0 THEN
        v_department_average :=
            ROUND(v_department_score / v_total_graded, 2);
    ELSE
        v_department_average := NULL;
    END IF;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTAL');
    DBMS_OUTPUT.PUT_LINE('Courses: ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE('Graded enrollments: ' || v_total_graded);
    DBMS_OUTPUT.PUT_LINE(
        'Average score: ' ||
        NVL(TO_CHAR(v_department_average), 'N/A')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Grades: A=' || v_total_a ||
        ', B=' || v_total_b ||
        ', C=' || v_total_c ||
        ', D=' || v_total_d ||
        ', F=' || v_total_f
    );
    DBMS_OUTPUT.PUT_LINE('========================================');

EXCEPTION
    WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Report error: ' || SQLERRM);
END pr_course_report;
/
