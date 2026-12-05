SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 0.1: ENROLLMENT_AUDIT table and sequence
-- Purpose : creates the audit table filled by trigger trg_enrollments_audit
-- Rules   : R7
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The table and sequence are created only when they are missing, so the script can be
-- run again without errors. There is no foreign key to ENROLLMENTS on purpose: an audit
-- row must survive when its enrollment is deleted.
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'ENROLLMENT_AUDIT';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[CREATE TABLE enrollment_audit (
            audit_id       NUMBER         PRIMARY KEY,
            enrollment_id  NUMBER,
            student_id     NUMBER,
            course_id      NUMBER,
            action         CHAR(1)        NOT NULL,
            old_status     VARCHAR2(20),
            new_status     VARCHAR2(20),
            old_score      NUMBER(5,2),
            new_score      NUMBER(5,2),
            old_grade      VARCHAR2(2),
            new_grade      VARCHAR2(2),
            changed_by     VARCHAR2(30)   DEFAULT USER,
            changed_at     TIMESTAMP      DEFAULT SYSTIMESTAMP,
            CONSTRAINT chk_enrollment_audit_action CHECK (action IN ('I', 'U', 'D'))
        )]';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists - kept as it is');
    END IF;

    SELECT COUNT(*) INTO v_count FROM user_sequences WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists - kept as it is');
    END IF;
END;
/

- ===========================================
-- PHASE 0.2 (a): Grade mismatches
-- Purpose : graded enrollments whose stored grade differs from the grade R5 gives
-- Rules   : R5
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The correct grade is calculated with a CASE expression. It sits in an inline view so the
-- outer WHERE can compare it with the stored grade (a column alias cannot be used in WHERE).
-- NVL treats a missing grade on a graded enrollment as a mismatch too.
SELECT m.enrollment_id,
       m.student_name,
       m.course_code,
       m.score,
       m.stored_grade,
       m.correct_grade
FROM  (SELECT e.enrollment_id,
              s.first_name || ' ' || s.last_name AS student_name,
              c.course_code,
              e.score,
              e.grade AS stored_grade,
              CASE WHEN e.score >= 90 THEN 'A'
                   WHEN e.score >= 80 THEN 'B'
                   WHEN e.score >= 70 THEN 'C'
                   WHEN e.score >= 60 THEN 'D'
                   ELSE 'F'
              END AS correct_grade
       FROM   enrollments e
       JOIN   students s ON s.student_id = e.student_id
       JOIN   courses  c ON c.course_id  = e.course_id
       WHERE  e.score IS NOT NULL) m
WHERE  NVL(m.stored_grade, '?') <> m.correct_grade
ORDER BY m.enrollment_id;

-- ===========================================
-- PHASE 0.2 (b): Capacity check
-- Purpose : courses with more Active enrollments than max_students
-- Rules   : R4
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- GROUP BY counts the Active enrollments per course and HAVING keeps the courses over their
-- limit. An empty result means no course is over capacity; that is a valid answer.
SELECT c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM   courses c
JOIN   enrollments e
       ON e.course_id = c.course_id
      AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

-- ===========================================
-- PHASE 0.2 (c): Formatting check
-- Purpose : students whose e-mail is not lower case or whose names are not in proper case
-- Rules   : R1
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- A value is clean when it equals its own LOWER (e-mail) or INITCAP (names) version.
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER BY student_id;
