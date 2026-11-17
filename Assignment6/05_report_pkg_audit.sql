-- =====================================================================
-- Assignment 6 - Script 05 : report_pkg with audit_report (Phase 4)
-- Author : Semigabo Irakoze Klevis | ID: 27974
-- The Assignment 5 report_pkg, re-created with audit_report added.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 250
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition calculations (R10), student transcripts, course
--           reports with grade distribution, and the audit report of
--           changes recorded in ENROLLMENT_AUDIT
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report, audit_report
-- Author  : Semigabo Irakoze Klevis | ID: 27974
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg IS

    FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript (p_student_id IN NUMBER);

    PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);

    PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- ===========================================
    -- FUNCTION: tuition_for_credits
    -- Purpose : applies the tuition rate to a number of credits
    -- Params  : p_credits IN NUMBER
    -- Returns : credits * rate (a NULL count of credits counts as 0)
    -- Rules   : R10 (reg_constants_pkg.c_tuition_per_credit)
    -- ===========================================
    FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ===========================================
    -- FUNCTION: tuition_for_student
    -- Purpose : tuition owed by one student
    -- Params  : p_student_id IN NUMBER
    -- Returns : tuition over the student's Active enrollments
    -- Rules   : R10 (through tuition_for_credits)
    -- ===========================================
    FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT SUM(c.credits)
        INTO   v_credits
        FROM   enrollments e
               JOIN courses c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- ===========================================
    -- PROCEDURE: student_transcript
    -- Purpose : one line per enrollment, then GPA, credits and tuition
    -- Params  : p_student_id IN NUMBER
    -- Rules   : R6 (reg_util_pkg.letter_grade), R10
    -- ===========================================
    PROCEDURE student_transcript (p_student_id IN NUMBER) IS
        CURSOR c_enrollments IS
            SELECT c.course_code, c.course_name, c.credits, e.score, e.status
            FROM   enrollments e
                   JOIN courses c ON c.course_id = e.course_id
            WHERE  e.student_id = p_student_id
            ORDER  BY c.course_code;

        v_gpa      students.gpa%TYPE;
        v_credits  NUMBER      := 0;
        v_lines    PLS_INTEGER := 0;
    BEGIN
        BEGIN
            SELECT gpa INTO v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('===== TRANSCRIPT: ' || reg_util_pkg.student_name(p_student_id)
                             || ' (' || p_student_id || ') =====');
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 32) || RPAD('Credits', 9)
                             || RPAD('Score', 12) || RPAD('Grade', 7) || 'Status');

        FOR r IN c_enrollments LOOP
            v_lines := v_lines + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9)
                || RPAD(r.course_name, 32)
                || RPAD(r.credits, 9)
                || RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 12)
                || RPAD(NVL(reg_util_pkg.letter_grade(r.score), '-'), 7)
                || r.status);

            IF r.status = reg_constants_pkg.c_enrollment_active THEN
                v_credits := v_credits + r.credits;
            END IF;
        END LOOP;

        IF v_lines = 0 THEN
            DBMS_OUTPUT.PUT_LINE('(no enrollments)');
        END IF;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 75, '-'));
        DBMS_OUTPUT.PUT_LINE('GPA                    : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), '-'));
        DBMS_OUTPUT.PUT_LINE('Total credits (Active) : ' || v_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition                : '
                             || reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
        DBMS_OUTPUT.PUT_LINE('');
    END student_transcript;

    -- ===========================================
    -- PROCEDURE: course_report
    -- Purpose : per course, seats left and the A-F grade distribution
    -- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all)
    -- Rules   : R3 (reg_util_pkg.seats_left), R6 (reg_util_pkg.letter_grade)
    -- ===========================================
    PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, department
            FROM   courses
            WHERE  p_department IS NULL
               OR  department = p_department
            ORDER  BY department, course_code;

        CURSOR c_enrollments (p_course_id IN NUMBER) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = p_course_id;

        v_course    c_courses%ROWTYPE;
        v_found     PLS_INTEGER := 0;
        v_a PLS_INTEGER; v_b PLS_INTEGER; v_c PLS_INTEGER;
        v_d PLS_INTEGER; v_f PLS_INTEGER; v_ungraded PLS_INTEGER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT: '
                             || NVL(p_department, 'ALL DEPARTMENTS') || ' =====');

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_found := v_found + 1;
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

            FOR r IN c_enrollments(v_course.course_id) LOOP
                CASE reg_util_pkg.letter_grade(r.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                    ELSE v_ungraded := v_ungraded + 1;
                END CASE;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 9)
                || RPAD(v_course.course_name, 32)
                || RPAD(v_course.department, 20)
                || 'seats left ' || LPAD(reg_util_pkg.seats_left(v_course.course_id), 3)
                || ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c
                || ' D:' || v_d || ' F:' || v_f
                || ' | ungraded:' || v_ungraded);
        END LOOP;
        CLOSE c_courses;

        IF v_found = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found for this department.');
        END IF;
        DBMS_OUTPUT.PUT_LINE('');
    END course_report;

    -- ===========================================
    -- PROCEDURE: audit_report
    -- Purpose : for every enrollment changed since p_since, the student,
    --           the course and one line per audited change, in the order
    --           the changes happened; then the I/U/D totals
    -- Params  : p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    --           (default = since midnight today)
    -- Rules   : R7 (reads ENROLLMENT_AUDIT)
    -- ===========================================
    PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        -- outer cursor: the distinct enrollments with audit rows,
        -- opened, fetched and closed explicitly
        CURSOR c_audited IS
            SELECT DISTINCT a.enrollment_id, a.student_id, a.course_id, c.course_code
            FROM   enrollment_audit a
                   LEFT JOIN courses c ON c.course_id = a.course_id
            WHERE  a.changed_at >= p_since
            ORDER  BY a.enrollment_id;

        -- inner cursor with a parameter: one enrollment's changes
        CURSOR c_changes (p_enrollment_id IN NUMBER) IS
            SELECT action, old_status, new_status, old_score, new_score,
                   old_grade, new_grade, changed_by, changed_at
            FROM   enrollment_audit
            WHERE  enrollment_id = p_enrollment_id
            AND    changed_at   >= p_since
            ORDER  BY changed_at, audit_id;

        v_enr    c_audited%ROWTYPE;
        v_found  PLS_INTEGER := 0;
        v_ins    PLS_INTEGER := 0;
        v_upd    PLS_INTEGER := 0;
        v_del    PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== AUDIT REPORT since '
                             || TO_CHAR(p_since, 'DD-MON-YYYY HH24:MI:SS') || ' =====');

        OPEN c_audited;
        LOOP
            FETCH c_audited INTO v_enr;
            EXIT WHEN c_audited%NOTFOUND;

            v_found := v_found + 1;
            DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id
                || ' | ' || reg_util_pkg.student_name(v_enr.student_id)
                || ' | ' || NVL(v_enr.course_code, '?'));

            FOR r IN c_changes(v_enr.enrollment_id) LOOP
                DBMS_OUTPUT.PUT_LINE('  ' || r.action
                    || ' | status ' || NVL(r.old_status, '-') || ' -> ' || NVL(r.new_status, '-')
                    || ' | score '  || NVL(TO_CHAR(r.old_score), '-')
                    || ' -> '       || NVL(TO_CHAR(r.new_score), '-')
                    || ' | grade '  || NVL(TRIM(r.old_grade), '-')
                    || ' -> '       || NVL(TRIM(r.new_grade), '-')
                    || ' | by ' || r.changed_by
                    || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

                CASE r.action
                    WHEN trg_support_pkg.c_audit_insert THEN v_ins := v_ins + 1;
                    WHEN trg_support_pkg.c_audit_update THEN v_upd := v_upd + 1;
                    WHEN trg_support_pkg.c_audit_delete THEN v_del := v_del + 1;
                    ELSE NULL;
                END CASE;
            END LOOP;
        END LOOP;
        CLOSE c_audited;

        IF v_found = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No audited changes in this period.');
        END IF;
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 60, '-'));
        DBMS_OUTPUT.PUT_LINE('Reported: ' || v_ins || ' insert(s), ' || v_upd
                             || ' update(s), ' || v_del || ' delete(s)');
    END audit_report;

END report_pkg;
/

-- ---------------------------------------------------------------------
-- Compilation check
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- Short demonstration: two changes, the report, then undone.
-- (The real run is inside the Go-Live test.)
-- ---------------------------------------------------------------------
UPDATE enrollments SET score = score WHERE enrollment_id IN (1, 2) AND score IS NOT NULL;

EXEC report_pkg.audit_report

ROLLBACK;

SELECT COUNT(*) AS audit_rows_after_rollback FROM enrollment_audit;
