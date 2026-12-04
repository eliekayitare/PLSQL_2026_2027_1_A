SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 0.1: Log table and sequence (kept if they already exist)
-- Purpose : makes sure REGISTRAR_LOG and REGISTRAR_LOG_SEQ exist, without touching
--           the ones built in Assignment 4
-- Rules   : R8
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- USER_TABLES and USER_SEQUENCES are checked first; EXECUTE IMMEDIATE creates an object
-- only when it is missing, so the script works on a fresh database and on yours.
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'REGISTRAR_LOG';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[CREATE TABLE registrar_log (
            log_id      NUMBER         PRIMARY KEY,
            action      VARCHAR2(30)   NOT NULL,
            student_id  NUMBER,
            course_id   NUMBER,
            details     VARCHAR2(400),
            logged_by   VARCHAR2(30)   DEFAULT USER,
            logged_at   DATE           DEFAULT SYSDATE,
            CONSTRAINT chk_registrar_action
                CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
        )]';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept as it is');
    END IF;

    SELECT COUNT(*) INTO v_count FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept as it is');
    END IF;
END;
/


-- ===========================================
-- PHASE 0.2 (a): Tuition baseline
-- Purpose : Active enrollments, credits and tuition (R10) of students 1001 to 1010
-- Rules   : R10
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- Both joins are LEFT joins and the Active condition sits in the ON clause, so a student
-- without Active enrollments still appears, with 0 enrollments, 0 credits and 0 tuition.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.enrollment_id)             AS active_enrollments,
       NVL(SUM(c.credits), 0)             AS total_credits,
       NVL(SUM(c.credits), 0) * 150000    AS tuition_rwf
FROM   students s
LEFT JOIN enrollments e
       ON e.student_id = s.student_id
      AND e.status = 'Active'
LEFT JOIN courses c
       ON c.course_id = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;

-- ===========================================
-- PHASE 0.2 (b): Grade distribution of the Computer Science courses
-- Purpose : number of A, B, C, D, F scores (R6) and ungraded enrollments per course
-- Rules   : R6
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The letter is worked out from the score with CASE, never read from the stored grade.
-- Each SUM(CASE ...) counts one band; the ungraded count needs the enrollment to exist
-- (e.enrollment_id IS NOT NULL) so that a course with no enrollments shows 0.
SELECT c.course_code,
       SUM(CASE WHEN e.score >= 90                   THEN 1 ELSE 0 END) AS a_count,
       SUM(CASE WHEN e.score >= 80 AND e.score < 90  THEN 1 ELSE 0 END) AS b_count,
       SUM(CASE WHEN e.score >= 70 AND e.score < 80  THEN 1 ELSE 0 END) AS c_count,
       SUM(CASE WHEN e.score >= 60 AND e.score < 70  THEN 1 ELSE 0 END) AS d_count,
       SUM(CASE WHEN e.score < 60                    THEN 1 ELSE 0 END) AS f_count,
       SUM(CASE WHEN e.score IS NULL AND e.enrollment_id IS NOT NULL THEN 1 ELSE 0 END) AS ungraded
FROM   courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
WHERE  c.department = 'Computer Science'
GROUP BY c.course_id, c.course_code
ORDER BY c.course_code;

-- ===========================================
-- PHASE 0.2 (c): Current objects
-- Purpose : the standalone functions and procedures that the packages will replace
-- Rules   : none (information only)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;
