CREATE TABLE registrar_log (
  log_id     NUMBER         CONSTRAINT pk_registrar_log PRIMARY KEY,
  action     VARCHAR2(30)   NOT NULL
             CONSTRAINT chk_registrar_action CHECK
               (action IN ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE')),
  student_id NUMBER,
  course_id  NUMBER,
  details    VARCHAR2(400),
  logged_by  VARCHAR2(30)   DEFAULT USER,
  logged_at  DATE           DEFAULT SYSDATE
);

CREATE SEQUENCE registrar_log_seq START WITH 1;

-- 0.2a Capacity overview (LEFT JOIN so empty courses appear)
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                   AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                  AS seats_left,
       ROUND(COUNT(e.enrollment_id) / NULLIF(c.max_students,0) * 100, 1) AS fill_rate_pct
FROM   courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id AND e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER  BY fill_rate_pct DESC NULLS LAST;

-- 0.2b GPA check (R7: avg of graded scores / 25, max 4.00)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa                              AS stored_gpa,
       r7.calc_gpa                        AS r7_gpa
FROM   students s
JOIN  (SELECT student_id,
              ROUND(LEAST(AVG(score) / 25, 4), 2) AS calc_gpa
       FROM   enrollments
       WHERE  score IS NOT NULL
       GROUP  BY student_id) r7
       ON r7.student_id = s.student_id
WHERE  ABS(s.gpa - r7.calc_gpa) > 0.5;

-- 0.2c Waiting for grades (EXISTS, not a join)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       (SELECT COUNT(*) FROM enrollments e2
        WHERE  e2.student_id = s.student_id AND e2.score IS NULL) AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1 FROM enrollments e
               WHERE  e.student_id = s.student_id AND e.score IS NULL);