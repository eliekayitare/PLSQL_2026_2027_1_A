-- =====================================================================
-- FILE    : 01_setup_and_baseline.sql            (Phase 0)
-- Purpose : 0.1 create ENROLLMENT_AUDIT and ENROLLMENT_AUDIT_SEQ
--           0.2 SQL baseline: how clean is the data BEFORE any trigger
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 0.1 Audit table and sequence (created only if missing, so the script
--     can be run again without errors)
-- old/new status, score and grade use the same types as ENROLLMENTS:
--   status VARCHAR2(20), score NUMBER, grade VARCHAR2(2)
-- ---------------------------------------------------------------------
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM   user_tables
    WHERE  table_name = 'ENROLLMENT_AUDIT';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE enrollment_audit (
                audit_id      NUMBER        CONSTRAINT enrollment_audit_pk PRIMARY KEY,
                enrollment_id NUMBER,
                student_id    NUMBER,
                course_id     NUMBER,
                action        CHAR(1)       NOT NULL
                              CONSTRAINT enrollment_audit_action_ck
                              CHECK (action IN ('I', 'U', 'D')),
                old_status    VARCHAR2(20),
                new_status    VARCHAR2(20),
                old_score     NUMBER,
                new_score     NUMBER,
                old_grade     VARCHAR2(2),
                new_grade     VARCHAR2(2),
                changed_by    VARCHAR2(30)  DEFAULT USER,
                changed_at    TIMESTAMP     DEFAULT SYSTIMESTAMP
            )]';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists - kept.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM   user_sequences
    WHERE  sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists - kept.');
    END IF;
END;
/

-- Structure of the new table
SELECT column_name, data_type, data_length, nullable, data_default
FROM   user_tab_columns
WHERE  table_name = 'ENROLLMENT_AUDIT'
ORDER  BY column_id;

-- ---------------------------------------------------------------------
-- 0.2 (a) Grade mismatches: graded enrollments whose stored grade is not
--         the grade rule R5 gives for the score
-- ---------------------------------------------------------------------
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name           AS student_name,
       c.course_code,
       e.score,
       e.grade                                      AS stored_grade,
       CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE 'F'
       END                                          AS correct_grade
FROM   enrollments e
       JOIN students s ON s.student_id = e.student_id
       JOIN courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '-') <> CASE
                                WHEN e.score >= 90 THEN 'A'
                                WHEN e.score >= 80 THEN 'B'
                                WHEN e.score >= 70 THEN 'C'
                                WHEN e.score >= 60 THEN 'D'
                                ELSE 'F'
                            END
ORDER  BY e.enrollment_id;

-- ---------------------------------------------------------------------
-- 0.2 (b) Capacity check: courses with more Active enrollments than seats
--         (an empty result means no course is over capacity)
-- ---------------------------------------------------------------------
SELECT c.course_code,
       c.max_students,
       COUNT(*)            AS active_enrollments
FROM   courses c
       JOIN enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER  BY c.course_code;

-- ---------------------------------------------------------------------
-- 0.2 (c) Formatting check: e-mail not in lower case, or names not in
--         proper case (or with extra spaces)
-- ---------------------------------------------------------------------
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(TRIM(first_name))
   OR  last_name  <> INITCAP(TRIM(last_name))
ORDER  BY student_id;

-- Row counts of the three baseline queries (record these in the README)
SELECT
   (SELECT COUNT(*)
    FROM   enrollments e
    WHERE  e.score IS NOT NULL
    AND    NVL(e.grade, '-') <> CASE WHEN e.score >= 90 THEN 'A'
                                     WHEN e.score >= 80 THEN 'B'
                                     WHEN e.score >= 70 THEN 'C'
                                     WHEN e.score >= 60 THEN 'D'
                                     ELSE 'F' END)               AS grade_mismatches,
   (SELECT COUNT(*) FROM (
        SELECT c.course_id
        FROM   courses c JOIN enrollments e ON e.course_id = c.course_id
        WHERE  e.status = 'Active'
        GROUP  BY c.course_id, c.max_students
        HAVING COUNT(*) > c.max_students))                       AS courses_over_capacity,
   (SELECT COUNT(*)
    FROM   students
    WHERE  email      <> LOWER(email)
       OR  first_name <> INITCAP(TRIM(first_name))
       OR  last_name  <> INITCAP(TRIM(last_name)))               AS badly_formatted_students
FROM dual;
