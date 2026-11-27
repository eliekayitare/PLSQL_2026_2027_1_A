-- ===========================================
-- FILE    : 05_report_pkg_audit.sql
-- Phase 4 : Add audit_report to report_pkg
-- Student : Melissa | ID: 28478
-- ===========================================
-- Re-creates report_pkg specification and body
-- with the new audit_report procedure added.
-- All existing procedures are preserved.
-- ===========================================

SET SERVEROUTPUT ON


-- ── Specification (re-created with new procedure)
CREATE OR REPLACE PACKAGE report_pkg AS

    -- Existing functions and procedures from Assignment 5
    FUNCTION tuition_for_student(
        p_student_id IN students.student_id%TYPE
    ) RETURN NUMBER;

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript(
        p_student_id IN students.student_id%TYPE
    );

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

    -- New procedure added in Phase 4
    -- Prints an audit report of enrollment changes
    -- since p_since (default: start of today)
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/


-- ── Body (re-created with new procedure added) ──
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- -------------------------------------------
    -- FUNCTION: tuition_for_credits
    -- -------------------------------------------
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END;


    -- -------------------------------------------
    -- FUNCTION: tuition_for_student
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
        RETURN tuition_for_credits(v_total_credits);
    END;


    -- -------------------------------------------
    -- PROCEDURE: student_transcript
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
    -- -------------------------------------------
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) AS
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
        v_a NUMBER; v_b NUMBER; v_c NUMBER;
        v_d NUMBER; v_f NUMBER;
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

            v_a := 0; v_b := 0; v_c := 0;
            v_d := 0; v_f := 0;
            v_graded := 0; v_avg_score := 0; v_enr_count := 0;
            v_seats_left := reg_util_pkg.seats_left(v_course.course_id);

            FOR enr IN (
                SELECT score, grade FROM enrollments
                 WHERE course_id = v_course.course_id
                   AND status    = reg_constants_pkg.c_status_active
            ) LOOP
                v_enr_count := v_enr_count + 1;
                IF enr.score IS NOT NULL THEN
                    v_graded := v_graded + 1;
                    v_avg_score := v_avg_score + enr.score;
                    CASE reg_util_pkg.letter_grade(enr.score)
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        ELSE          v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE('');
            DBMS_OUTPUT.PUT_LINE('Course     : ' || v_course.course_code
                || ' - ' || v_course.course_name);
            DBMS_OUTPUT.PUT_LINE('Instructor : ' || v_course.instructor);
            DBMS_OUTPUT.PUT_LINE('Seats Left : '
                || NVL(TO_CHAR(v_seats_left),'N/A')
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

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Total Courses     : ' || v_total_courses);
        DBMS_OUTPUT.PUT_LINE('Total Enrollments : ' || v_total_enr);
        DBMS_OUTPUT.PUT_LINE('========================================');
    END;


    -- -------------------------------------------
    -- PROCEDURE: audit_report
    -- Purpose : prints audit rows for all
    --           enrollments changed since p_since
    -- Params  : p_since IN TIMESTAMP
    --           DEFAULT TRUNC(SYSTIMESTAMP)
    -- -------------------------------------------
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) AS
        -- Explicit outer cursor: distinct enrollments
        -- that have audit rows since p_since
        CURSOR c_enr IS
            SELECT DISTINCT enrollment_id
              FROM enrollment_audit
             WHERE changed_at >= p_since
             ORDER BY enrollment_id;

        v_enr_id      enrollment_audit.enrollment_id%TYPE;
        v_stu_name    VARCHAR2(100);
        v_course_code courses.course_code%TYPE;

        -- Counters
        v_inserts  NUMBER := 0;
        v_updates  NUMBER := 0;
        v_deletes  NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('  ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE('  Since: '
            || TO_CHAR(p_since, 'DD-MON-YYYY HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('========================================');

        OPEN c_enr;
        LOOP
            FETCH c_enr INTO v_enr_id;
            EXIT WHEN c_enr%NOTFOUND;

            -- Get student name and course code
            BEGIN
                SELECT reg_util_pkg.student_name(e.student_id),
                       c.course_code
                  INTO v_stu_name, v_course_code
                  FROM enrollments e
                  JOIN courses c ON c.course_id = e.course_id
                 WHERE e.enrollment_id = v_enr_id;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    -- Enrollment was deleted; get from audit
                    SELECT reg_util_pkg.student_name(student_id),
                           NVL((SELECT course_code FROM courses
                                 WHERE course_id = a.course_id),
                               'Unknown')
                      INTO v_stu_name, v_course_code
                      FROM enrollment_audit a
                     WHERE a.enrollment_id = v_enr_id
                       AND ROWNUM = 1;
            END;

            DBMS_OUTPUT.PUT_LINE('');
            DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr_id
                || ' | ' || v_stu_name
                || ' | ' || v_course_code);

            -- Inner cursor FOR loop over audit rows for this enrollment
            FOR a IN (
                SELECT action, old_status, new_status,
                       old_score, new_score,
                       old_grade, new_grade,
                       changed_by, changed_at
                  FROM enrollment_audit
                 WHERE enrollment_id = v_enr_id
                   AND changed_at   >= p_since
                 ORDER BY changed_at
            ) LOOP
                DBMS_OUTPUT.PUT_LINE(
                    '  ' || a.action
                    || ' | score '
                    || NVL(TO_CHAR(a.old_score),'NULL')
                    || ' -> '
                    || NVL(TO_CHAR(a.new_score),'NULL')
                    || ' | grade '
                    || NVL(a.old_grade,'-')
                    || ' -> '
                    || NVL(a.new_grade,'-')
                    || ' | by ' || a.changed_by
                    || ' at '
                    || TO_CHAR(a.changed_at,'HH24:MI:SS'));

                -- Count by action type using CASE
                CASE a.action
                    WHEN 'I' THEN v_inserts := v_inserts + 1;
                    WHEN 'U' THEN v_updates := v_updates + 1;
                    WHEN 'D' THEN v_deletes := v_deletes + 1;
                    ELSE NULL;
                END CASE;
            END LOOP;

        END LOOP;
        CLOSE c_enr;

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Inserts : ' || v_inserts);
        DBMS_OUTPUT.PUT_LINE('Updates : ' || v_updates);
        DBMS_OUTPUT.PUT_LINE('Deletes : ' || v_deletes);
        DBMS_OUTPUT.PUT_LINE('Total   : '
            || (v_inserts + v_updates + v_deletes));
        DBMS_OUTPUT.PUT_LINE('========================================');
    END;

END report_pkg;
/


-- ── Confirm valid ────────────────────────────────
PROMPT === report_pkg status ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'REPORT_PKG'
 ORDER BY object_type;

-- ── Test audit_report ────────────────────────────
PROMPT === Test: audit_report (all time) ===
BEGIN
    report_pkg.audit_report(TIMESTAMP '2000-01-01 00:00:00');
END;
/
