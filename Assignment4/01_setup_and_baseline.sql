-- ============================================================
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE 0: SETUP AND SQL BASELINE
-- Schema: ALAA
-- Author: [Alaa Balhusn] | ID: [28530]
-- ============================================================

-- ------------------------------------------------------------
-- TASK 0.1: Create REGISTRAR_LOG table
-- Purpose: Store every enrollment, rejected enrollment, score
--          change, rejected score change, and GPA update.
-- Rules: R8 (logging); R9 (transaction control remains with caller).
-- ------------------------------------------------------------

CREATE TABLE registrar_log (
    log_id     NUMBER PRIMARY KEY,
    action     VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id  NUMBER,
    details    VARCHAR2(400),
    logged_by  VARCHAR2(30) DEFAULT USER,
    logged_at  DATE DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action
        CHECK (action IN (
            'ENROLL',
            'ENROLL_REJECTED',
            'SCORE',
            'SCORE_REJECTED',
            'GPA_UPDATE'
        ))
);

-- ------------------------------------------------------------
-- TASK 0.1: Create sequence for REGISTRAR_LOG.LOG_ID
-- Purpose: Generate a unique ID for each log record, starting at 1.
-- ------------------------------------------------------------

CREATE SEQUENCE registrar_log_seq
    START WITH 1
    INCREMENT BY 1;

-- ------------------------------------------------------------
-- TASK 0.1: Verify table and sequence
-- ------------------------------------------------------------

SELECT *
FROM registrar_log;

SELECT sequence_name, min_value, increment_by, last_number
FROM user_sequences
WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

-- ------------------------------------------------------------
-- TASK 0.2: SQL BASELINE
-- These queries capture the current database state before the
-- Registrar Module changes any data.
-- ------------------------------------------------------------

-- 0.2(a) CAPACITY OVERVIEW
-- Show every course, including courses with zero Active enrollments.
-- Fill rate is displayed as a percentage to one decimal place.

SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    c.max_students - COUNT(e.enrollment_id) AS seats_left,
    TO_CHAR(
        CASE
            WHEN c.max_students > 0
            THEN COUNT(e.enrollment_id) * 100 / c.max_students
            ELSE 0
        END,
        '990.0'
    ) || '%' AS fill_rate
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
   AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY
    CASE
        WHEN c.max_students > 0
        THEN COUNT(e.enrollment_id) * 100 / c.max_students
        ELSE 0
    END DESC;

-- 0.2(b) GPA CHECK
-- Compare each student's stored GPA with the GPA calculated by R7:
-- average of graded scores / 25, rounded to 2 decimals, maximum 4.00.
-- Only students with at least one graded enrollment are included.

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    LEAST(4.00, ROUND(AVG(e.score) / 25, 2)) AS calculated_gpa
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
HAVING ABS(
    s.gpa - LEAST(4.00, ROUND(AVG(e.score) / 25, 2))
) > 0.5
ORDER BY s.student_id;

-- 0.2(c) WAITING FOR GRADES
-- Find students with at least one enrollment that has no score.
-- Uses EXISTS (as required), not a JOIN.

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    (
        SELECT COUNT(*)
        FROM enrollments e
        WHERE e.student_id = s.student_id
          AND e.score IS NULL
    ) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1
    FROM enrollments e
    WHERE e.student_id = s.student_id
      AND e.score IS NULL
)
ORDER BY s.student_id;

-- ============================================================
-- END OF PHASE 0
-- ============================================================
