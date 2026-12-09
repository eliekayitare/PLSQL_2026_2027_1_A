-- ===========================================
-- script  : 01_setup_and_baseline
-- purpose : verify the assignment 4 objects exist; show baseline state
--           before packages are created
-- author  : David Iyera
-- id      : 28055
-- ===========================================

SET SERVEROUTPUT ON;

-- Confirm registrar_log and sequence are present
SELECT table_name FROM user_tables WHERE table_name = 'REGISTRAR_LOG';
SELECT sequence_name FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

-- Capacity overview (same as Assignment 4 baseline 1.2a)
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(CASE WHEN e.status = 'Active' THEN e.enrollment_id END) AS active_enrollments,
       c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN e.enrollment_id END) AS seats_left
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY seats_left, c.course_code;

-- Students with ungraded enrollments
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       COUNT(*) AS ungraded_count
  FROM students s
  JOIN enrollments e ON e.student_id = s.student_id
 WHERE e.score IS NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY ungraded_count DESC;
