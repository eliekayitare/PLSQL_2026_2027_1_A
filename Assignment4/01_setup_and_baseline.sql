-- ============================================================
-- File    : 01_setup_and_baseline.sql
-- Phase 0 : Setup and SQL Baseline
-- Student : Melissa | ID: 28478
-- ============================================================

-- ===========================================
-- 0.1  REGISTRAR_LOG table and sequence
-- Student: Melissa | ID: 28478
-- ===========================================
-- Stores every enrollment, rejection, score change and GPA change
-- with the user who did it (USER) and when (SYSDATE).
-- The CHECK constraint limits action to the five allowed values.

CREATE TABLE registrar_log (
    log_id      NUMBER         PRIMARY KEY,
    action      VARCHAR2(30)   NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30)   DEFAULT USER,
    logged_at   DATE           DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_log_action
        CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                          'SCORE_REJECTED', 'GPA_UPDATE'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;


-- ===========================================
-- 0.2  SQL Baseline Queries
-- Student: Melissa | ID: 28478
-- ===========================================

-- ---------- (a) Capacity overview ----------
-- For every course: course code, course name, max_students,
-- number of Active enrollments, seats left and fill rate %.
-- Courses with no enrollments must still appear.
-- Ordered by fill rate highest first.

PROMPT === Capacity Overview ===

SELECT  c.course_code,
        c.course_name,
        c.max_students,
        COUNT(e.enrollment_id)  AS active_enrollments,
        c.max_students - COUNT(e.enrollment_id) AS seats_left,
        CASE WHEN c.max_students > 0
             THEN ROUND(COUNT(e.enrollment_id) / c.max_students * 100, 1)
             ELSE 0
        END                    AS fill_rate_pct
FROM    courses c
    LEFT JOIN enrollments e
        ON e.course_id = c.course_id
       AND e.status = 'Active'
GROUP BY c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC;


-- ---------- (b) GPA check ----------
-- Students whose stored GPA differs by more than 0.5 from the GPA
-- that rule R7 would give them (average of graded scores / 25,
-- capped at 4.00, rounded to 2 dp).
-- Shows both the stored and calculated GPA side by side.

PROMPT === GPA Check (stored vs calculated) ===

SELECT  s.student_id,
        s.first_name,
        s.last_name,
        s.gpa  AS stored_gpa,
        ROUND(LEAST(AVG(e.score) / 25, 4.00), 2) AS calculated_gpa
FROM    students s
    JOIN enrollments e ON e.student_id = s.student_id
WHERE   e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING  ABS(s.gpa - ROUND(LEAST(AVG(e.score) / 25, 4.00), 2)) > 0.5
ORDER BY s.student_id;


-- ---------- (c) Waiting for grades ----------
-- Students who have at least one enrollment without a score,
-- with the number of ungraded courses.
-- Uses a subquery, not a join, as required.

PROMPT === Waiting for Grades ===

SELECT  s.student_id,
        s.first_name,
        s.last_name,
        (SELECT COUNT(*)
           FROM enrollments e2
          WHERE e2.student_id = s.student_id
            AND e2.score IS NULL)  AS ungraded_courses
FROM    students s
WHERE   EXISTS (
            SELECT 1
              FROM enrollments e
             WHERE e.student_id = s.student_id
               AND e.score IS NULL
        )
ORDER BY s.student_id;
