-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 5 (Project): Registrar Module 2.0 - Packages
-- Phase 4 : report_pkg - reports and tuition (15 pts)
-- Script  : 05_report_pkg.sql
-- Run as  : lecturer (XEPDB1), after 04_registrar_pkg.sql
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- Rule R9: nothing in this package changes data or contains
-- COMMIT / ROLLBACK.
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), student transcript and course report
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report
-- Private : (body only) c_nls, fmt_number
-- Uses    : reg_constants_pkg, reg_util_pkg
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg IS

    -- Tuition of a number of credits (credits * rate). Callable from SQL.
    FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;

    -- Tuition of a student: credits of the Active enrollments * rate.
    -- Callable from SQL. It calls tuition_for_credits.
    FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

    -- Prints the transcript of one student
    PROCEDURE student_transcript (p_student_id IN NUMBER);

    -- Prints the report of the courses of a department (all when NULL)
    PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- PRIVATE constant: decimal point format for TO_CHAR
    c_nls CONSTANT VARCHAR2(40) := 'NLS_NUMERIC_CHARACTERS=''.,''';

    -- ============================================
    -- PRIVATE FUNCTION: fmt_number
    -- Purpose : writes a number without useless zeros
    --           (91 -> '91', 87.5 -> '87.5')
    -- Params  : p_number IN NUMBER
    -- Returns : text, or NULL when p_number is NULL
    -- ============================================
    FUNCTION fmt_number (p_number IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_number IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN RTRIM(TO_CHAR(p_number, 'FM990.99', c_nls), '.');
    END fmt_number;

    -- ============================================
    -- FUNCTION: tuition_for_credits
    -- Purpose : tuition for a number of credits
    -- Params  : p_credits IN NUMBER
    -- Returns : p_credits * tuition rate (0 when p_credits is NULL)
    -- Rules   : R10 (the rate is reg_constants_pkg.c_tuition_per_credit)
    -- ============================================
    FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ============================================
    -- FUNCTION: tuition_for_student
    -- Purpose : tuition of a student
    -- Params  : p_student_id IN NUMBER
    -- Returns : tuition of the credits of the student's Active
    --           enrollments (0 when there is none)
    -- Uses    : tuition_for_credits
    -- Rules   : R10
    -- ============================================
    FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO   v_credits
        FROM   enrollments e
        JOIN   courses c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- ============================================
    -- PROCEDURE: student_transcript
    -- Purpose : prints one line per course of the student (code, name,
    --           credits, score or 'Not graded', grade), then the GPA,
    --           the total credits and the tuition
    -- Params  : p_student_id IN NUMBER
    -- Cursor  : cursor FOR loop over the student's enrollments
    -- Uses    : reg_util_pkg.letter_grade, reg_util_pkg.student_name,
    --           reg_util_pkg.format_rwf, tuition_for_student
    -- Rules   : R6 (grade from the score), R7 (GPA shown), R10
    -- ============================================
    PROCEDURE student_transcript (p_student_id IN NUMBER) IS
        v_found         NUMBER;
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_score_text    VARCHAR2(20);
        v_grade_text    VARCHAR2(2);
    BEGIN
        SELECT COUNT(*)
        INTO   v_found
        FROM   students
        WHERE  student_id = p_student_id;

        IF v_found = 0 THEN
            DBMS_OUTPUT.PUT_LINE('Transcript: student ' || p_student_id || ' not found');
            RETURN;
        END IF;

        SELECT gpa
        INTO   v_gpa
        FROM   students
        WHERE  student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('==================================================');
        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT: ' || reg_util_pkg.student_name(p_student_id)
                             || ' (ID ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('==================================================');

        FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                         e.score, e.status
                  FROM   enrollments e
                  JOIN   courses c ON c.course_id = e.course_id
                  WHERE  e.student_id = p_student_id
                  ORDER BY c.course_code) LOOP

            IF r.score IS NULL THEN
                v_score_text := 'Not graded';
                v_grade_text := '-';
            ELSE
                v_score_text := fmt_number(r.score);
                v_grade_text := reg_util_pkg.letter_grade(r.score);
            END IF;

            DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9) || RPAD(r.course_name, 30)
                                 || LPAD(r.credits, 2) || ' cr   '
                                 || RPAD(v_score_text, 11) || v_grade_text);

            IF r.status = reg_constants_pkg.c_enrollment_active THEN
                v_total_credits := v_total_credits + r.credits;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA           : '
                             || NVL(TO_CHAR(v_gpa, 'FM0.00', c_nls), 'not available'));
        DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition       : '
                             || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
    END student_transcript;

    -- ============================================
    -- PROCEDURE: course_report
    -- Purpose : prints a report of the courses of a department
    -- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all)
    -- Prints  : per course: code and name, instructor, seats left,
    --           number graded, average score, grade distribution
    --           A to F; at the end a total line
    -- Cursors : explicit outer cursor (OPEN, FETCH, CLOSE) over the
    --           courses; inner cursor with the parameter p_course_id
    --           over the enrollments of each course
    -- Uses    : reg_util_pkg.seats_left, reg_util_pkg.letter_grade
    -- Rules   : R3 (seats), R6 (letters calculated from the score)
    -- ============================================
    PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
        -- Outer cursor: the courses of the department (all when NULL)
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, instructor
            FROM   courses
            WHERE  p_department IS NULL
               OR  department = p_department
            ORDER BY course_code;

        -- Inner cursor with a parameter: the enrollments of one course
        CURSOR c_enrollments (p_course_id enrollments.course_id%TYPE) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = p_course_id;

        v_course         c_courses%ROWTYPE;

        -- Figures of the current course
        v_enrolled       NUMBER;
        v_graded         NUMBER;
        v_sum            NUMBER;
        v_count_a        NUMBER;
        v_count_b        NUMBER;
        v_count_c        NUMBER;
        v_count_d        NUMBER;
        v_count_f        NUMBER;

        -- Totals of the report
        v_total_courses  NUMBER := 0;
        v_total_enrolled NUMBER := 0;
        v_total_graded   NUMBER := 0;
        v_total_sum      NUMBER := 0;

        v_title          VARCHAR2(100);
    BEGIN
        v_title := NVL(p_department, 'All departments');
        DBMS_OUTPUT.PUT_LINE('==================================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || v_title);
        DBMS_OUTPUT.PUT_LINE('==================================================');

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;   -- right after the FETCH

            v_enrolled := 0;
            v_graded   := 0;
            v_sum      := 0;
            v_count_a  := 0;
            v_count_b  := 0;
            v_count_c  := 0;
            v_count_d  := 0;
            v_count_f  := 0;

            -- Inner cursor (with parameter) over this course's enrollments
            FOR r IN c_enrollments(v_course.course_id) LOOP
                v_enrolled := v_enrolled + 1;

                IF r.score IS NOT NULL THEN
                    v_graded := v_graded + 1;
                    v_sum    := v_sum + r.score;

                    CASE reg_util_pkg.letter_grade(r.score)
                        WHEN 'A' THEN v_count_a := v_count_a + 1;
                        WHEN 'B' THEN v_count_b := v_count_b + 1;
                        WHEN 'C' THEN v_count_c := v_count_c + 1;
                        WHEN 'D' THEN v_count_d := v_count_d + 1;
                        ELSE          v_count_f := v_count_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
            DBMS_OUTPUT.PUT_LINE('  Instructor    : ' || v_course.instructor);
            DBMS_OUTPUT.PUT_LINE('  Seats left    : '
                                 || reg_util_pkg.seats_left(v_course.course_id));
            DBMS_OUTPUT.PUT_LINE('  Graded        : ' || v_graded || ' of ' || v_enrolled
                                 || ' enrollments');
            IF v_graded > 0 THEN
                DBMS_OUTPUT.PUT_LINE('  Average score : '
                                     || TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00', c_nls));
            ELSE
                DBMS_OUTPUT.PUT_LINE('  Average score : no graded score yet');
            END IF;
            DBMS_OUTPUT.PUT_LINE('  Grades        : A=' || v_count_a || '  B=' || v_count_b
                                 || '  C=' || v_count_c || '  D=' || v_count_d
                                 || '  F=' || v_count_f);
            DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');

            v_total_courses  := v_total_courses + 1;
            v_total_enrolled := v_total_enrolled + v_enrolled;
            v_total_graded   := v_total_graded + v_graded;
            v_total_sum      := v_total_sum + v_sum;
        END LOOP;
        CLOSE c_courses;

        -- Total line
        IF v_total_courses = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found for: ' || v_title);
        ELSE
            DBMS_OUTPUT.PUT_LINE('TOTAL ' || v_title || ': ' || v_total_courses
                                 || ' course(s), ' || v_total_enrolled || ' enrollments, '
                                 || v_total_graded || ' graded, average score '
                                 || CASE WHEN v_total_graded > 0
                                         THEN TO_CHAR(ROUND(v_total_sum / v_total_graded, 2),
                                                      'FM990.00', c_nls)
                                         ELSE 'n/a'
                                    END);
        END IF;
    END course_report;

END report_pkg;
/

-- ============================================================
-- Proof 1 (4.1): tuition_for_student in a SELECT for students 1001-1010.
-- The last two columns compare it with the Phase 0 baseline
-- (credits * 150000 written in plain SQL): they must be equal.
-- ============================================================
COLUMN full_name FORMAT A20
COLUMN tuition_text FORMAT A14

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)              AS full_name,
       report_pkg.tuition_for_student(s.student_id)         AS tuition_pkg,
       (SELECT NVL(SUM(c.credits), 0) * 150000
        FROM   enrollments e
        JOIN   courses c ON c.course_id = e.course_id
        WHERE  e.student_id = s.student_id
        AND    e.status = 'Active')                         AS tuition_baseline,
       CASE WHEN report_pkg.tuition_for_student(s.student_id) =
                 (SELECT NVL(SUM(c.credits), 0) * 150000
                  FROM   enrollments e
                  JOIN   courses c ON c.course_id = e.course_id
                  WHERE  e.student_id = s.student_id
                  AND    e.status = 'Active')
            THEN 'SAME' ELSE 'DIFFERENT' END                AS comparison,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS tuition_text
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

SELECT report_pkg.tuition_for_credits(10)   AS tuition_10_credits,
       report_pkg.tuition_for_credits(0)    AS tuition_0_credits,
       report_pkg.tuition_for_credits(NULL) AS tuition_null_credits,
       report_pkg.tuition_for_student(9999) AS tuition_unknown_student
FROM   dual;

-- ============================================================
-- Proof 2 (4.2): transcripts
-- ============================================================
BEGIN
    report_pkg.student_transcript(1001);    -- 4 courses, one not graded
    report_pkg.student_transcript(1010);
    report_pkg.student_transcript(9999);    -- unknown student
END;
/

-- ============================================================
-- Proof 3 (4.3): course reports (positional, named, no argument)
-- Compare the Computer Science output with the Phase 0
-- grade distribution query.
-- ============================================================
BEGIN
    report_pkg.course_report('Computer Science');
END;
/

BEGIN
    report_pkg.course_report(p_department => 'English');
END;
/

BEGIN
    report_pkg.course_report;
END;
/

-- ============================================================
-- Compile check: specification and body VALID, USER_ERRORS empty
-- ============================================================
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG'
ORDER BY object_type;

SELECT name, type, line, text
FROM   user_errors
WHERE  name = 'REPORT_PKG';
