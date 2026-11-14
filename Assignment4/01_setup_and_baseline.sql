-- ============================================================
-- ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4: The AUCA Registrar Module
-- Phase 0: Setup and SQL Baseline
--
-- Student: Mutangana Benoni
-- Student ID: 20252SEN412
--
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 0.1 CREATE REGISTRAR_LOG TABLE
-- ============================================================

CREATE TABLE registrar_log (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE,

    CONSTRAINT chk_registrar_log_action
        CHECK (
            action IN (
                'ENROLL',
                'ENROLL_REJECTED',
                'SCORE',
                'SCORE_REJECTED',
                'GPA_UPDATE'
            )
        )
);

-- ============================================================
-- CREATE REGISTRAR_LOG_SEQ
-- ============================================================

CREATE SEQUENCE registrar_log_seq
    START WITH 1
    INCREMENT BY 1
    NOCACHE;

-- ============================================================
-- 0.2 QUERY 1: CAPACITY OVERVIEW
-- Includes courses with zero enrollments.
-- Assignment 2 did not show a course_code column, so course_id
-- is used as the course identifier in this version.
-- ============================================================

SELECT
    c.course_id AS course_identifier,
    c.course_name,
    c.max_students,
    COUNT(
        CASE
            WHEN e.status = 'Active' THEN 1
        END
    ) AS active_enrollments,
    c.max_students -
        COUNT(
            CASE
                WHEN e.status = 'Active' THEN 1
            END
        ) AS seats_left,
    ROUND(
        COUNT(
            CASE
                WHEN e.status = 'Active' THEN 1
            END
        ) * 100 / NULLIF(c.max_students, 0),
        1
    ) AS fill_rate_percent
FROM courses c
LEFT JOIN enrollments e
    ON e.course_id = c.course_id
GROUP BY
    c.course_id,
    c.course_name,
    c.max_students
ORDER BY
    fill_rate_percent DESC NULLS LAST;

-- ============================================================

-- ============================================================

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    LEAST(4, ROUND(AVG(e.score) / 25, 2)) AS calculated_gpa,
    ROUND(
        ABS(
            s.gpa - LEAST(4, ROUND(AVG(e.score) / 25, 2))
        ),
        2
    ) AS gpa_difference
FROM students s
JOIN enrollments e
    ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
HAVING ABS(
    s.gpa - LEAST(4, ROUND(AVG(e.score) / 25, 2))
) > 0.5
ORDER BY gpa_difference DESC;

-- ============================================================

-- ============================================================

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
ORDER BY ungraded_courses DESC;

-- ============================================================
-- VERIFICATION OF PHASE 0 OBJECTS
-- ============================================================

SELECT table_name
FROM user_tables
WHERE table_name = 'REGISTRAR_LOG';

SELECT sequence_name
FROM user_sequences
WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

-- ============================================================
-- END OF PHASE 0
-- ============================================================
