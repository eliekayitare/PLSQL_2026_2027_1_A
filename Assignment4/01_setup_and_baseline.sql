
-- ===========================================
-- ASSIGNMENT 4
-- PHASE 0.2: SQL BASELINE
-- Author: Iragena Liliane
-- Student ID: 28838
-- ===========================================


-- -------------------------------------------
-- 0.2.1 CAPACITY OVERVIEW
-- Show course capacity, active enrollments,
-- seats left and fill rate.
-- -------------------------------------------

SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    c.max_students - COUNT(e.enrollment_id) AS seats_left,
    ROUND(
        COUNT(e.enrollment_id) * 100
        / NULLIF(c.max_students, 0),
        1
    ) AS fill_rate_percent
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
    fill_rate_percent DESC NULLS LAST;


-- -------------------------------------------
-- 0.2.2 GPA CHECK
-- Compare stored GPA with calculated GPA.
-- Rule: R7
-- -------------------------------------------

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    ROUND(
        LEAST(AVG(e.score) / 25, 4),
        2
    ) AS calculated_gpa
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
    s.gpa - ROUND(LEAST(AVG(e.score) / 25, 4), 2)
) > 0.5
ORDER BY s.student_id;


-- -------------------------------------------
-- 0.2.3 WAITING FOR GRADES
-- Find students with ungraded enrollments.
-- Uses EXISTS, not JOIN.
-- -------------------------------------------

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
