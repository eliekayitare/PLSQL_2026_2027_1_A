-- =============================================================================
-- FILE: 01_setup_and_baseline.sql
-- Phase 0: Create ENROLLMENT_AUDIT and ENROLLMENT_AUDIT_SEQ, and run baseline
-- Author: Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK ON

DECLARE
    v_count PLS_INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_count
      FROM user_tables
     WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'~
            CREATE TABLE enrollment_audit (
                audit_id      NUMBER        NOT NULL,
                enrollment_id NUMBER,
                student_id    NUMBER,
                course_id     NUMBER,
                action        CHAR(1)       NOT NULL,
                old_status    VARCHAR2(20),
                new_status    VARCHAR2(20),
                old_score     NUMBER(5,2),
                new_score     NUMBER(5,2),
                old_grade     VARCHAR2(2),
                new_grade     VARCHAR2(2),
                changed_by    VARCHAR2(30)  DEFAULT USER NOT NULL,
                changed_at    TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
                CONSTRAINT enrollment_audit_pk PRIMARY KEY (audit_id),
                CONSTRAINT enrollment_audit_action_ck CHECK (action IN ('I', 'U', 'D'))
            )
        ~';
    END IF;

    SELECT COUNT(*) INTO v_count
      FROM user_sequences
     WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE';
    END IF;
END;
/

PROMPT === 1. Grade mismatches before triggers ===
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
           WHEN e.score IS NOT NULL THEN 'F'
       END AS correct_grade
  FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses c  ON c.course_id  = e.course_id
 WHERE e.score IS NOT NULL
   AND NVL(e.grade, '#') <> CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE 'F'
       END
 ORDER BY e.enrollment_id;

PROMPT === 2. Courses over active capacity before triggers (empty is valid) ===
SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments
  FROM courses c
  LEFT JOIN enrollments e ON e.course_id = c.course_id
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(CASE WHEN e.status = 'Active' THEN 1 END) > c.max_students;

PROMPT === 3. Student formatting problems before triggers ===
SELECT student_id,
       first_name,
       last_name,
       email
  FROM students
 WHERE email <> LOWER(email)
    OR first_name <> INITCAP(TRIM(first_name))
    OR last_name  <> INITCAP(TRIM(last_name))
 ORDER BY student_id;