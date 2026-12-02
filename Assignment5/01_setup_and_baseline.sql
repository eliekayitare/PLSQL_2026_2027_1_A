-- =====================================================================
-- FILE    : 01_setup_and_baseline.sql            (Phase 0)
-- Purpose : 0.1 create REGISTRAR_LOG / sequences only if missing
--           0.2 SQL baseline queries used to verify the packages later
-- Author  : MUTAMU KEZA Belinda | ID: 28774
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 0.1 Log table, log sequence and enrollment sequence (only if missing).
-- Static SQL against a table that may not exist would not compile, so
-- every statement that touches REGISTRAR_LOG here uses EXECUTE IMMEDIATE.
-- ---------------------------------------------------------------------
DECLARE
    v_count NUMBER;
    v_start NUMBER;
BEGIN
    -- REGISTRAR_LOG
    SELECT COUNT(*) INTO v_count
    FROM   user_tables
    WHERE  table_name = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE registrar_log (
                log_id      NUMBER        CONSTRAINT registrar_log_pk PRIMARY KEY,
                action      VARCHAR2(30)  NOT NULL
                            CONSTRAINT registrar_log_action_ck
                            CHECK (action IN ('ENROLL','ENROLL_REJECTED','SCORE',
                                              'SCORE_REJECTED','GPA_UPDATE')),
                student_id  NUMBER,
                course_id   NUMBER,
                details     VARCHAR2(400),
                logged_by   VARCHAR2(128) DEFAULT USER,
                logged_at   DATE          DEFAULT SYSDATE
            )]';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept.');
    END IF;

    -- REGISTRAR_LOG_SEQ (starts after the highest existing log_id)
    SELECT COUNT(*) INTO v_count
    FROM   user_sequences
    WHERE  sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'SELECT NVL(MAX(log_id), 0) + 1 FROM registrar_log'
            INTO v_start;
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH '
                          || v_start || ' INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created, starts at ' || v_start);
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept.');
    END IF;

    -- ENROLLMENT_SEQ: ids for new enrollments (already exists from earlier
    -- assignments; created here only on a database that does not have it)
    SELECT COUNT(*) INTO v_count
    FROM   user_sequences
    WHERE  sequence_name = 'ENROLLMENT_SEQ';

    EXECUTE IMMEDIATE 'SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments'
        INTO v_start;

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_seq START WITH '
                          || v_start || ' INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_SEQ created, starts at ' || v_start);
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_SEQ already exists - kept.');
        -- safety check: the next value must be above every existing id
        SELECT last_number INTO v_count
        FROM   user_sequences
        WHERE  sequence_name = 'ENROLLMENT_SEQ';
        IF v_count < v_start THEN
            DBMS_OUTPUT.PUT_LINE('WARNING: ENROLLMENT_SEQ (' || v_count
                || ') is behind MAX(enrollment_id)+1 (' || v_start || ').');
        END IF;
    END IF;
END;
/

-- ---------------------------------------------------------------------
-- 0.2 (a) Tuition baseline, students 1001-1010.
-- LEFT JOINs keep students with no Active enrollments (they show 0).
-- ---------------------------------------------------------------------
SELECT s.student_id,
       s.first_name || ' ' || s.last_name      AS full_name,
       COUNT(c.course_id)                      AS active_enrollments,
       NVL(SUM(c.credits), 0)                  AS total_credits,
       NVL(SUM(c.credits), 0) * 150000         AS tuition
FROM   students s
       LEFT JOIN enrollments e
              ON e.student_id = s.student_id
             AND e.status     = 'Active'
       LEFT JOIN courses c
              ON c.course_id  = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1010
GROUP  BY s.student_id, s.first_name, s.last_name
ORDER  BY s.student_id;

-- ---------------------------------------------------------------------
-- 0.2 (b) Grade distribution per Computer Science course (rule R6),
-- calculated from the score with CASE, not from the stored grade.
-- ---------------------------------------------------------------------
SELECT c.course_code,
       SUM(CASE WHEN e.score >= 90                 THEN 1 ELSE 0 END) AS a_count,
       SUM(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 ELSE 0 END) AS b_count,
       SUM(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 ELSE 0 END) AS c_count,
       SUM(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 ELSE 0 END) AS d_count,
       SUM(CASE WHEN e.score <  60                 THEN 1 ELSE 0 END) AS f_count,
       SUM(CASE WHEN e.enrollment_id IS NOT NULL
                 AND e.score IS NULL               THEN 1 ELSE 0 END) AS ungraded
FROM   courses c
       LEFT JOIN enrollments e ON e.course_id = c.course_id
WHERE  c.department = 'Computer Science'
GROUP  BY c.course_code
ORDER  BY c.course_code;

-- ---------------------------------------------------------------------
-- 0.2 (c) Current standalone objects (to be replaced by the packages)
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status, last_ddl_time
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;
