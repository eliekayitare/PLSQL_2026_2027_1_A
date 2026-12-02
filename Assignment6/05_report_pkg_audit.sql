-- =====================================================================
-- PACKAGE : report_pkg   (Assignment 5 package, extended in Assignment 6)
-- Purpose : tuition (R10 of A5), student transcripts, course reports and
--           the new audit report of ENROLLMENT_AUDIT (A6 rule R7)
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report,
--           audit_report (NEW in Assignment 6)
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- =====================================================================
CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

    -- NEW in Assignment 6
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- -----------------------------------------------------------------
    -- tuition_for_credits
    -- Purpose : tuition for a number of credits
    -- Params  : p_credits (NULL counts as 0)
    -- Rules   : R10 - credits * c_tuition_per_credit
    -- -----------------------------------------------------------------
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- -----------------------------------------------------------------
    -- tuition_for_student
    -- Purpose : tuition owed by one student
    -- Params  : p_student_id
    -- Rules   : R10 - total credits of the student's Active enrollments,
    --           priced by tuition_for_credits; 0 when none / unknown
    -- -----------------------------------------------------------------
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO   v_credits
        FROM   enrollments e
               JOIN courses c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_enroll_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- -----------------------------------------------------------------
    -- student_transcript
    -- Purpose : print one line per course, then GPA, credits and tuition
    -- Params  : p_student_id
    -- Rules   : R6 grade from the score, R10 tuition; cursor FOR loop
    -- -----------------------------------------------------------------
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_gpa     students.gpa%TYPE;
        v_credits NUMBER := 0;
        v_lines   PLS_INTEGER := 0;
    BEGIN
        BEGIN
            SELECT gpa INTO v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Transcript: student ' || p_student_id
                                     || ' not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('=========================================================================');
        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT - ' || reg_util_pkg.student_name(p_student_id)
                             || ' (ID ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('=========================================================================');
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 32) || RPAD('Cr', 4)
                             || RPAD('Score', 12) || RPAD('Grade', 6) || 'Status');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 73, '-'));

        FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                         e.score, e.status
                  FROM   enrollments e
                         JOIN courses c ON c.course_id = e.course_id
                  WHERE  e.student_id = p_student_id
                  ORDER  BY c.course_code)
        LOOP
            v_lines := v_lines + 1;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.course_code, 9)
                || RPAD(SUBSTR(r.course_name, 1, 30), 32)
                || RPAD(NVL(TO_CHAR(r.credits), '-'), 4)
                || RPAD(CASE WHEN r.score IS NULL THEN 'Not graded'
                             ELSE TO_CHAR(r.score, 'FM990.0') END, 12)
                || RPAD(NVL(reg_util_pkg.letter_grade(r.score), '-'), 6)
                || r.status);

            IF r.status = reg_constants_pkg.c_enroll_active THEN
                v_credits := v_credits + NVL(r.credits, 0);
            END IF;
        END LOOP;

        IF v_lines = 0 THEN
            DBMS_OUTPUT.PUT_LINE('(no enrollments)');
        END IF;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 73, '-'));
        DBMS_OUTPUT.PUT_LINE('GPA           : '
                             || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'not calculated'));
        DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits || ' (Active enrollments)');
        DBMS_OUTPUT.PUT_LINE('Tuition       : '
                             || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
    END student_transcript;

    -- -----------------------------------------------------------------
    -- course_report
    -- Purpose : seats left and grade distribution for every course of a
    --           department (all departments when NULL)
    -- Params  : p_department (case-insensitive, DEFAULT NULL)
    -- Rules   : R3 seats via reg_util_pkg.seats_left, R6 grades via
    --           reg_util_pkg.letter_grade; explicit outer cursor
    --           (OPEN/FETCH/CLOSE) + inner cursor with a parameter
    -- -----------------------------------------------------------------
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS

        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, department, max_students
            FROM   courses
            WHERE  p_department IS NULL
               OR  UPPER(department) = UPPER(TRIM(p_department))
            ORDER  BY department, course_code;

        CURSOR c_enrollments (cp_course_id IN NUMBER) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = cp_course_id;

        r_course   c_courses%ROWTYPE;
        v_grade    VARCHAR2(2);
        v_a        PLS_INTEGER;
        v_b        PLS_INTEGER;
        v_c        PLS_INTEGER;
        v_d        PLS_INTEGER;
        v_f        PLS_INTEGER;
        v_ungraded PLS_INTEGER;
        v_courses  PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT - '
                             || NVL(p_department, 'all departments'));
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Department', 18)
                             || RPAD('Max', 5) || RPAD('Left', 6)
                             || RPAD('A', 4) || RPAD('B', 4) || RPAD('C', 4)
                             || RPAD('D', 4) || RPAD('F', 4) || 'Ungraded');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO r_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_courses := v_courses + 1;
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

            FOR r_enr IN c_enrollments(r_course.course_id) LOOP
                v_grade := reg_util_pkg.letter_grade(r_enr.score);

                IF v_grade IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSIF v_grade = reg_constants_pkg.c_letter_a THEN
                    v_a := v_a + 1;
                ELSIF v_grade = reg_constants_pkg.c_letter_b THEN
                    v_b := v_b + 1;
                ELSIF v_grade = reg_constants_pkg.c_letter_c THEN
                    v_c := v_c + 1;
                ELSIF v_grade = reg_constants_pkg.c_letter_d THEN
                    v_d := v_d + 1;
                ELSE
                    v_f := v_f + 1;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(r_course.course_code, 9)
                || RPAD(SUBSTR(r_course.department, 1, 17), 18)
                || RPAD(NVL(TO_CHAR(r_course.max_students), '-'), 5)
                || RPAD(NVL(TO_CHAR(reg_util_pkg.seats_left(r_course.course_id)), '-'), 6)
                || RPAD(v_a, 4) || RPAD(v_b, 4) || RPAD(v_c, 4)
                || RPAD(v_d, 4) || RPAD(v_f, 4) || v_ungraded);
        END LOOP;
        CLOSE c_courses;

        IF v_courses = 0 THEN
            DBMS_OUTPUT.PUT_LINE('(no courses found for this department)');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;
            RAISE;
    END course_report;


    -- -----------------------------------------------------------------
    -- audit_report                                  (NEW in Assignment 6)
    -- Purpose : print every enrollment that has audit rows since p_since,
    --           then one line per change, then the I / U / D totals
    -- Params  : p_since - start time (DEFAULT: today 00:00)
    -- Rules   : R7; explicit outer cursor (OPEN/FETCH/CLOSE) + inner cursor
    --           with a parameter in a cursor FOR loop; totals with CASE
    -- -----------------------------------------------------------------
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS

        CURSOR c_enrollments IS
            SELECT a.enrollment_id, a.student_id, c.course_code
            FROM   (SELECT DISTINCT enrollment_id, student_id, course_id
                    FROM   enrollment_audit
                    WHERE  changed_at >= p_since) a
                   LEFT JOIN courses c ON c.course_id = a.course_id
            ORDER  BY a.enrollment_id;

        CURSOR c_changes (p_enrollment_id IN NUMBER) IS
            SELECT action, old_status, new_status, old_score, new_score,
                   old_grade, new_grade, changed_by, changed_at
            FROM   enrollment_audit
            WHERE  enrollment_id = p_enrollment_id
            AND    changed_at   >= p_since
            ORDER  BY changed_at, audit_id;

        r_enr       c_enrollments%ROWTYPE;
        v_inserts   PLS_INTEGER := 0;
        v_updates   PLS_INTEGER := 0;
        v_deletes   PLS_INTEGER := 0;
        v_enrolls   PLS_INTEGER := 0;

        -- 'old -> new' text, with '-' for NULL
        FUNCTION pair(p_old IN VARCHAR2, p_new IN VARCHAR2) RETURN VARCHAR2 IS
        BEGIN
            RETURN NVL(p_old, '-') || ' -> ' || NVL(p_new, '-');
        END pair;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('AUDIT REPORT - changes since '
                             || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));

        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO r_enr;
            EXIT WHEN c_enrollments%NOTFOUND;

            v_enrolls := v_enrolls + 1;
            DBMS_OUTPUT.PUT_LINE('Enrollment ' || r_enr.enrollment_id || ' | '
                                 || reg_util_pkg.student_name(r_enr.student_id) || ' | '
                                 || NVL(r_enr.course_code, '?'));

            FOR r IN c_changes(r_enr.enrollment_id) LOOP
                DBMS_OUTPUT.PUT_LINE('  ' || r.action
                    || ' | status ' || pair(r.old_status, r.new_status)
                    || ' | score '  || pair(TO_CHAR(r.old_score), TO_CHAR(r.new_score))
                    || ' | grade '  || pair(r.old_grade, r.new_grade)
                    || ' | by ' || r.changed_by
                    || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

                v_inserts := v_inserts + CASE r.action WHEN trg_support_pkg.c_audit_insert THEN 1 ELSE 0 END;
                v_updates := v_updates + CASE r.action WHEN trg_support_pkg.c_audit_update THEN 1 ELSE 0 END;
                v_deletes := v_deletes + CASE r.action WHEN trg_support_pkg.c_audit_delete THEN 1 ELSE 0 END;
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        IF v_enrolls = 0 THEN
            DBMS_OUTPUT.PUT_LINE('(no audit rows in this period)');
        END IF;

        DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
        DBMS_OUTPUT.PUT_LINE('Enrollments: ' || v_enrolls
                             || ' | Inserts: ' || v_inserts
                             || ' | Updates: ' || v_updates
                             || ' | Deletes: ' || v_deletes);
    EXCEPTION
        WHEN OTHERS THEN
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;
            RAISE;
    END audit_report;

END report_pkg;
/

SHOW ERRORS PACKAGE BODY report_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- Test: an UPDATE writes audit rows, the report shows them, ROLLBACK
-- removes them again
-- ---------------------------------------------------------------------
SET SERVEROUTPUT ON SIZE UNLIMITED

VARIABLE v_since VARCHAR2(30)
BEGIN
    :v_since := TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS.FF6');
END;
/

UPDATE enrollments SET score = score WHERE enrollment_id IN (1, 2);
UPDATE enrollments SET score = 78.3  WHERE enrollment_id = 2;

EXEC report_pkg.audit_report(TO_TIMESTAMP(:v_since, 'YYYY-MM-DD HH24:MI:SS.FF6'))

ROLLBACK;

-- default parameter (today) after the rollback: nothing left from the test
EXEC report_pkg.audit_report
