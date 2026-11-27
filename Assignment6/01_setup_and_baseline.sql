-- ===========================================
-- FILE    : 01_setup_and_baseline.sql
-- Phase 0 : Setup and SQL Baseline
-- Student : Melissa | ID: 28478
-- ===========================================
-- Creates ENROLLMENT_AUDIT table and sequence,
-- then runs 3 baseline queries before any
-- trigger exists.
-- ===========================================

SET SERVEROUTPUT ON


-- ===========================================
-- 0.1  ENROLLMENT_AUDIT table and sequence
-- Student: Melissa | ID: 28478
-- ===========================================

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
      FROM user_tables WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE enrollment_audit (
                audit_id        NUMBER          PRIMARY KEY,
                enrollment_id   NUMBER,
                student_id      NUMBER,
                course_id       NUMBER,
                action          CHAR(1)         NOT NULL,
                old_status      VARCHAR2(20),
                new_status      VARCHAR2(20),
                old_score       NUMBER,
                new_score       NUMBER,
                old_grade       VARCHAR2(2),
                new_grade       VARCHAR2(2),
                changed_by      VARCHAR2(30)    DEFAULT USER,
                changed_at      TIMESTAMP       DEFAULT SYSTIMESTAMP,
                CONSTRAINT chk_audit_action CHECK (action IN (''I'',''U'',''D''))
            )';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists - kept as is.');
    END IF;

    SELECT COUNT(*) INTO v_count
      FROM user_sequences WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists - kept as is.');
    END IF;
END;
/


-- ===========================================
-- 0.2(a)  Grade Mismatches Baseline
-- Student: Melissa | ID: 28478
-- ===========================================
-- Every graded enrollment whose stored grade
-- does not match the grade that rule R6 gives
-- for its score (calculated with CASE).

PROMPT === 0.2(a) Grade Mismatches ===

SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name       AS student_name,
    c.course_code,
    e.score,
    e.grade                                  AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE                    'F'
    END                                      AS correct_grade
FROM   enrollments e
JOIN   students    s ON s.student_id = e.student_id
JOIN   courses     c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
  AND  e.grade <>
       CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE                    'F'
       END
ORDER BY e.enrollment_id;


-- ===========================================
-- 0.2(b)  Capacity Check Baseline
-- Student: Melissa | ID: 28478
-- ===========================================
-- Every course whose number of Active
-- enrollments exceeds max_students.
-- An empty result means no overcrowding exists.

PROMPT === 0.2(b) Capacity Check ===

SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM   courses c
JOIN   enrollments e
    ON e.course_id = c.course_id
   AND e.status    = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;


-- ===========================================
-- 0.2(c)  Formatting Check Baseline
-- Student: Melissa | ID: 28478
-- ===========================================
-- Every student whose email is not all lower
-- case or whose first/last name is not in
-- proper (title) case.

PROMPT === 0.2(c) Formatting Check ===

SELECT
    student_id,
    first_name,
    last_name,
    email,
    CASE WHEN first_name <> INITCAP(first_name) THEN 'first_name ' ELSE '' END ||
    CASE WHEN last_name  <> INITCAP(last_name)  THEN 'last_name '  ELSE '' END ||
    CASE WHEN email      <> LOWER(email)         THEN 'email'       ELSE '' END
        AS issues
FROM   students
WHERE  first_name <> INITCAP(first_name)
    OR last_name  <> INITCAP(last_name)
    OR email      <> LOWER(email)
ORDER BY student_id;
