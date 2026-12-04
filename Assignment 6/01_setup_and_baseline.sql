-- Nziza Ian | ID: 29188
SET SERVEROUTPUT ON
SET LINESIZE 200

CREATE TABLE enrollment_audit (
  audit_id      NUMBER CONSTRAINT pk_enrollment_audit PRIMARY KEY,
  enrollment_id NUMBER,
  student_id    NUMBER,
  course_id     NUMBER,
  action        CHAR(1) CONSTRAINT ck_audit_action CHECK (action IN ('I','U','D')),
  old_status    VARCHAR2(20),
  new_status    VARCHAR2(20),
  old_score     NUMBER(5,2),
  new_score     NUMBER(5,2),
  old_grade     VARCHAR2(2),
  new_grade     VARCHAR2(2),
  changed_by    VARCHAR2(30) DEFAULT USER,
  changed_at    TIMESTAMP DEFAULT SYSTIMESTAMP
);

CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE;

SELECT *
FROM (SELECT e.enrollment_id,
             s.first_name || ' ' || s.last_name AS student_name,
             c.course_code,
             e.score,
             e.grade AS stored_grade,
             CASE WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
                  WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
                  WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
                  WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
                  ELSE 'F' END AS correct_grade
      FROM enrollments e
      JOIN students s ON s.student_id = e.student_id
      JOIN courses  c ON c.course_id  = e.course_id
      WHERE e.score IS NOT NULL)
WHERE NVL(stored_grade, '?') <> correct_grade;

SELECT c.course_id, c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

SELECT student_id, first_name, last_name, email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name  <> INITCAP(last_name);
