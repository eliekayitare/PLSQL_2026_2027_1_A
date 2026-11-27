-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : Tuition calculation, student
--           transcript and course reports
-- Public  : tuition_for_student,
--           tuition_for_credits,
--           student_transcript,
--           course_report
-- Author  : Melissa | ID: 28478
-- ===========================================

-- ── Specification ───────────────────────────────
CREATE OR REPLACE PACKAGE report_pkg AS

    -- Returns total tuition for a student (R10)
    -- based on their active enrollment credits
    FUNCTION tuition_for_student(
        p_student_id IN students.student_id%TYPE
    ) RETURN NUMBER;

    -- Returns tuition for a given number of credits
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    -- Prints full transcript for a student
    PROCEDURE student_transcript(
        p_student_id IN students.student_id%TYPE
    );

    -- Prints course report for a department
    -- NULL means all departments
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

END report_pkg;
/


-- ── Body ────────────────────────────────────────
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- -------------------------------------------
    -- FUNCTION: tuition_for_credits
    -- Purpose : applies the rate constant to credits
    -- Params  : p_credits IN NUMBER
    -- Returns : NUMBER (credits * rate)
    -- Rules   : R10
    -- -------------------------------------------
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END;


    -- -------------------------------------------
    -- FUNCTION: tuition_for_student
    -- Purpose : total tuition for a student's
    --           active enrollments
    -- Params  : p_student_id IN NUMBER
    -- Returns : NUMBER
    -- Rules   : R10
    -- -------------------------------------------
    FUNCTION tuition_for_student(
        p_student_id IN students.student_id%TYPE
    ) RETURN NUMBER IS
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
          INTO v_total_credits
          FROM enrollments e
          JOIN courses c ON c.course_id = e.course_id
         WHERE e.student_id = p_student_id
           AND e.status     = reg_constants_pkg.c_status_active;

        -- Delegates to tuition_for_credits so the
        -- rate constant is used in one place only
        RETURN tuition_for_credits(v_total_credits);
    END;


    -- -------------------------------------------
    -- PROCEDURE: student_transcript
    -- Purpose : prints one line per enrollment
    --           then GPA, total credits and tuition
    -- Params  : p_student_id IN NUMBER
    -- -------------------------------------------
    PROCEDURE student_transcript(
        p_student_id IN students.student_id%TYPE
    ) AS
        v_total_credits NUMBER := 0;
        v_gpa           students.gpa%TYPE;
        v_name          VARCHAR2(100);
    BEGIN
        v_name := reg_util_pkg.student_name(p_student_id);

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('  TRANSCRIPT: ' || v_name);
        DBMS_OUTPUT.PUT_LINE('  Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE(
            RPAD('Course',8) || RPAD('Name',30) ||
            RPAD('Cr',4) || RPAD('Score',8) || 'Grade');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',60,'-'));

        -- Cursor FOR loop over student enrollments
        FOR rec IN (
            SELECT c.course_code, c.course_name,
                   c.credits, e.score, e.grade
              FROM enrollments e
              JOIN courses c ON c.course_id = e.course_id
             WHERE e.student_id = p_student_id
               AND e.status     = reg_constants_pkg.c_status_active
             ORDER BY c.course_code
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.course_code, 8) ||
                RPAD(rec.course_name, 30) ||
                RPAD(rec.credits, 4) ||
                RPAD(NVL(TO_CHAR(rec.score), 'Not graded'), 8) ||
                NVL(rec.grade, '-'));
            v_total_credits := v_total_credits + rec.credits;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(RPAD('-',60,'-'));

        -- GPA from STUDENTS table
        BEGIN
            SELECT gpa INTO v_gpa
              FROM students WHERE student_id = p_student_id;
        EXCEPTION WHEN NO_DATA_FOUND THEN v_gpa := NULL;
        END;

        DBMS_OUTPUT.PUT_LINE('GPA            : ' || NVL(TO_CHAR(v_gpa), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total Credits  : ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition        : '
            || reg_util_pkg.format_rwf(tuition_for_credits(v_total_credits)));
        DBMS_OUTPUT.PUT_LINE('========================================');
    END;


    -- -------------------------------------------
    -- PROCEDURE: course_report
    -- Purpose : prints seat and grade info for
    --           every course in a department
    --           (all departments when NULL)
    -- Params  : p_department IN VARCHAR2 DEFAULT NULL
    -- -------------------------------------------
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) AS

        -- Explicit outer cursor (OPEN/FETCH/CLOSE)
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name,
                   instructor, max_students
              FROM courses
             WHERE p_department IS NULL
                OR department = p_department
             ORDER BY course_code;

        v_course      c_courses%ROWTYPE;
        v_seats_left  NUMBER;
        v_enr_count   NUMBER;
        v_graded      NUMBER;
        v_avg_score   NUMBER;

        -- Grade counters
        v_a NUMBER; v_b NUMBER; v_c NUMBER;
        v_d NUMBER; v_f NUMBER;

        -- Department totals
        v_total_courses NUMBER := 0;
        v_total_enr     NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        IF p_department IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('  COURSE REPORT - ALL DEPARTMENTS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('  COURSE REPORT - ' || p_department);
        END IF;
        DBMS_OUTPUT.PUT_LINE('========================================');

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            -- Reset per-course counters
            v_a := 0; v_b := 0; v_c := 0;
            v_d := 0; v_f := 0;
            v_graded := 0; v_avg_score := 0; v_enr_count := 0;

            v_seats_left := reg_util_pkg.seats_left(v_course.course_id);

            -- Inner cursor with parameter over enrollments
            FOR enr IN (
                SELECT score, grade
                  FROM enrollments
                 WHERE course_id = v_course.course_id
                   AND status    = reg_constants_pkg.c_status_active
            ) LOOP
                v_enr_count := v_enr_count + 1;

                IF enr.score IS NOT NULL THEN
                    v_graded := v_graded + 1;
                    v_avg_score := v_avg_score + enr.score;

                    -- Use reg_util_pkg.letter_grade (R6)
                    CASE reg_util_pkg.letter_grade(enr.score)
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        ELSE          v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            -- Print course summary
            DBMS_OUTPUT.PUT_LINE('');
            DBMS_OUTPUT.PUT_LINE('Course     : ' || v_course.course_code
                || ' - ' || v_course.course_name);
            DBMS_OUTPUT.PUT_LINE('Instructor : ' || v_course.instructor);
            DBMS_OUTPUT.PUT_LINE('Seats Left : ' || NVL(TO_CHAR(v_seats_left),'N/A')
                || ' of ' || v_course.max_students);
            DBMS_OUTPUT.PUT_LINE('Enrolled   : ' || v_enr_count
                || '  |  Graded: ' || v_graded);

            IF v_graded > 0 THEN
                DBMS_OUTPUT.PUT_LINE('Avg Score  : '
                    || ROUND(v_avg_score / v_graded, 2));
            END IF;

            DBMS_OUTPUT.PUT_LINE('Grades     : A=' || v_a
                || ' B=' || v_b || ' C=' || v_c
                || ' D=' || v_d || ' F=' || v_f
                || ' Ungraded=' || (v_enr_count - v_graded));

            v_total_courses := v_total_courses + 1;
            v_total_enr     := v_total_enr + v_enr_count;
        END LOOP;
        CLOSE c_courses;

        -- Department footer
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Total Courses     : ' || v_total_courses);
        DBMS_OUTPUT.PUT_LINE('Total Enrollments : ' || v_total_enr);
        DBMS_OUTPUT.PUT_LINE('========================================');
    END;

END report_pkg;
/


-- ── Confirm valid ───────────────────────────────
PROMPT === report_pkg status ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'REPORT_PKG'
 ORDER BY object_type;


-- ── 4.1 Tuition SELECT for students 1001-1010 ──
-- Compare with Phase 0 baseline
PROMPT === Tuition comparison (1001-1010) ===
SELECT s.student_id,
       s.first_name || ' ' || s.last_name       AS full_name,
       report_pkg.tuition_for_student(s.student_id) AS tuition_rwf
  FROM students s
 WHERE s.student_id BETWEEN 1001 AND 1010
 ORDER BY s.student_id;


-- ── 4.2 Transcript for student 1001 ────────────
PROMPT === student_transcript (1001) ===
BEGIN report_pkg.student_transcript(1001); END;
/


-- ── 4.3 Course report for Computer Science ──────
-- Output must agree with Phase 0 grade distribution
PROMPT === course_report (Computer Science) ===
BEGIN report_pkg.course_report('Computer Science'); END;
/
