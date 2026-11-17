
-- ===========================================
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- PHASE 0.2: SQL BASELINE
-- Author: Mutangana Joseph | ID: 29061
-- ===========================================

SET LINESIZE 200;
SET PAGESIZE 100;


-- ===========================================
-- QUERY 1: TUITION BASELINE
-- Students 1001 to 1010
-- ===========================================

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.enrollment_id) AS active_enrollments,
    NVL(SUM(c.credits), 0) AS total_credits,
    NVL(SUM(c.credits), 0) * 150000 AS tuition
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
    AND e.status = 'Active'
LEFT JOIN courses c
    ON e.course_id = c.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
ORDER BY s.student_id;


-- ===========================================
-- QUERY 2: COMPUTER SCIENCE GRADE DISTRIBUTION
-- Grades are calculated using CASE
-- ===========================================

SELECT
    c.course_code,

    SUM(CASE
        WHEN e.score >= 90 THEN 1
        ELSE 0
    END) AS grade_A,

    SUM(CASE
        WHEN e.score >= 80 AND e.score < 90 THEN 1
        ELSE 0
    END) AS grade_B,

    SUM(CASE
        WHEN e.score >= 70 AND e.score < 80 THEN 1
        ELSE 0
    END) AS grade_C,

    SUM(CASE
        WHEN e.score >= 60 AND e.score < 70 THEN 1
        ELSE 0
    END) AS grade_D,

    SUM(CASE
        WHEN e.score < 60 THEN 1
        ELSE 0
    END) AS grade_F,

    COUNT(CASE
        WHEN e.enrollment_id IS NOT NULL
        AND e.score IS NULL THEN 1
    END) AS ungraded_enrollments

FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
WHERE c.department = 'Computer Science'
GROUP BY c.course_code
ORDER BY c.course_code;


-- ===========================================
-- QUERY 3: CURRENT STANDALONE OBJECTS
-- ===========================================

SELECT
    object_name,
    object_type,
    status
FROM USER_OBJECTS
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;


-- ===========================================
-- END OF PHASE 0.2
-- ===========================================
