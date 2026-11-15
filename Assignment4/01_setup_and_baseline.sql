-- ===========================================
-- PHASE 0: Setup and SQL Baseline
-- Student: Kelly TUYISENGE | ID: 28417
-- ===========================================

-- 0.1 The audit table. It has no foreign keys on purpose: an audit
-- row for a DELETED enrollment must survive after that enrollment
-- (and possibly its student or course) is gone.
CREATE TABLE enrollment_audit (
  audit_id      NUMBER PRIMARY KEY,
  enrollment_id NUMBER,
  student_id    NUMBER,
  course_id     NUMBER,
  action        CHAR(1) CHECK (action IN ('I', 'U', 'D')),
  old_status    VARCHAR2(20),
  new_status    VARCHAR2(20),
  old_score     NUMBER(5,2),
  new_score     NUMBER(5,2),
  old_grade     VARCHAR2(2),
  new_grade     VARCHAR2(2),
  changed_by    VARCHAR2(30) DEFAULT USER,
  changed_at    TIMESTAMP DEFAULT SYSTIMESTAMP
);

CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1;

-- 0.2 SQL baseline: three queries measuring data quality before any
-- trigger exists. They are run again at the end of the project.

-- Baseline 1: graded enrollments whose stored grade is not the grade
-- rule R5 gives for the score. CASE calculates the correct grade, and
-- NVL makes a NULL stored grade count as a mismatch too.
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END AS correct_grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
AND   NVL(e.grade, '?') <> CASE
                             WHEN e.score >= 90 THEN 'A'
                             WHEN e.score >= 80 THEN 'B'
                             WHEN e.score >= 70 THEN 'C'
                             WHEN e.score >= 60 THEN 'D'
                             ELSE 'F'
                           END
ORDER BY e.enrollment_id;

-- Baseline 2: courses with more Active enrollments than seats.
-- WHERE keeps only Active rows before grouping, HAVING compares the
-- count with max_students after grouping. An empty result is valid.
SELECT c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

-- Baseline 3: students whose e-mail is not lower case, or whose first
-- or last name is not in proper case.
SELECT student_id, first_name, last_name, email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name);

-- 0.3 Prerequisite: reg_util_pkg. The project reuses it from
-- Assignment 5, but it did not exist in my database, so it is
-- recreated here with only the two functions the triggers need.
CREATE OR REPLACE PACKAGE reg_util_pkg AS
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;
  FUNCTION round_score  (p_score IN NUMBER) RETURN NUMBER;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

  -- Letter grade from a score; NULL score gives NULL grade (rule R5).
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_score IS NULL THEN
      RETURN NULL;
    ELSIF p_score >= 90 THEN
      RETURN 'A';
    ELSIF p_score >= 80 THEN
      RETURN 'B';
    ELSIF p_score >= 70 THEN
      RETURN 'C';
    ELSIF p_score >= 60 THEN
      RETURN 'D';
    ELSE
      RETURN 'F';
    END IF;
  END letter_grade;

  -- Rounds to the nearest 0.5: double it, round to a whole number,
  -- then halve it (87.3 -> 174.6 -> 175 -> 87.5).
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND(p_score * 2) / 2;
  END round_score;

END reg_util_pkg;
/