-- ===========================================
-- script  : 01_setup_and_baseline
-- purpose : create registrar_log table and sequence; capture baseline queries
-- rules   : r8 (audit logging), r3 (capacity), r7 (gpa accuracy)
-- author  : David Iyera
-- id      : 28055
-- ===========================================

-- 1.1 Create registrar_log table to record every registrar action
CREATE TABLE registrar_log (
    log_id     NUMBER PRIMARY KEY,
    action     VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id  NUMBER,
    details    VARCHAR2(400),
    logged_by  VARCHAR2(30) DEFAULT USER,
    logged_at  DATE DEFAULT SYSDATE,
    CONSTRAINT ck_registrar_log_action CHECK
      (action IN ('enroll','enroll_rejected','score','score_rejected','gpa_update'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

-- 1.2(a) Capacity overview: active enrollment count vs max_students per course.
-- LEFT JOIN is used so courses with zero enrollments still appear.
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(CASE WHEN e.status = 'Active' THEN e.enrollment_id END) AS active_enrollments,
       c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN e.enrollment_id END) AS seats_left,
       ROUND(100 * COUNT(CASE WHEN e.status = 'Active' THEN e.enrollment_id END)
                 / NULLIF(c.max_students, 0), 1) AS fill_rate_percent
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_percent DESC NULLS LAST, c.course_code;

-- 1.2(b) Stored GPA vs calculated GPA (average score / 25, capped at 4.00).
-- Only students whose stored GPA differs by more than 0.5 from the calculated value are shown.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa AS stored_gpa,
       LEAST(4.00, ROUND(AVG(e.score) / 25, 2)) AS calculated_gpa
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - LEAST(4.00, ROUND(AVG(e.score) / 25, 2))) > 0.5
ORDER BY s.student_id;

-- 1.2(c) Students who have at least one ungraded enrollment.
-- EXISTS is used instead of a join to avoid multiplying rows.
SELECT s.student_id,
       s.first_name,
       s.last_name,
       (SELECT COUNT(*)
          FROM enrollments e
         WHERE e.student_id = s.student_id
           AND e.score IS NULL) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1
      FROM enrollments e
     WHERE e.student_id = s.student_id
       AND e.score IS NULL
)
ORDER BY s.student_id;
