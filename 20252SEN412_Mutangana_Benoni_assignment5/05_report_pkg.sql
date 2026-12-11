-- ============================================================
-- AUCA - INSY 8311 Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
--
-- File   : 05_report_pkg.sql
-- Phase  : 4 - report_pkg: reports and tuition
-- Author : Mutangana Benoni | ID: 20252SEN412
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition figures and printed reports for the Finance
--           Office and the Registrar (R6, R7, R10)
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report
-- Private : credits_for_student - the one query that adds up a
--           student's Active credits (see README)
-- Depends : reg_constants_pkg (the rate), reg_util_pkg (grades,
--           seats, money formatting)
-- Note    : the two functions only read data, so they work inside
--           a SELECT; no COMMIT or ROLLBACK anywhere (R9).
-- Author  : Mutangana Benoni | ID: 20252SEN412
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg
IS

    -- R10: what a given number of credits costs.
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    -- R10: what one student owes, over the Active enrollments.
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    -- One printed line per enrolled course, then GPA, credits, fee.
    PROCEDURE student_transcript(p_student_id IN NUMBER);

    -- Capacity and grade distribution per course. NULL means
    -- every department.
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg


CREATE OR REPLACE PACKAGE BODY report_pkg
IS

    -- ------------------------------------------------------------
    -- PRIVATE
    -- ------------------------------------------------------------
    -- Purpose : total credits of a student's Active enrollments.
    -- Private : it answers a question nobody outside asked for, and
    --           keeping it private means the definition of
    --           "chargeable credits" lives in one place that both
    --           tuition_for_student and student_transcript use.
    FUNCTION credits_for_student(p_student_id IN NUMBER) RETURN NUMBER
    IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
          INTO v_credits
          FROM enrollments e
          JOIN courses c ON c.course_id = e.course_id
         WHERE e.student_id = p_student_id
           AND e.status = reg_constants_pkg.c_status_active;

        RETURN v_credits;
    END credits_for_student;


    -- ===========================================
    -- FUNCTION: tuition_for_credits
    -- Purpose : turns a number of credits into an amount of money.
    -- Params  : p_credits IN NUMBER
    -- Returns : credits * the rate; 0 for NULL or no credits
    -- Rules   : R10 (the rate is c_tuition_per_credit, never typed)
    -- ===========================================
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- ===========================================
    -- FUNCTION: tuition_for_student
    -- Purpose : the fee one student owes this semester.
    -- Params  : p_student_id IN NUMBER
    -- Returns : the amount in RWF; 0 when the student has no Active
    --           enrollment
    -- Rules   : R10. The rate is applied by tuition_for_credits, so
    --           this function never multiplies by it itself.
    -- ===========================================
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER
    IS
    BEGIN
        RETURN tuition_for_credits(credits_for_student(p_student_id));
    END tuition_for_student;


    -- ===========================================
    -- PROCEDURE: student_transcript
    -- Purpose : prints one student's enrolled courses, then the
    --           GPA, the total credits and the tuition.
    -- Params  : p_student_id IN NUMBER
    -- Rules   : R6 through reg_util_pkg.letter_grade, R7 (the stored
    --           GPA), R10 through tuition_for_student
    -- Cursors : one cursor FOR loop, which opens, fetches and
    --           closes the cursor by itself
    -- ===========================================
    PROCEDURE student_transcript(p_student_id IN NUMBER)
    IS
        CURSOR c_lines IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.status
              FROM enrollments e
              JOIN courses c ON c.course_id = e.course_id
             WHERE e.student_id = p_student_id
             ORDER BY c.course_code;

        v_gpa      students.gpa%TYPE;
        v_name     VARCHAR2(200);
        v_rows     PLS_INTEGER := 0;
        v_credits  NUMBER;
    BEGIN
        -- The student must exist before anything is printed.
        BEGIN
            SELECT gpa,
                   reg_util_pkg.student_name(first_name, last_name)
              INTO v_gpa, v_name
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('No such student: ' || p_student_id);
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT - ' || v_name ||
                             ' (ID ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
        DBMS_OUTPUT.PUT_LINE(RPAD('CODE', 10) || RPAD('COURSE', 32) ||
                             LPAD('CR', 4) || LPAD('SCORE', 12) ||
                             LPAD('GRADE', 7));
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));

        FOR r IN c_lines LOOP
            v_rows := v_rows + 1;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.course_code, 10) ||
                RPAD(SUBSTR(r.course_name, 1, 31), 32) ||
                LPAD(TO_CHAR(r.credits), 4) ||
                LPAD(NVL(TO_CHAR(r.score), 'Not graded'), 12) ||
                LPAD(NVL(reg_util_pkg.letter_grade(r.score), '-'), 7));
        END LOOP;

        IF v_rows = 0 THEN
            DBMS_OUTPUT.PUT_LINE('(no enrollments)');
        END IF;

        v_credits := credits_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
        DBMS_OUTPUT.PUT_LINE('Courses listed       : ' || v_rows);
        DBMS_OUTPUT.PUT_LINE('GPA                  : ' ||
                             NVL(TO_CHAR(v_gpa, 'FM90.00'), 'not set'));
        DBMS_OUTPUT.PUT_LINE('Total credits (Active): ' || v_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition              : ' ||
                             reg_util_pkg.format_rwf(
                                 tuition_for_student(p_student_id)));
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
    END student_transcript;


    -- ===========================================
    -- PROCEDURE: course_report
    -- Purpose : per course, the seats left and the grade
    --           distribution recomputed from the scores.
    -- Params  : p_department IN VARCHAR2 DEFAULT NULL - one
    --           department, or every department when NULL
    -- Rules   : R3 through reg_util_pkg.seats_left,
    --           R6 through reg_util_pkg.letter_grade
    -- Cursors : an explicit outer cursor driven by OPEN, FETCH and
    --           CLOSE, and an inner cursor with a parameter over
    --           each course's enrollments
    -- ===========================================
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL)
    IS
        -- Outer cursor: the courses of the chosen department.
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name,
                   credits, max_students, department
              FROM courses
             WHERE p_department IS NULL
                OR UPPER(TRIM(department)) = UPPER(TRIM(p_department))
             ORDER BY department, course_code;

        -- Inner cursor with a parameter: one course at a time.
        CURSOR c_enrollments(p_course_id IN NUMBER) IS
            SELECT score, status
              FROM enrollments
             WHERE course_id = p_course_id;

        v_course   c_courses%ROWTYPE;
        v_enrol    c_enrollments%ROWTYPE;

        v_a        PLS_INTEGER;
        v_b        PLS_INTEGER;
        v_c        PLS_INTEGER;
        v_d        PLS_INTEGER;
        v_f        PLS_INTEGER;
        v_ungraded PLS_INTEGER;
        v_grade    VARCHAR2(1);

        v_courses  PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 96, '='));
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' ||
                             NVL(UPPER(p_department), 'ALL DEPARTMENTS'));
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 96, '='));
        DBMS_OUTPUT.PUT_LINE(RPAD('CODE', 10) || RPAD('COURSE', 30) ||
                             LPAD('CAP', 5) || LPAD('SEATS', 7) ||
                             LPAD('A', 5) || LPAD('B', 5) ||
                             LPAD('C', 5) || LPAD('D', 5) ||
                             LPAD('F', 5) || LPAD('UNGRADED', 10));
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 96, '-'));

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_courses  := v_courses + 1;
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
            v_ungraded := 0;

            -- The inner cursor is opened once per course, with that
            -- course's id as its parameter.
            OPEN c_enrollments(v_course.course_id);
            LOOP
                FETCH c_enrollments INTO v_enrol;
                EXIT WHEN c_enrollments%NOTFOUND;

                v_grade := reg_util_pkg.letter_grade(v_enrol.score);

                CASE v_grade
                    WHEN reg_constants_pkg.c_grade_a THEN v_a := v_a + 1;
                    WHEN reg_constants_pkg.c_grade_b THEN v_b := v_b + 1;
                    WHEN reg_constants_pkg.c_grade_c THEN v_c := v_c + 1;
                    WHEN reg_constants_pkg.c_grade_d THEN v_d := v_d + 1;
                    WHEN reg_constants_pkg.c_grade_f THEN v_f := v_f + 1;
                    ELSE v_ungraded := v_ungraded + 1;   -- score IS NULL
                END CASE;
            END LOOP;
            CLOSE c_enrollments;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_course.course_code, 10) ||
                RPAD(SUBSTR(v_course.course_name, 1, 29), 30) ||
                LPAD(TO_CHAR(v_course.max_students), 5) ||
                LPAD(NVL(TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)),
                         'n/a'), 7) ||
                LPAD(TO_CHAR(v_a), 5) || LPAD(TO_CHAR(v_b), 5) ||
                LPAD(TO_CHAR(v_c), 5) || LPAD(TO_CHAR(v_d), 5) ||
                LPAD(TO_CHAR(v_f), 5) || LPAD(TO_CHAR(v_ungraded), 10));
        END LOOP;
        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 96, '-'));
        DBMS_OUTPUT.PUT_LINE('Courses reported: ' || v_courses);
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 96, '='));

        IF v_courses = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No course found for department ' ||
                                 p_department);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            -- An explicit cursor must not be left open when the
            -- procedure gives up.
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

SHOW ERRORS PACKAGE BODY report_pkg

PROMPT
PROMPT --- Compilation status of report_pkg

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'REPORT_PKG'
 ORDER BY object_type;

PROMPT
PROMPT ============================================================
PROMPT 4.1 - TUITION FROM SQL, COMPARED WITH THE PHASE 0 BASELINE
PROMPT The two tuition columns must be equal on every row.
PROMPT ============================================================

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)          AS full_name,
       b.active_enrollments,
       b.total_credits,
       b.total_credits * 150000                         AS baseline_tuition,
       report_pkg.tuition_for_student(s.student_id)     AS package_tuition,
       reg_util_pkg.format_rwf(
           report_pkg.tuition_for_student(s.student_id)) AS shown_to_student,
       CASE WHEN b.total_credits * 150000 =
                 report_pkg.tuition_for_student(s.student_id)
            THEN 'MATCH' ELSE 'DIFFERENT' END            AS comparison
  FROM students s
  JOIN (SELECT s2.student_id,
               COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
               NVL(SUM(CASE WHEN e.status = 'Active'
                            THEN c.credits END), 0)            AS total_credits
          FROM students s2
          LEFT JOIN enrollments e ON e.student_id = s2.student_id
          LEFT JOIN courses c     ON c.course_id  = e.course_id
         GROUP BY s2.student_id) b
    ON b.student_id = s.student_id
 WHERE s.student_id BETWEEN 1001 AND 1010
 ORDER BY s.student_id;

PROMPT
PROMPT --- tuition_for_student must equal tuition_for_credits

SELECT report_pkg.tuition_for_credits(1)  AS one_credit,
       report_pkg.tuition_for_credits(10) AS ten_credits,
       report_pkg.tuition_for_credits(14) AS fourteen_credits,
       report_pkg.tuition_for_credits(0)  AS no_credits
  FROM dual;

PROMPT
PROMPT ============================================================
PROMPT 4.2 - STUDENT TRANSCRIPT (cursor FOR loop)
PROMPT ============================================================

BEGIN
    report_pkg.student_transcript(1001);
    report_pkg.student_transcript(1010);
END;
/

PROMPT
PROMPT ============================================================
PROMPT 4.3 - COURSE REPORT (explicit outer cursor + parameter cursor)
PROMPT The Computer Science block must agree with Baseline B.
PROMPT ============================================================

BEGIN
    report_pkg.course_report('Computer Science');
END;
/

PROMPT
PROMPT --- Default parameter: every department

BEGIN
    report_pkg.course_report;
END;
/

PROMPT
PROMPT ============================================================
PROMPT END OF PHASE 4
PROMPT ============================================================
