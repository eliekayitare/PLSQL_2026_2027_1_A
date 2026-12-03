 File: 01_setup_and_baseline.sql
-- Phase 0: ENROLLMENT_AUDIT table/sequence and pre-trigger data baseline
-- ============================================================================
murisa francine
ID:20252SEN235
SET SERVEROUTPUT ON;

-- 0.1 
DECLARE
    v_cnt NUMBER := 0;
BEGIN
    SELECT COUNT(*)
    INTO v_cnt
    FROM user_tables
    WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_cnt = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE enrollment_audit (
                audit_id      NUMBER PRIMARY KEY,
                enrollment_id NUMBER,
                student_id    NUMBER,
                course_id     NUMBER,
                action        CHAR(1) NOT NULL CHECK (action IN ('I', 'U', 'D')),
                old_status    VARCHAR2(20),
                new_status    VARCHAR2(20),
                old_score     NUMBER(5,2),
                new_score     NUMBER(5,2),
                old_grade     VARCHAR2(2),
                new_grade     VARCHAR2(2),
                changed_by    VARCHAR2(30) DEFAULT USER NOT NULL,
                changed_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
            )
        ]';
    END IF;

    SELECT COUNT(*)
    INTO v_cnt
    FROM user_sequences
    WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_cnt = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE';
    END IF;
END;
/

-- 0.2 Query 1: Grade mismatches on graded enrollments
SELECT
    e.enrollment_id,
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
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c  ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, '!') <> CASE
      WHEN e.score >= 90 THEN 'A'
      WHEN e.score >= 80 THEN 'B'
      WHEN e.score >= 70 THEN 'C'
      WHEN e.score >= 60 THEN 'D'
      ELSE 'F'
  END
ORDER BY e.enrollment_id;

-- 0.2 Query 2: Capacity check (Active enrollments > max_students)
SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_count
FROM courses c
JOIN enrollments e
  ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

-- 0.2 Query 3
SELECT
    student_id,
    first_name,
    last_name,
    email,
    status
FROM students
WHERE first_name <> INITCAP(first_name)
   OR last_name  <> INITCAP(last_name)
   OR (email IS NOT NULL AND email <> LOWER(email))
ORDER BY student_id;


