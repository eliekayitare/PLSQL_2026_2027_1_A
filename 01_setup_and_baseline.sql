-- =====================================================================
-- Assignment 5 - Script 01: Setup and SQL Baseline (Phase 0)
-- Author : Shumbusho Benjamin B | ID: 28841
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 0.1 REGISTRAR_LOG and REGISTRAR_LOG_SEQ
-- Reuses objects from Assignment 4 if they already exist, or creates
-- them on a clean schema. Dynamic SQL is required here because DDL
-- statements cannot execute directly inside PL/SQL and referencing
-- non-existent tables statically would prevent compilation.
-- ---------------------------------------------------------------------
DECLARE
    v_count  NUMBER;
    v_start  NUMBER;
BEGIN
    -- Create REGISTRAR_LOG if it is not already present
    SELECT COUNT(*)
    INTO   v_count
    FROM   user_tables
    WHERE  table_name = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE registrar_log (
                log_id      NUMBER        CONSTRAINT pk_registrar_log PRIMARY KEY,
                action      VARCHAR2(30)  NOT NULL
                            CONSTRAINT ck_registrar_log_action
                            CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                                              'SCORE_REJECTED', 'GPA_UPDATE')),
                student_id  NUMBER,
                course_id   NUMBER,
                details     VARCHAR2(400),
                logged_by   VARCHAR2(30)  DEFAULT USER,
                logged_at   DATE          DEFAULT SYSDATE
            )]';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept.');
    END IF;

    -- Create REGISTRAR_LOG_SEQ after any existing log_id values
    SELECT COUNT(*)
    INTO   v_count
    FROM   user_sequences
    WHERE  sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'SELECT NVL(MAX(log_id), 0) + 1 FROM registrar_log'
            INTO v_start;
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH '
                          || v_start || ' INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created, starting at ' || v_start || '.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept.');
    END IF;
END;
/

-- Confirm table structure, constraints, and sequence setup
SELECT column_name, data_type, data_length, nullable, data_default
FROM   user_tab_columns
WHERE  table_name = 'REGISTRAR_LOG'
ORDER  BY column_id;

SELECT constraint_name, constraint_type, search_condition
FROM   user_constraints
WHERE  table_name = 'REGISTRAR_LOG';

SELECT sequence_name, last_number
FROM   user_sequences
WHERE  sequence_name = 'REGISTRAR_LOG_SEQ';


-- =====================================================================
-- 0.2 SQL Baseline (for comparison with the upcoming PL/SQL packages)
-- =====================================================================
-- Tuition for students 1001-1010 (R10: 150,000 per credit, Active enrollments only).
-- Filtering status = 'Active' inside the ON clause keeps students with zero
-- active enrollments in the result set via the LEFT JOIN.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name       AS full_name,
       COUNT(e.enrollment_id)                   AS active_enrollments,
       NVL(SUM(c.credits), 0)                   AS total_credits,
       NVL(SUM(c.credits), 0) * 150000          AS tuition
FROM   students s
       LEFT JOIN enrollments e
              ON  e.student_id = s.student_id
              AND e.status     = 'Active'
       LEFT JOIN courses c
              ON  c.course_id  = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1010
GROUP  BY s.student_id, s.first_name, s.last_name
ORDER  BY s.student_id;

-- Grade distribution for Computer Science courses (R6), computed from
-- numeric scores rather than any stored grade column. Any enrollment
-- without a score is counted as ungraded.
SELECT c.course_code,
       SUM(CASE WHEN e.score >= 90                    THEN 1 ELSE 0 END) AS a_count,
       SUM(CASE WHEN e.score >= 80 AND e.score < 90   THEN 1 ELSE 0 END) AS b_count,
       SUM(CASE WHEN e.score >= 70 AND e.score < 80   THEN 1 ELSE 0 END) AS c_count,
       SUM(CASE WHEN e.score >= 60 AND e.score < 70   THEN 1 ELSE 0 END) AS d_count,
       SUM(CASE WHEN e.score <  60                    THEN 1 ELSE 0 END) AS f_count,
       COUNT(e.enrollment_id) - COUNT(e.score)                           AS ungraded
FROM   courses c
       LEFT JOIN enrollments e ON e.course_id = c.course_id
WHERE  c.department = 'Computer Science'
GROUP  BY c.course_code
ORDER  BY c.course_code;

-- Standalone functions and procedures currently in the schema before packaging
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;
