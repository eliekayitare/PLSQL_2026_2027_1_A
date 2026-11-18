
--=====================================
--NAMES: DUSHIMIMANA DANIEL
--ID: 29496
--EMAIL: danieldushimimana96@gmail.com
--COURSE: DATABASE DEVELOPMENT WITH PL/SQL
--COURSE CODE: INSY 8311
--GROUP: A
--DATE: 12TH NOVEMBER 2026
--ASSIGNMENT#6
--=======================================


--Phase 0: Setup and SQL Baseline

--0.1	.The audit table.

CREATE SEQUENCE ENROLLMENT_AUDIT_SEQ START WITH 1 INCREMENT BY 1 NOCACHE;

-- Audit table
CREATE TABLE ENROLLMENT_AUDIT (
    audit_id       NUMBER        CONSTRAINT pk_enrollment_audit PRIMARY KEY,
    enrollment_id  NUMBER,
    student_id     NUMBER,
    course_id      NUMBER,
    action         CHAR(1)       NOT NULL
                   CONSTRAINT ck_enrollment_audit_action CHECK (action IN ('I','U','D')),
    old_status     VARCHAR2(20),
    new_status     VARCHAR2(20),
    old_score      NUMBER(5,2),
    new_score      NUMBER(5,2),
    old_grade      VARCHAR2(2),
    new_grade      VARCHAR2(2),
    changed_by     VARCHAR2(30)  DEFAULT USER,
    changed_at     TIMESTAMP     DEFAULT SYSTIMESTAMP
);
--test 

SELECT column_name, data_type, data_length, data_precision, data_scale
FROM   user_tab_columns
WHERE  table_name = 'ENROLLMENTS'
ORDER  BY column_id;

--0.2	. SQL baseline (recap of SQL).

SELECT x.enrollment_id,
       x.student_name,
       x.course_code,
       x.score,
       x.stored_grade,
       x.correct_grade
FROM (
    SELECT e.enrollment_id,
           s.first_name || ' ' || s.last_name AS student_name,
           c.course_code,
           e.score,
           e.grade AS stored_grade,
           CASE
               WHEN e.score >= 90 THEN 'A'
               WHEN e.score >= 80 THEN 'B'
               WHEN e.score >= 70 THEN 'C'
               WHEN e.score >= 60 THEN 'D'
               ELSE 'F'
           END AS correct_grade
    FROM   enrollments e
    JOIN   students    s ON s.student_id = e.student_id
    JOIN   courses     c ON c.course_id  = e.course_id
    WHERE  e.score IS NOT NULL            -- graded enrollments only
) x
WHERE  x.stored_grade IS NULL
   OR  x.stored_grade <> x.correct_grade
ORDER  BY x.enrollment_id;


--capacity check

SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses     c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER  BY c.course_code;



--formatting check

SELECT s.student_id,
       s.first_name,
       s.last_name,
       s.email,
       CASE WHEN s.email      <> LOWER(s.email)         THEN 'EMAIL'      END AS email_issue,
       CASE WHEN s.first_name <> INITCAP(s.first_name)  THEN 'FIRST_NAME' END AS first_name_issue,
       CASE WHEN s.last_name  <> INITCAP(s.last_name)   THEN 'LAST_NAME'  END AS last_name_issue
FROM   students s
WHERE  s.email      <> LOWER(s.email)
   OR  s.first_name <> INITCAP(s.first_name)
   OR  s.last_name  <> INITCAP(s.last_name)
ORDER  BY s.student_id;


--Phase 1: trg_support_pkg, Error Codes and Maintenance Mode 

--error code constant

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Error codes (range allowed by RAISE_APPLICATION_ERROR: -20999 .. -20000)
    c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;
    c_err_course_full         CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change        CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- No subprograms yet. The maintenance-mode logic and any helpers
    -- will be declared in the specification and implemented here.
    NULL;

END trg_support_pkg;
/

SHOW ERRORS



SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'TRG_SUPPORT_PKG';

BEGIN
    DBMS_OUTPUT.PUT_LINE('course_full  = ' || trg_support_pkg.c_err_course_full);
    DBMS_OUTPUT.PUT_LINE('gpa_too_low  = ' || trg_support_pkg.c_err_gpa_too_low);
END;
/

--procedure raise error

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Error codes (range allowed by RAISE_APPLICATION_ERROR: -20999 .. -20000)
    c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;
    c_err_course_full         CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change        CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;

    -- Raises the application error for p_code with the standard text,
    -- followed by ': ' and p_detail when a detail is given.
    PROCEDURE raise_error (
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private: standard message text for each error code
    FUNCTION standard_text (p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
                   WHEN c_err_invalid_student    THEN 'Invalid student'
                   WHEN c_err_student_not_active THEN 'Student is not active'
                   WHEN c_err_course_full        THEN 'Course is full'
                   WHEN c_err_invalid_score      THEN 'Invalid score'
                   WHEN c_err_grade_change       THEN 'Grade change not allowed'
                   WHEN c_err_course_in_use      THEN 'Course is in use'
                   WHEN c_err_capacity_too_low   THEN 'Capacity too low'
                   WHEN c_err_maintenance_mode   THEN 'System is in maintenance mode'
                   WHEN c_err_gpa_too_low        THEN 'GPA too low'
                   ELSE 'Unknown error'
               END;
    END standard_text;

    PROCEDURE raise_error (
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_code PLS_INTEGER := p_code;
        v_msg  VARCHAR2(2000);
    BEGIN
        -- RAISE_APPLICATION_ERROR only accepts -20999 .. -20000
        IF v_code IS NULL OR v_code NOT BETWEEN -20999 AND -20000 THEN
            v_code := -20999;
        END IF;

        v_msg := standard_text(p_code);
        IF p_detail IS NOT NULL THEN
            v_msg := v_msg || ': ' || p_detail;
        END IF;

        -- The message limit is 2048 bytes; keep a safe margin
        RAISE_APPLICATION_ERROR(v_code, SUBSTR(v_msg, 1, 2000));
    END raise_error;

END trg_support_pkg;
/

SHOW ERRORS



 BEGIN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                'CS202 has 25 of 25 seats taken');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/


--procedure set maintenance
CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Error codes (range allowed by RAISE_APPLICATION_ERROR: -20999 .. -20000)
    c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;
    c_err_course_full         CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change        CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;

    PROCEDURE raise_error (
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- Rule R10: switch maintenance mode on or off
    PROCEDURE set_maintenance_mode (p_on IN BOOLEAN);

    -- Rule R10: TRUE while maintenance mode is on
    FUNCTION is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private flag: not in the specification, so it can only be
    -- changed through set_maintenance_mode
    g_maintenance_mode BOOLEAN := FALSE;

    -- Private: standard message text for each error code
    FUNCTION standard_text (p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
                   WHEN c_err_invalid_student    THEN 'Invalid student'
                   WHEN c_err_student_not_active THEN 'Student is not active'
                   WHEN c_err_course_full        THEN 'Course is full'
                   WHEN c_err_invalid_score      THEN 'Invalid score'
                   WHEN c_err_grade_change       THEN 'Grade change not allowed'
                   WHEN c_err_course_in_use      THEN 'Course is in use'
                   WHEN c_err_capacity_too_low   THEN 'Capacity too low'
                   WHEN c_err_maintenance_mode   THEN 'System is in maintenance mode'
                   WHEN c_err_gpa_too_low        THEN 'GPA too low'
                   ELSE 'Unknown error'
               END;
    END standard_text;

    PROCEDURE raise_error (
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_code PLS_INTEGER := p_code;
        v_msg  VARCHAR2(2000);
    BEGIN
        IF v_code IS NULL OR v_code NOT BETWEEN -20999 AND -20000 THEN
            v_code := -20999;
        END IF;

        v_msg := standard_text(p_code);
        IF p_detail IS NOT NULL THEN
            v_msg := v_msg || ': ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(v_code, SUBSTR(v_msg, 1, 2000));
    END raise_error;

    PROCEDURE set_maintenance_mode (p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance_mode := NVL(p_on, FALSE);   -- NULL is treated as OFF
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

SHOW ERRORS
--=========================================================
--Phase 2: Row-Level Validation Triggers

--2.1 . trg_students_validate.

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    -- Check this against rule R1 / your CHECK constraint
    c_status_list CONSTANT VARCHAR2(100) := '|Active|Inactive|Graduated|Suspended|';
BEGIN
    -- 1. Clean the text columns
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    -- 2. Default status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
    END IF;

    -- 3. Reject an invalid e-mail
    IF :NEW.email IS NULL
       OR NOT REGEXP_LIKE(:NEW.email, '^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'invalid e-mail ''' || :NEW.email || '''');
    END IF;

    -- 4. Reject an invalid status
    IF INSTR(c_status_list, '|' || :NEW.status || '|') = 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'invalid status ''' || :NEW.status || '''');
    END IF;
END trg_students_validate;
/
SHOW ERRORS

--2.2 . trg_enrollments_before_insert.

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_stud_status students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_level       NUMBER;
BEGIN
    -- R2: defaults for missing values
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Look up the student and the course
    BEGIN
        SELECT s.status, s.gpa
        INTO   v_stud_status, v_gpa
        FROM   students s
        WHERE  s.student_id = :NEW.student_id;

        SELECT c.course_code
        INTO   v_course_code
        FROM   courses c
        WHERE  c.course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            -- Unknown student or course: leave it to the foreign keys
            RETURN;
    END;

    -- Student must be Active (-20102)
    IF v_stud_status IS NULL OR v_stud_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'student ' || :NEW.student_id || ' has status '
            || NVL(v_stud_status, 'NULL'));
    END IF;

    -- 500-level course needs GPA >= 3.0 (-20109)
    v_level := TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));
    IF v_level BETWEEN 500 AND 599 AND v_gpa < 3.0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'GPA ' || TO_CHAR(v_gpa, 'FM0.00') || ' is below 3.0 for '
            || v_course_code);
    END IF;
END trg_enrollments_before_insert;
/
SHOW ERRORS


-- 2.3 . trg_enrollments_score.

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- 1. A grade may not change unless the score changes with it (-20105)
    IF UPDATING('GRADE')
       AND DECODE(:NEW.grade, :OLD.grade, 0, 1) = 1      -- grade really changes
       AND ( NOT UPDATING('SCORE')
             OR DECODE(:NEW.score, :OLD.score, 0, 1) = 0 ) -- score does not
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'grade of enrollment ' || :OLD.enrollment_id
            || ' cannot be changed without changing the score');
    END IF;

    -- 2. Score must be between 0 and 100 (-20104)
    IF :NEW.score IS NOT NULL AND (:NEW.score < 0 OR :NEW.score > 100) THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_score,
            'score ' || :NEW.score || ' is outside 0..100');
    END IF;

    -- 3. Round the score and derive the grade, so the grade is always correct
    IF INSERTING OR UPDATING('SCORE') OR UPDATING('GRADE') THEN
        IF :NEW.score IS NOT NULL THEN
            :NEW.score := reg_util_pkg.round_score(:NEW.score);
            :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
        ELSE
            :NEW.grade := NULL;    -- no score, so no grade
        END IF;
    END IF;
END trg_enrollments_score;
/
SHOW ERRORS


-- 2.4 . trg_courses_protect. 

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_total  NUMBER;
    v_active NUMBER;
BEGIN
    IF DELETING THEN
        -- R6: a course with any enrollments (any status) cannot be deleted (-20106)
        SELECT COUNT(*)
        INTO   v_total
        FROM   enrollments
        WHERE  course_id = :OLD.course_id;

        IF v_total > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' cannot be deleted: it has '
                || v_total || ' enrollment(s)');
        END IF;

    ELSIF UPDATING('MAX_STUDENTS') THEN
        -- R9: new capacity may not be below the current Active enrollments (-20107)
        -- (only checked when the value really changes; NULL = unlimited is not checked)
        IF :NEW.max_students IS NOT NULL
           AND DECODE(:NEW.max_students, :OLD.max_students, 0, 1) = 1 THEN

            SELECT COUNT(*)
            INTO   v_active
            FROM   enrollments
            WHERE  course_id = :OLD.course_id
            AND    status    = 'Active';

            IF :NEW.max_students < v_active THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_capacity_too_low,
                    :OLD.course_code || ': new maximum ' || :NEW.max_students
                    || ' is below the ' || v_active || ' Active enrollment(s)');
            END IF;
        END IF;
    END IF;
END trg_courses_protect;
/


--===================================================================
--Phase 3: Audit, Cascade and Statement-Level Triggers 

--3.1 . trg_enrollments_audit. 

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO enrollment_audit
               (audit_id, enrollment_id, student_id, course_id, action,
                old_status, new_status, old_score, new_score, old_grade, new_grade)
        VALUES (enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id, :NEW.student_id,
                :NEW.course_id, 'I',
                NULL, :NEW.status, NULL, :NEW.score, NULL, :NEW.grade);

    ELSIF UPDATING THEN
        INSERT INTO enrollment_audit
               (audit_id, enrollment_id, student_id, course_id, action,
                old_status, new_status, old_score, new_score, old_grade, new_grade)
        VALUES (enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id, :NEW.student_id,
                :NEW.course_id, 'U',
                :OLD.status, :NEW.status, :OLD.score, :NEW.score, :OLD.grade, :NEW.grade);

    ELSIF DELETING THEN
        INSERT INTO enrollment_audit
               (audit_id, enrollment_id, student_id, course_id, action,
                old_status, new_status, old_score, new_score, old_grade, new_grade)
        VALUES (enrollment_audit_seq.NEXTVAL, :OLD.enrollment_id, :OLD.student_id,
                :OLD.course_id, 'D',
                :OLD.status, NULL, :OLD.score, NULL, :OLD.grade, NULL);
    END IF;
END trg_enrollments_audit;
/
SHOW ERRORS


--3.2 . trg_students_status_cascade. 

CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    -- R7: the student left Active, so drop their Active enrollments
    UPDATE enrollments
    SET    status = 'Dropped'
    WHERE  student_id = :NEW.student_id
    AND    status     = 'Active';

    DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ' is now '
        || :NEW.status || ': ' || SQL%ROWCOUNT
        || ' Active enrollment(s) set to Dropped');
END trg_students_status_cascade;
/
SHOW ERRORS


--3.3 . trg_enrollments_capacity. 

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
BEGIN
    -- One query for the whole statement: any course over its capacity?
    FOR r IN (SELECT c.course_code,
                     c.max_students,
                     COUNT(*) AS active_cnt
              FROM   courses     c
              JOIN   enrollments e ON e.course_id = c.course_id
              WHERE  e.status = 'Active'
              GROUP  BY c.course_id, c.course_code, c.max_students
              HAVING COUNT(*) > c.max_students
              ORDER  BY c.course_code)
    LOOP
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            r.course_code || ' has ' || r.active_cnt || ' of '
            || r.max_students || ' seats taken');
        -- raise_error always raises, so the loop never reaches a second row
    END LOOP;
END trg_enrollments_capacity;
/
SHOW ERRORS


-- 3.4 . trg_enrollments_maintenance.

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
 
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            CASE
                WHEN INSERTING THEN 'INSERT'
                WHEN UPDATING  THEN 'UPDATE'
                ELSE                'DELETE'
            END || ' on ENROLLMENTS is not allowed');
    END IF;
END trg_enrollments_maintenance;
/
SHOW ERRORS

--===========================================================
--Phase 4: Audit Report

--4.1 . report_pkg.audit_report.

-- 05_report_pkg_audit.sql
CREATE OR REPLACE PACKAGE report_pkg AS

    -- >>> keep the declarations from Assignment 5 here <<<

    -- Phase 4: report of the audit rows written since p_since
    PROCEDURE audit_report (
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- >>> keep the procedures and functions from Assignment 5 here <<<

    PROCEDURE audit_report (
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS
        -- Outer cursor: one row per enrollment with audit rows since p_since
        CURSOR c_enr IS
            SELECT   a.enrollment_id,
                     MAX(s.first_name || ' ' || s.last_name) AS student_name,
                     MAX(c.course_code)                      AS course_code
            FROM     enrollment_audit a
            LEFT JOIN students s ON s.student_id = a.student_id
            LEFT JOIN courses  c ON c.course_id  = a.course_id
            WHERE    a.changed_at >= p_since
            GROUP BY a.enrollment_id
            ORDER BY a.enrollment_id;

        -- Inner cursor with a parameter: the audit rows of one enrollment
        CURSOR c_audit (p_enrollment_id IN NUMBER) IS
            SELECT   a.action,
                     a.old_status, a.new_status,
                     a.old_score,  a.new_score,
                     a.old_grade,  a.new_grade,
                     a.changed_by, a.changed_at
            FROM     enrollment_audit a
            WHERE    a.enrollment_id = p_enrollment_id
            AND      a.changed_at   >= p_since
            ORDER BY a.changed_at, a.audit_id;

        v_enr_id  enrollment_audit.enrollment_id%TYPE;
        v_student VARCHAR2(100);
        v_course  courses.course_code%TYPE;

        v_enr_cnt PLS_INTEGER := 0;
        v_ins     PLS_INTEGER := 0;
        v_upd     PLS_INTEGER := 0;
        v_del     PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('Audit report since '
            || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));

        OPEN c_enr;
        LOOP
            FETCH c_enr INTO v_enr_id, v_student, v_course;
            EXIT WHEN c_enr%NOTFOUND;

            v_enr_cnt := v_enr_cnt + 1;
            DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr_id
                || ' | ' || NVL(v_student, '?')
                || ' | '  || NVL(v_course,  '?'));

            -- Cursor FOR loop over the inner cursor, with its parameter
            FOR r IN c_audit(v_enr_id) LOOP
                DBMS_OUTPUT.PUT_LINE('   ' || r.action
                    || ' | status ' || NVL(r.old_status, '-') || ' -> ' || NVL(r.new_status, '-')
                    || ' | score '  || NVL(TO_CHAR(r.old_score), '-')
                                    || ' -> ' || NVL(TO_CHAR(r.new_score), '-')
                    || ' | grade '  || NVL(r.old_grade, '-') || ' -> ' || NVL(r.new_grade, '-')
                    || ' | by '     || r.changed_by
                    || ' at '       || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

                -- Count the actions with CASE
                v_ins := v_ins + CASE WHEN r.action = 'I' THEN 1 ELSE 0 END;
                v_upd := v_upd + CASE WHEN r.action = 'U' THEN 1 ELSE 0 END;
                v_del := v_del + CASE WHEN r.action = 'D' THEN 1 ELSE 0 END;
            END LOOP;
        END LOOP;
        CLOSE c_enr;

        IF v_enr_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No audit rows found.');
        END IF;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));
        DBMS_OUTPUT.PUT_LINE('Enrollments: ' || v_enr_cnt
            || ' | Inserts: ' || v_ins
            || ' | Updates: ' || v_upd
            || ' | Deletes: ' || v_del);
    EXCEPTION
        WHEN OTHERS THEN
            IF c_enr%ISOPEN THEN
                CLOSE c_enr;
            END IF;
            RAISE;
    END audit_report;

END report_pkg;
/
SHOW ERRORS

--===================================================
--Phase 5: Go-Live Test and Trigger Management 

--5.1 . 06_go_live_test

SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK ON
SET AUTOCOMMIT OFF

DECLARE
    ------------------------------------------------------------------
    -- Keys fixed by the task text
    ------------------------------------------------------------------
    c_s_expel    CONSTANT NUMBER := 1001;  -- G4
    c_s_g5       CONSTANT NUMBER := 1010;  -- G5
    c_c_g5       CONSTANT NUMBER := 103;   -- G5
    c_s_lowgpa   CONSTANT NUMBER := 1016;  -- G6
    c_c_500      CONSTANT NUMBER := 110;   -- G6
    c_s_suspend  CONSTANT NUMBER := 1049;  -- G7, G8
    c_c_g8       CONSTANT NUMBER := 105;   -- G8
    c_c_full     CONSTANT NUMBER := 115;   -- G9, G10, G11
    c_s_full     CONSTANT NUMBER := 1020;  -- G10
    c_e_score    CONSTANT NUMBER := 5;     -- G13, G14
    c_c_inuse    CONSTANT NUMBER := 101;   -- G15
    c_e_maint    CONSTANT NUMBER := 75;    -- G16

    v_pass   PLS_INTEGER := 0;
    v_fail   PLS_INTEGER := 0;
    v_start  TIMESTAMP   := SYSTIMESTAMP;
    v_g5     NUMBER;                       -- enrollment created in G5 (found with SQL)

    -- snapshot of the original state (for G18)
    v_enr0   NUMBER;  v_stu0  NUMBER;  v_max0  NUMBER;  v_aud0  NUMBER;
    v_henr0  NUMBER;  v_hstu0 NUMBER;  v_mis0  NUMBER;

    ------------------------------------------------------------------
    -- Helpers
    ------------------------------------------------------------------
    PROCEDURE verdict (p_id IN VARCHAR2, p_ok IN BOOLEAN, p_text IN VARCHAR2) IS
    BEGIN
        IF p_ok THEN
            v_pass := v_pass + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || 'PASS - ' || p_text);
        ELSE
            v_fail := v_fail + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || 'FAIL - ' || p_text);
        END IF;
    END verdict;

    -- Used in every WHEN OTHERS handler of a test that expects an error
    PROCEDURE check_error (p_id IN VARCHAR2, p_expected IN PLS_INTEGER,
                           p_code IN PLS_INTEGER, p_errm IN VARCHAR2) IS
    BEGIN
        IF p_code = p_expected THEN
            verdict(p_id, TRUE, 'SQLCODE ' || p_code || ' as expected');
        ELSE
            verdict(p_id, FALSE, 'expected ' || p_expected || ', got ' || p_errm);
        END IF;
    END check_error;

    -- Phase 0 grade-mismatch query as a count
    FUNCTION mismatches RETURN NUMBER IS
        v NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v
        FROM (SELECT e.stored_grade,
                     CASE WHEN e.score >= 90 THEN 'A'
                          WHEN e.score >= 80 THEN 'B'
                          WHEN e.score >= 70 THEN 'C'
                          WHEN e.score >= 60 THEN 'D'
                          ELSE 'F' END AS correct_grade
              FROM  (SELECT score, grade AS stored_grade
                     FROM   enrollments WHERE score IS NOT NULL) e)
        WHERE stored_grade IS NULL OR stored_grade <> correct_grade;
        RETURN v;
    END mismatches;

    -- Fingerprints: any changed, added or removed row changes the sum
    FUNCTION hash_enr RETURN NUMBER IS
        v NUMBER;
    BEGIN
        SELECT NVL(SUM(ORA_HASH(enrollment_id || '|' || student_id || '|' || course_id || '|'
                      || TO_CHAR(enrollment_date, 'YYYYMMDDHH24MISS') || '|'
                      || status || '|' || score || '|' || grade)), 0)
        INTO   v FROM enrollments;
        RETURN v;
    END hash_enr;

    FUNCTION hash_stu RETURN NUMBER IS
        v NUMBER;
    BEGIN
        SELECT NVL(SUM(ORA_HASH(student_id || '|' || first_name || '|' || last_name || '|'
                      || email || '|' || status)), 0)
        INTO   v FROM students;
        RETURN v;
    END hash_stu;

BEGIN
    trg_support_pkg.set_maintenance_mode(FALSE);

    ------------------------------------------------------------------
    -- Snapshot of the original state
    ------------------------------------------------------------------
    SELECT COUNT(*) INTO v_enr0 FROM enrollments;
    SELECT COUNT(*) INTO v_stu0 FROM students;
    SELECT max_students INTO v_max0 FROM courses WHERE course_id = c_c_full;
    SELECT COUNT(*) INTO v_aud0 FROM enrollment_audit;
    v_henr0 := hash_enr;
    v_hstu0 := hash_stu;
    v_mis0  := mismatches;
    DBMS_OUTPUT.PUT_LINE('Start: enrollments=' || v_enr0 || ', students=' || v_stu0
        || ', course ' || c_c_full || ' max_students=' || v_max0
        || ', audit rows=' || v_aud0 || ', grade mismatches=' || v_mis0);
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));

    ------------------------------------------------------------------
    -- G1: UPDATE enrollments SET score = score -> grades repaired
    ------------------------------------------------------------------
    DECLARE
        v_n NUMBER; v_rows NUMBER; v_mis NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_n FROM enrollments WHERE score IS NOT NULL;
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_rows := SQL%ROWCOUNT;
        v_mis  := mismatches;
        verdict('G1', v_rows = v_n AND v_mis = 0,
                v_rows || ' rows updated (spec: 71, live count: ' || v_n
                || '); grade mismatches ' || v_mis0 || ' -> ' || v_mis || ' (spec: 0)');
    EXCEPTION WHEN OTHERS THEN
        verdict('G1', FALSE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G2: messy but valid student is cleaned, status defaults to Active
    ------------------------------------------------------------------
    DECLARE
        v_first students.first_name%TYPE; v_last students.last_name%TYPE;
        v_email students.email%TYPE;      v_status students.status%TYPE;
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES ((SELECT NVL(MAX(student_id), 0) + 1 FROM students),
                ' jane ', ' DOE', 'Jane.Doe@Email.com', NULL);

        SELECT first_name, last_name, email, status
        INTO   v_first, v_last, v_email, v_status
        FROM   students WHERE email = 'jane.doe@email.com';

        verdict('G2', v_first = 'Jane' AND v_last = 'Doe'
                      AND v_email = 'jane.doe@email.com' AND v_status = 'Active',
                'stored as ' || v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status);
    EXCEPTION WHEN OTHERS THEN
        verdict('G2', FALSE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G3: invalid e-mail -> -20101
    ------------------------------------------------------------------
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES ((SELECT NVL(MAX(student_id), 0) + 1 FROM students),
                'Jane', 'Doe', 'jane.doe-at-email', NULL);
        verdict('G3', FALSE, 'no error raised, insert was accepted');
    EXCEPTION WHEN OTHERS THEN
        check_error('G3', trg_support_pkg.c_err_invalid_student, SQLCODE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G4: invalid status -> -20101
    ------------------------------------------------------------------
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = c_s_expel;
        verdict('G4', FALSE, 'no error raised, update was accepted');
    EXCEPTION WHEN OTHERS THEN
        check_error('G4', trg_support_pkg.c_err_invalid_student, SQLCODE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G5: defaults for date and status; the new id is found with SQL
    ------------------------------------------------------------------
    DECLARE
        v_date enrollments.enrollment_date%TYPE;
        v_stat enrollments.status%TYPE;
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
                c_s_g5, c_c_g5);

        SELECT MAX(enrollment_id) INTO v_g5
        FROM   enrollments
        WHERE  student_id = c_s_g5 AND course_id = c_c_g5;

        SELECT enrollment_date, status INTO v_date, v_stat
        FROM   enrollments WHERE enrollment_id = v_g5;

        verdict('G5', TRUNC(v_date) = TRUNC(SYSDATE) AND v_stat = 'Active',
                'enrollment ' || v_g5 || ' inserted with date '
                || TO_CHAR(v_date, 'YYYY-MM-DD') || ' and status ' || v_stat);
    EXCEPTION WHEN OTHERS THEN
        verdict('G5', FALSE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G6: GPA too low for a 500-level course -> -20109
    ------------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
                c_s_lowgpa, c_c_500);
        verdict('G6', FALSE, 'no error raised, insert was accepted');
    EXCEPTION WHEN OTHERS THEN
        check_error('G6', trg_support_pkg.c_err_gpa_too_low, SQLCODE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G7: cascade (R7): Active -> Suspended drops the Active enrollments
    ------------------------------------------------------------------
    DECLARE
        v_before NUMBER; v_after NUMBER; v_rows NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_before FROM enrollments
        WHERE  student_id = c_s_suspend AND status = 'Active';

        UPDATE students SET status = 'Suspended' WHERE student_id = c_s_suspend;
        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*) INTO v_after FROM enrollments
        WHERE  student_id = c_s_suspend AND status = 'Active';

        verdict('G7', v_rows = 1 AND v_before - v_after = 1,
                'student updated: ' || v_rows || ' row; Active enrollments '
                || v_before || ' -> ' || v_after
                || ' (' || (v_before - v_after) || ' set to Dropped, spec: 1)');
    EXCEPTION WHEN OTHERS THEN
        verdict('G7', FALSE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G8: suspended student cannot enrol -> -20102
    ------------------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
                c_s_suspend, c_c_g8);
        verdict('G8', FALSE, 'no error raised, insert was accepted');
    EXCEPTION WHEN OTHERS THEN
        check_error('G8', trg_support_pkg.c_err_student_not_active, SQLCODE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G9: capacity = number of Active enrollments is allowed
    ------------------------------------------------------------------
    DECLARE
        v_act NUMBER; v_rows NUMBER;
    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = c_c_full;
        v_rows := SQL%ROWCOUNT;
        SELECT COUNT(*) INTO v_act FROM enrollments
        WHERE  course_id = c_c_full AND status = 'Active';
        verdict('G9', v_rows = 1,
                'max_students set to 3, allowed; Active enrollments now ' || v_act
                || ' (spec: 3)');
    EXCEPTION WHEN OTHERS THEN
        verdict('G9', FALSE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G10: course is full -> -20103, and the insert is undone
    ------------------------------------------------------------------
    DECLARE
        v_before NUMBER; v_after NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_before FROM enrollments
        WHERE  student_id = c_s_full AND course_id = c_c_full;
        BEGIN
            INSERT INTO enrollments (enrollment_id, student_id, course_id)
            VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
                    c_s_full, c_c_full);
            verdict('G10', FALSE, 'no error raised, insert was accepted');
        EXCEPTION WHEN OTHERS THEN
            check_error('G10', trg_support_pkg.c_err_course_full, SQLCODE, SQLERRM);
        END;
        SELECT COUNT(*) INTO v_after FROM enrollments
        WHERE  student_id = c_s_full AND course_id = c_c_full;
        verdict('G10b', v_after = v_before,
                'insert undone: rows for student/course ' || v_before || ' -> ' || v_after);
    END;

    ------------------------------------------------------------------
    -- G11: capacity below the Active count -> -20107
    ------------------------------------------------------------------
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = c_c_full;
        verdict('G11', FALSE, 'no error raised, update was accepted');
    EXCEPTION WHEN OTHERS THEN
        check_error('G11', trg_support_pkg.c_err_capacity_too_low, SQLCODE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G12: score is rounded and the grade derived (uses the G5 enrollment)
    ------------------------------------------------------------------
    DECLARE
        v_score enrollments.score%TYPE; v_grade enrollments.grade%TYPE;
    BEGIN
        IF v_g5 IS NULL THEN
            verdict('G12', FALSE, 'G5 enrollment was not created, test cannot run');
        ELSE
            UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5;
            SELECT score, grade INTO v_score, v_grade
            FROM   enrollments WHERE enrollment_id = v_g5;
            verdict('G12', v_score = 87.5 AND v_grade = 'B',
                    'stored score ' || v_score || ', grade ' || v_grade
                    || ' (spec: 87.5 / B)');
        END IF;
    EXCEPTION WHEN OTHERS THEN
        verdict('G12', FALSE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G13: score outside 0..100 -> -20104
    ------------------------------------------------------------------
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = c_e_score;
        verdict('G13', FALSE, 'no error raised, update was accepted');
    EXCEPTION WHEN OTHERS THEN
        check_error('G13', trg_support_pkg.c_err_invalid_score, SQLCODE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G14: grade changed without the score -> -20105
    -- 'A' is used as in the task; if the enrollment already has grade 'A'
    -- (no change), 'B' is used so that the grade really changes.
    ------------------------------------------------------------------
    DECLARE
        v_new_grade enrollments.grade%TYPE;
    BEGIN
        SELECT CASE WHEN grade = 'A' THEN 'B' ELSE 'A' END
        INTO   v_new_grade
        FROM   enrollments WHERE enrollment_id = c_e_score;

        UPDATE enrollments SET grade = v_new_grade WHERE enrollment_id = c_e_score;
        verdict('G14', FALSE, 'no error raised, update was accepted');
    EXCEPTION WHEN OTHERS THEN
        check_error('G14', trg_support_pkg.c_err_grade_change, SQLCODE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G15: delete a course that has enrollments -> -20106
    ------------------------------------------------------------------
    BEGIN
        DELETE FROM courses WHERE course_id = c_c_inuse;
        verdict('G15', FALSE, 'no error raised, delete was accepted');
    EXCEPTION WHEN OTHERS THEN
        check_error('G15', trg_support_pkg.c_err_course_in_use, SQLCODE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- G16: maintenance mode ON, DELETE rejected, mode OFF again -> -20108
    ------------------------------------------------------------------
    DECLARE
        v_code PLS_INTEGER; v_errm VARCHAR2(4000);
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        DELETE FROM enrollments WHERE enrollment_id = c_e_maint;
        trg_support_pkg.set_maintenance_mode(FALSE);
        verdict('G16', FALSE, 'no error raised, delete was accepted');
    EXCEPTION WHEN OTHERS THEN
        v_code := SQLCODE;
        v_errm := SQLERRM;
        trg_support_pkg.set_maintenance_mode(FALSE);   -- never leave it ON
        check_error('G16', trg_support_pkg.c_err_maintenance_mode, v_code, v_errm);
    END;

    ------------------------------------------------------------------
    -- G17: audit rows of this run, by action
    ------------------------------------------------------------------
    DECLARE
        v_i NUMBER; v_u NUMBER; v_d NUMBER;
    BEGIN
        SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
               COUNT(CASE WHEN action = 'U' THEN 1 END),
               COUNT(CASE WHEN action = 'D' THEN 1 END)
        INTO   v_i, v_u, v_d
        FROM   enrollment_audit
        WHERE  changed_at >= v_start;

        verdict('G17', v_i = 1 AND v_u = 73 AND v_d = 0,
                'I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d
                || ' (spec: I = 1, U = 73, D = 0)');
    EXCEPTION WHEN OTHERS THEN
        verdict('G17', FALSE, SQLERRM);
    END;

    ------------------------------------------------------------------
    -- Audit report (before the ROLLBACK, while the audit rows exist)
    ------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));
    report_pkg.audit_report(v_start);
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));

    ------------------------------------------------------------------
    -- ROLLBACK and G18: the data is back to its original state
    ------------------------------------------------------------------
    ROLLBACK;
    trg_support_pkg.set_maintenance_mode(FALSE);

    DECLARE
        v_enr1 NUMBER; v_stu1 NUMBER; v_max1 NUMBER; v_aud1 NUMBER; v_jane NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_enr1 FROM enrollments;
        SELECT COUNT(*) INTO v_stu1 FROM students;
        SELECT max_students INTO v_max1 FROM courses WHERE course_id = c_c_full;
        SELECT COUNT(*) INTO v_aud1 FROM enrollment_audit;
        SELECT COUNT(*) INTO v_jane FROM students WHERE email = 'jane.doe@email.com';

        verdict('G18a', v_enr1 = v_enr0, 'enrollments ' || v_enr1 || ' (start ' || v_enr0 || ', spec 75)');
        verdict('G18b', v_stu1 = v_stu0, 'students ' || v_stu1 || ' (start ' || v_stu0 || ', spec 50)');
        verdict('G18c', v_max1 = v_max0, 'course ' || c_c_full || ' max_students ' || v_max1
                                         || ' (start ' || v_max0 || ', spec 35)');
        verdict('G18d', v_aud1 = v_aud0, 'audit rows ' || v_aud1 || ' (start ' || v_aud0 || ', spec 0)');
        verdict('G18e', v_jane = 0,      'test student Jane Doe is gone');
        verdict('G18f', hash_enr = v_henr0 AND hash_stu = v_hstu0,
                'row fingerprints of ENROLLMENTS and STUDENTS equal the start state');
        verdict('G18g', mismatches = v_mis0,
                'grade mismatches back to ' || mismatches || ' (start ' || v_mis0 || ')');
    END;

    DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));
    DBMS_OUTPUT.PUT_LINE('Result: ' || v_pass || ' PASS, ' || v_fail || ' FAIL');
EXCEPTION
    WHEN OTHERS THEN
        trg_support_pkg.set_maintenance_mode(FALSE);
        ROLLBACK;
        RAISE;
END;
/

-- Proof with plain SQL after the ROLLBACK (expected: 75 / 50 / 35 / 0)
SELECT (SELECT COUNT(*) FROM enrollments)                                AS enrollments,
       (SELECT COUNT(*) FROM students)                                   AS students,
       (SELECT max_students FROM courses WHERE course_id = 115)          AS course_115_seats,
       (SELECT COUNT(*) FROM enrollment_audit)                           AS audit_rows
FROM   dual;



-- 5.2 trigger_management.sql


SET LINESIZE 200
SET PAGESIZE 50
COLUMN trigger_name     FORMAT A32
COLUMN table_name       FORMAT A12
COLUMN trigger_type     FORMAT A18
COLUMN triggering_event FORMAT A28
COLUMN status           FORMAT A9
COLUMN object_status    FORMAT A9

SELECT t.trigger_name,
       t.table_name,
       t.trigger_type,
       t.triggering_event,
       t.status,
       o.status AS object_status
FROM   user_triggers t
JOIN   user_objects  o ON  o.object_name = t.trigger_name
                       AND o.object_type = 'TRIGGER'
WHERE  t.trigger_name LIKE 'TRG\_%' ESCAPE '\'
ORDER  BY t.table_name, t.trigger_name;



--disables trg_enrollments_audit, 

SET AUTOCOMMIT OFF
SET FEEDBACK ON
WHENEVER SQLERROR CONTINUE          -- so that the final ENABLE always runs

-- Status of the trigger before the test (expect ENABLED)
SELECT trigger_name, status
FROM   user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';

-- Audit rows before the test
COLUMN before_enr NEW_VALUE v_before_enr NOPRINT
COLUMN before_all NEW_VALUE v_before_all NOPRINT
SELECT (SELECT COUNT(*) FROM enrollment_audit WHERE enrollment_id = 1) AS before_enr,
       (SELECT COUNT(*) FROM enrollment_audit)                          AS before_all
FROM   dual;

-- 1. Disable the trigger (DDL: it commits first, so nothing is pending here)
ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status
FROM   user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';       -- expect DISABLED

-- 2. The test update (expect "1 row updated.")
UPDATE enrollments SET score = score WHERE enrollment_id = 1;

-- 3. Prove with SQL that no audit row was written
SELECT &v_before_enr AS enr_1_audit_rows_before,
       (SELECT COUNT(*) FROM enrollment_audit WHERE enrollment_id = 1) AS enr_1_audit_rows_after,
       &v_before_all AS all_audit_rows_before,
       (SELECT COUNT(*) FROM enrollment_audit)                          AS all_audit_rows_after,
       CASE WHEN (SELECT COUNT(*) FROM enrollment_audit) = &v_before_all
            THEN 'PASS - no audit row written'
            ELSE 'FAIL - an audit row was written' END                  AS result
FROM   dual;

-- 4. Undo the update
ROLLBACK;

-- 5. Enable the trigger again (also runs if an earlier step failed)
ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status
FROM   user_triggers
WHERE  trigger_name = 'TRG_ENROLLMENTS_AUDIT';     

-- Part 3: health check and rerun of the Phase 0 baseline

SET LINESIZE 200
SET PAGESIZE 50
SET FEEDBACK ON
COLUMN object_name FORMAT A32
COLUMN object_type FORMAT A14
COLUMN enabled     FORMAT A10
COLUMN valid       FORMAT A10

-- 3a. Every trigger: ENABLED and VALID
SELECT t.trigger_name  AS object_name,
       'TRIGGER'       AS object_type,
       t.status        AS enabled,
       o.status        AS valid
FROM   user_triggers t
JOIN   user_objects  o ON  o.object_name = t.trigger_name
                       AND o.object_type = 'TRIGGER'
WHERE  t.trigger_name LIKE 'TRG\_%' ESCAPE '\'
ORDER  BY t.trigger_name;

-- 3b. The packages: specification and body must be VALID
--     (packages have no ENABLED/DISABLED state)
SELECT object_name, object_type, status AS valid
FROM   user_objects
WHERE  object_name IN ('TRG_SUPPORT_PKG', 'REG_UTIL_PKG', 'REPORT_PKG')
AND    object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER  BY object_name, object_type;

-- 3c. One-line verdict (expect 8 triggers, 0 problems)
SELECT (SELECT COUNT(*) FROM user_triggers
        WHERE trigger_name LIKE 'TRG\_%' ESCAPE '\')                    AS triggers_found,
       (SELECT COUNT(*) FROM user_triggers t
        JOIN   user_objects o ON o.object_name = t.trigger_name
                             AND o.object_type = 'TRIGGER'
        WHERE  t.trigger_name LIKE 'TRG\_%' ESCAPE '\'
        AND   (t.status <> 'ENABLED' OR o.status <> 'VALID'))           AS trigger_problems,
       (SELECT COUNT(*) FROM user_objects
        WHERE  object_name IN ('TRG_SUPPORT_PKG','REG_UTIL_PKG','REPORT_PKG')
        AND    object_type IN ('PACKAGE','PACKAGE BODY')
        AND    status <> 'VALID')                                       AS package_problems
FROM   dual;

-- 3d. Compilation errors, if any (expect "no rows selected")
SELECT name, type, line, text
FROM   user_errors
WHERE  name LIKE 'TRG\_%' ESCAPE '\' OR name IN ('REG_UTIL_PKG','REPORT_PKG')
ORDER  BY name, type, sequence;

-- 3e. The three Phase 0 baseline queries, identical to the first run
SPOOL final_grade_mismatches.txt
SELECT x.enrollment_id, x.student_name, x.course_code,
       x.score, x.stored_grade, x.correct_grade
FROM (
    SELECT e.enrollment_id,
           s.first_name || ' ' || s.last_name AS student_name,
           c.course_code,
           e.score,
           e.grade AS stored_grade,
           CASE WHEN e.score >= 90 THEN 'A'      -- use the SAME R5 bands as in 0.1
                WHEN e.score >= 80 THEN 'B'
                WHEN e.score >= 70 THEN 'C'
                WHEN e.score >= 60 THEN 'D'
                ELSE 'F' END AS correct_grade
    FROM   enrollments e
    JOIN   students    s ON s.student_id = e.student_id
    JOIN   courses     c ON c.course_id  = e.course_id
    WHERE  e.score IS NOT NULL
) x
WHERE  x.stored_grade IS NULL OR x.stored_grade <> x.correct_grade
ORDER  BY x.enrollment_id;
SPOOL OFF

SPOOL final_capacity_check.txt
SELECT c.course_id, c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER  BY c.course_code;
SPOOL OFF

SPOOL final_formatting_check.txt
SELECT s.student_id, s.first_name, s.last_name, s.email,
       CASE WHEN s.email      <> LOWER(s.email)        THEN 'EMAIL'      END AS email_issue,
       CASE WHEN s.first_name <> INITCAP(s.first_name) THEN 'FIRST_NAME' END AS first_name_issue,
       CASE WHEN s.last_name  <> INITCAP(s.last_name)  THEN 'LAST_NAME'  END AS last_name_issue
FROM   students s
WHERE  s.email      <> LOWER(s.email)
   OR  s.first_name <> INITCAP(s.first_name)
   OR  s.last_name  <> INITCAP(s.last_name)
ORDER  BY s.student_id;
SPOOL OFF

-- 3f. Row counts for the README table (baseline vs. end of project)
SELECT 'Grade mismatches (R5)' AS baseline_query,
       (SELECT COUNT(*) FROM enrollments WHERE score IS NOT NULL
        AND (grade IS NULL OR grade <> CASE WHEN score >= 90 THEN 'A'
                                            WHEN score >= 80 THEN 'B'
                                            WHEN score >= 70 THEN 'C'
                                            WHEN score >= 60 THEN 'D'
                                            ELSE 'F' END)) AS rows_now
FROM   dual
UNION ALL
SELECT 'Capacity check',
       (SELECT COUNT(*) FROM (SELECT c.course_id
                              FROM courses c JOIN enrollments e ON e.course_id = c.course_id
                              WHERE e.status = 'Active'
                              GROUP BY c.course_id, c.max_students
                              HAVING COUNT(*) > c.max_students))
FROM   dual
UNION ALL
SELECT 'Formatting check',
       (SELECT COUNT(*) FROM students
        WHERE email <> LOWER(email) OR first_name <> INITCAP(first_name)
           OR last_name <> INITCAP(last_name))
FROM   dual;


--=================================================================

--END OF REPORT

--=================================================================

