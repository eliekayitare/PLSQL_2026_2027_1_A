-- ============================================================
-- Database Administrator: Trigger Management
-- ============================================================

SET SERVEROUTPUT ON;
SET FEEDBACK ON;
SET VERIFY OFF;

PROMPT
PROMPT ============================================================
PROMPT 07 - TRIGGER MANAGEMENT
PROMPT ============================================================


-- ============================================================
-- SECTION 1: LIST ALL TRIGGERS
-- ============================================================

PROMPT
PROMPT 1. TRIGGER INVENTORY
PROMPT ------------------------------------------------------------

SELECT
    ut.trigger_name,
    ut.table_name,
    ut.trigger_type,
    ut.triggering_event,
    ut.status AS trigger_status,
    uo.status AS compilation_status
FROM user_triggers ut
JOIN user_objects uo
    ON uo.object_name = ut.trigger_name
   AND uo.object_type = 'TRIGGER'
ORDER BY ut.trigger_name;


-- ============================================================
-- SECTION 2: DISABLE AUDIT TRIGGER
-- ============================================================

PROMPT
PROMPT 2. DISABLING trg_enrollments_audit
PROMPT ------------------------------------------------------------

ALTER TRIGGER trg_enrollments_audit DISABLE;


-- ============================================================
-- SECTION 3: CHECK AUDIT COUNT BEFORE UPDATE
-- ============================================================

PROMPT
PROMPT 3. AUDIT RECORDS BEFORE UPDATE
PROMPT ------------------------------------------------------------

SELECT
    COUNT(*) AS audit_rows_before
FROM enrollment_audit
WHERE enrollment_id = 1
  AND action = 'U';


-- ============================================================
-- SECTION 4: UPDATE ENROLLMENT WHILE AUDIT IS DISABLED
-- ============================================================

PROMPT
PROMPT 4. UPDATING ENROLLMENT 1
PROMPT ------------------------------------------------------------

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;


-- ============================================================
-- SECTION 5: CHECK WHETHER AN AUDIT RECORD WAS WRITTEN
-- ============================================================

PROMPT
PROMPT 5. AUDIT RECORDS AFTER UPDATE
PROMPT ------------------------------------------------------------

SELECT
    COUNT(*) AS audit_rows_after
FROM enrollment_audit
WHERE enrollment_id = 1
  AND action = 'U';

PROMPT
PROMPT Compare audit_rows_before and audit_rows_after.
PROMPT They should be identical because the audit trigger was disabled.


-- ============================================================
-- SECTION 6: ROLLBACK THE TEST UPDATE
-- ============================================================

PROMPT
PROMPT 6. ROLLING BACK THE TEST UPDATE
PROMPT ------------------------------------------------------------

ROLLBACK;

PROMPT Test update rolled back.


-- ============================================================
-- SECTION 7: ENABLE AUDIT TRIGGER AGAIN
-- ============================================================

PROMPT
PROMPT 7. RE-ENABLING trg_enrollments_audit
PROMPT ------------------------------------------------------------

ALTER TRIGGER trg_enrollments_audit ENABLE;


-- ============================================================
-- SECTION 8: VERIFY ALL TRIGGERS ARE ENABLED AND VALID
-- ============================================================

PROMPT
PROMPT 8. VERIFYING TRIGGER STATUS
PROMPT ------------------------------------------------------------

SELECT
    ut.trigger_name,
    ut.table_name,
    ut.status AS trigger_status,
    uo.status AS compilation_status
FROM user_triggers ut
JOIN user_objects uo
    ON uo.object_name = ut.trigger_name
   AND uo.object_type = 'TRIGGER'
ORDER BY ut.trigger_name;


-- ============================================================
-- SECTION 9: VERIFY PACKAGE SPECIFICATIONS AND BODIES
-- ============================================================

PROMPT
PROMPT 9. VERIFYING PACKAGE VALIDITY
PROMPT ------------------------------------------------------------

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
ORDER BY object_name, object_type;


-- ============================================================
-- SECTION 10: PHASE 0 BASELINE QUERIES
-- ============================================================

-- ------------------------------------------------------------
-- BASELINE QUERY 1:
-- Course capacity overview
-- ------------------------------------------------------------

PROMPT
PROMPT 10.1 COURSE CAPACITY OVERVIEW
PROMPT ------------------------------------------------------------

SELECT
    c.course_id,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    c.max_students - COUNT(e.enrollment_id) AS available_seats
FROM courses c
LEFT JOIN enrollments e
    ON e.course_id = c.course_id
   AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.max_students
ORDER BY c.course_id;


-- ------------------------------------------------------------
-- BASELINE QUERY 2:
-- Students whose stored GPA differs from calculated GPA
-- R7: GPA = average of graded scores / 25
-- Rounded to 2 decimal places
-- ------------------------------------------------------------

PROMPT
PROMPT 10.2 STORED GPA VS CALCULATED GPA
PROMPT ------------------------------------------------------------

WITH calculated_gpa AS (
    SELECT
        s.student_id,
        s.first_name,
        s.last_name,
        s.gpa AS stored_gpa,
        ROUND(AVG(e.score) / 25, 2) AS calculated_gpa
    FROM students s
    JOIN enrollments e
        ON e.student_id = s.student_id
    WHERE e.score IS NOT NULL
    GROUP BY
        s.student_id,
        s.first_name,
        s.last_name,
        s.gpa
)
SELECT
    student_id,
    first_name,
    last_name,
    stored_gpa,
    calculated_gpa,
    ABS(NVL(stored_gpa, 0) - calculated_gpa) AS difference
FROM calculated_gpa
WHERE ABS(NVL(stored_gpa, 0) - calculated_gpa) > 0.01
ORDER BY student_id;


-- ------------------------------------------------------------
-- BASELINE QUERY 3:
-- Students with at least one enrollment without a score
-- ------------------------------------------------------------

PROMPT
PROMPT 10.3 STUDENTS WITH ENROLLMENTS WITHOUT SCORES
PROMPT ------------------------------------------------------------

SELECT DISTINCT
    s.student_id,
    s.first_name,
    s.last_name
FROM students s
JOIN enrollments e
    ON e.student_id = s.student_id
WHERE e.score IS NULL
ORDER BY s.student_id;


-- ============================================================
-- END OF SCRIPT
-- ============================================================

PROMPT
PROMPT ============================================================
PROMPT 07_TRIGGER_MANAGEMENT.SQL COMPLETED
PROMPT ============================================================
