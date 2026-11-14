-- ============================================================
-- AUCA - INSY 8311 Database Development with PL/SQL
-- Assignment 4 - Phase 3: Batch Processing and Reports
-- File: 04_batch_and_reports.sql
-- Student: Mutangana Benoni | ID: 20252SEN412

-- ============================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculates GPAs for Active students with enough graded courses.
-- Params  : p_min_graded IN NUMBER DEFAULT 1,
--           p_changed OUT NUMBER,
--           p_unchanged OUT NUMBER
-- Returns : None; counts are returned through OUT parameters.
-- Rules   : R7, R8, R9
-- Author  : Mutangana Benoni | ID: 20252SEN412
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed   OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    v_graded_count NUMBER;
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR student_rec IN (
        SELECT student_id
          FROM students
         WHERE status = 'Active'
         ORDER BY student_id
    )
    LOOP
        SELECT COUNT(*)
          INTO v_graded_count
          FROM enrollments
         WHERE student_id = student_rec.student_id
           AND score IS NOT NULL;

        IF v_graded_count >= NVL(p_min_graded, 1) THEN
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
        END IF;
    END LOOP;
END;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Prints course capacity, grade totals and department summary.
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Returns : None; report is printed with DBMS_OUTPUT.
-- Rules   : R3, R6, R7
-- Author  : Mutangana Benoni | ID: 20252SEN412
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Explicit outer cursor, as required by the assignment.
    CURSOR c_courses IS
        SELECT course_id, course_name, instructor, department
          FROM courses
         WHERE p_department IS NULL
            OR UPPER(department) = UPPER(p_department)
         ORDER BY department, course_id;

    -- Parameter cursor: one course's enrollments at a time.
    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
        SELECT score, grade
          FROM enrollments
         WHERE course_id = p_course_id
         ORDER BY enrollment_id;

    v_course c_courses%ROWTYPE;
    v_seats_left NUMBER;
    v_graded_count NUMBER;
    v_score_total NUMBER;
    v_average_score NUMBER;
    v_count_a NUMBER;
    v_count_b NUMBER;
    v_count_c NUMBER;
    v_count_d NUMBER;
    v_count_f NUMBER;

    v_total_courses NUMBER := 0;
    v_total_graded NUMBER := 0;
    v_total_score NUMBER := 0;
    v_total_a NUMBER := 0;
    v_total_b NUMBER := 0;
    v_total_c NUMBER := 0;
    v_total_d NUMBER := 0;
    v_total_f NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================================');
    DBMS_OUTPUT.PUT_LINE(
        'COURSE REPORT - ' || NVL(p_department, 'ALL DEPARTMENTS')
    );
    DBMS_OUTPUT.PUT_LINE('================================================');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_total_courses := v_total_courses + 1;
        v_seats_left := fn_seats_left(v_course.course_id);

        v_graded_count := 0;
        v_score_total := 0;
        v_count_a := 0;
        v_count_b := 0;
        v_count_c := 0;
        v_count_d := 0;
        v_count_f := 0;

        FOR enrollment_rec IN c_enrollments(v_course.course_id)
        LOOP
            IF enrollment_rec.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_score_total := v_score_total + enrollment_rec.score;

                -- CASE is deliberately inside the inner cursor loop.
                CASE fn_letter_grade(enrollment_rec.score)
                    WHEN 'A' THEN v_count_a := v_count_a + 1;
                    WHEN 'B' THEN v_count_b := v_count_b + 1;
                    WHEN 'C' THEN v_count_c := v_count_c + 1;
                    WHEN 'D' THEN v_count_d := v_count_d + 1;
                    WHEN 'F' THEN v_count_f := v_count_f + 1;
                END CASE;
            END IF;
        END LOOP;

        IF v_graded_count > 0 THEN
            v_average_score := ROUND(v_score_total / v_graded_count, 2);
        ELSE
            v_average_score := NULL;
        END IF;

        v_total_graded := v_total_graded + v_graded_count;
        v_total_score := v_total_score + v_score_total;
        v_total_a := v_total_a + v_count_a;
        v_total_b := v_total_b + v_count_b;
        v_total_c := v_total_c + v_count_c;
        v_total_d := v_total_d + v_count_d;
        v_total_f := v_total_f + v_count_f;

        DBMS_OUTPUT.PUT_LINE('-----------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course ID: ' || v_course.course_id ||
            ' | Name: ' || v_course.course_name
        );
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || NVL(v_course.instructor, 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || NVL(TO_CHAR(v_seats_left), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Graded enrollments: ' || v_graded_count);
        DBMS_OUTPUT.PUT_LINE(
            'Average score: ' || NVL(TO_CHAR(v_average_score), 'No grades')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Grades A/B/C/D/F: ' ||
            v_count_a || '/' || v_count_b || '/' || v_count_c ||
            '/' || v_count_d || '/' || v_count_f
        );
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('================================================');
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTAL');
    DBMS_OUTPUT.PUT_LINE('Courses: ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE('Graded enrollments: ' || v_total_graded);

    IF v_total_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Overall average score: ' ||
            TO_CHAR(ROUND(v_total_score / v_total_graded, 2))
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Overall average score: No grades');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Grades A/B/C/D/F: ' ||
        v_total_a || '/' || v_total_b || '/' || v_total_c ||
        '/' || v_total_d || '/' || v_total_f
    );
    DBMS_OUTPUT.PUT_LINE('================================================');
EXCEPTION
    WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;
        RAISE;
END;
/

-- ============================================================
-- TESTS
-- The two GPA calls are intentionally separate:
-- the first uses the default p_min_graded value (1);
-- the second uses named notation with p_min_graded => 3.
-- ============================================================
DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );
    DBMS_OUTPUT.PUT_LINE(
        'GPA batch (default minimum): changed=' || v_changed ||
        ', unchanged=' || v_unchanged
    );

    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );
    DBMS_OUTPUT.PUT_LINE(
        'GPA batch (minimum 3 graded): changed=' || v_changed ||
        ', unchanged=' || v_unchanged
    );
END;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Computer Science report ---');
    pr_course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE('--- English report ---');
    pr_course_report(p_department => 'English');

    DBMS_OUTPUT.PUT_LINE('--- All departments report ---');
    pr_course_report;
END;
/

-- Verify Phase 3 procedures compiled successfully.
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN ('PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
  AND object_type = 'PROCEDURE'
ORDER BY object_name;
