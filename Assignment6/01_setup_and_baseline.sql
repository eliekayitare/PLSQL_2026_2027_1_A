-- ============================================================
-- 01_setup_and_baseline.sql (Phase 0: Setup and SQL Baseline)
-- AUCA Course: INSY 8311
-- Project: Guarding the Registrar Data - Triggers
-- NAMES:INEMA MARIE MERVEILLE ID:29137
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 0.1 THE AUDIT TABLE AND SEQUENCE
-- ============================================================

DECLARE
    v_table_cnt NUMBER;
    v_seq_cnt   NUMBER;
    v_next_id   NUMBER;
BEGIN

    -- Step A: Create ENROLLMENT_AUDIT if missing
    SELECT COUNT(*)
    INTO v_table_cnt
    FROM user_tables
    WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_table_cnt = 0 THEN

        EXECUTE IMMEDIATE '
            CREATE TABLE enrollment_audit (
                audit_id      NUMBER
                    CONSTRAINT pk_enrollment_audit PRIMARY KEY,
                enrollment_id NUMBER,
                student_id    NUMBER,
                course_id     NUMBER,
                action        CHAR(1) NOT NULL
                    CONSTRAINT chk_enrollment_audit_action
                    CHECK (action IN (''I'', ''U'', ''D'')),
                old_status    VARCHAR2(20),
                new_status    VARCHAR2(20),
                old_score     NUMBER(5,2),
                new_score     NUMBER(5,2),
                old_grade     VARCHAR2(2),
                new_grade     VARCHAR2(2),
                changed_by    VARCHAR2(30) DEFAULT USER,
                changed_at    TIMESTAMP DEFAULT SYSTIMESTAMP
            )';

        DBMS_OUTPUT.PUT_LINE('Created table ENROLLMENT_AUDIT.');

    ELSE

        DBMS_OUTPUT.PUT_LINE('Table ENROLLMENT_AUDIT already exists - kept.');

    END IF;

    -- Step B: Create ENROLLMENT_AUDIT_SEQ if missing
    SELECT COUNT(*)
    INTO v_seq_cnt
    FROM user_sequences
    WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_seq_cnt = 0 THEN

        SELECT NVL(MAX(audit_id), 0) + 1
        INTO v_next_id
        FROM enrollment_audit;

        EXECUTE IMMEDIATE
            'CREATE SEQUENCE enrollment_audit_seq START WITH ' ||
            v_next_id ||
            ' INCREMENT BY 1 NOCACHE';

        DBMS_OUTPUT.PUT_LINE(
            'Created sequence ENROLLMENT_AUDIT_SEQ starting at ' ||
            v_next_id || '.'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE('Sequence ENROLLMENT_AUDIT_SEQ already exists - kept.');

    END IF;

END;
/

-- Verify table and sequence
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name IN ('ENROLLMENT_AUDIT', 'ENROLLMENT_AUDIT_SEQ')
ORDER BY object_name;

-- ============================================================
-- 0.2 SQL BASELINE (BEFORE ANY TRIGGERS EXIST)
-- ============================================================

-- Query 1: Grade mismatches (stored grade vs Rule R5 computed grade)
SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade                            AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END                                AS correct_grade
FROM enrollments e
JOIN students s
  ON s.student_id = e.student_id
JOIN courses c
  ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, 'X') <>
      CASE
          WHEN e.score >= 90 THEN 'A'
          WHEN e.score >= 80 THEN 'B'
          WHEN e.score >= 70 THEN 'C'
          WHEN e.score >= 60 THEN 'D'
          ELSE 'F'
      END
ORDER BY e.enrollment_id;

-- Query 2: Capacity check (courses with Active enrollments > max_students)
SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
  ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

-- Query 3: Formatting check (email not lowercase or names not proper case)
SELECT
    student_id,
    first_name,
    last_name,
    email,
    status
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name)
ORDER BY student_id;
