-- ===========================================
-- Table : enrollments_audit
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

CREATE TABLE enrollment_audit (
    audit_id       NUMBER PRIMARY KEY,
    enrollment_id  NUMBER,
    student_id     NUMBER,
    course_id      NUMBER,
    action         CHAR(1) CHECK (action IN ('I', 'U', 'D')),
    old_status     VARCHAR2(20),
    new_status     VARCHAR2(20),
    old_score      NUMBER(5,2),
    new_score      NUMBER(5,2),
    old_grade      VARCHAR2(2),
    new_grade      VARCHAR2(2),
    changed_by     VARCHAR2(30) DEFAULT USER,
    changed_at     TIMESTAMP DEFAULT SYSTIMESTAMP
);


-- ===========================================
-- Purpose : sequence
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

CREATE SEQUENCE enrollment_audit_seq
START WITH 1
INCREMENT BY 1
NOCACHE
NOCYCLE;

-- ===========================================
-- Purpose : Grade mismatches
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

SELECT
    e.enrollment_id,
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
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id

WHERE e.score IS NOT NULL
  AND e.grade IS NOT NULL
  AND UPPER(TRIM(e.grade)) <>
      CASE
          WHEN e.score >= 90 THEN 'A'
          WHEN e.score >= 80 THEN 'B'
          WHEN e.score >= 70 THEN 'C'
          WHEN e.score >= 60 THEN 'D'
          ELSE 'F'
      END;


-- ===========================================
-- Purpose : Capacity check
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e  ON c.course_id = e.course_id
WHERE UPPER(e.status) = 'ACTIVE'
GROUP BY
    c.course_id,
    c.course_code,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;


-- ===========================================
-- Purpose : Formatting check
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name);
