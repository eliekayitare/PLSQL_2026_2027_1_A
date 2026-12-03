-- ============================================================
-- 07_trigger_management.sql (Phase 5.2: Trigger Management)
-- AUCA Course: INSY 8311
-- NAMES :INEMA MARIE MERVEILLE
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 1. LIST ALL TRIGGERS
-- ============================================================

SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;

-- ============================================================
-- 2. DISABLE AUDIT TRIGGER, TEST UPDATE, ROLLBACK, RE-ENABLE
-- ============================================================

ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

SELECT
    COUNT(*) AS audit_rows_while_disabled
FROM enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

-- ============================================================
-- 3. VERIFY ALL TRIGGERS AND PACKAGES ARE VALID AND ENABLED
-- ============================================================

SELECT
    trigger_name,
    table_name,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('TRIGGER', 'PACKAGE', 'PACKAGE BODY')
ORDER BY object_type, object_name;

-- ============================================================
-- 4. RE-RUN PHASE 0 BASELINE QUERIES
-- ============================================================

-- Query 1: Grade mismatches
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

-- Query 2: Capacity check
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

-- Query 3: Formatting check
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
