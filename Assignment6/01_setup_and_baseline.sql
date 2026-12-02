
-- =========================================================
-- Assignment 6: Guarding the Registrar Data
-- Student: Desiree Monconjay Jacobs
-- Student ID: 25902
-- Group: A
-- File: 01_setup_and_baseline.sql
-- Schema: DESIREE
-- =========================================================

-- IMPORTANT:
-- Run the following CREATE statements once when setting up
-- Assignment 6 in a fresh schema.
-- Do not rerun them if the sequence and table already exist.


-- =========================================================
-- 1. CREATE AUDIT SEQUENCE
-- =========================================================

CREATE SEQUENCE enrollment_audit_seq
START WITH 1
INCREMENT BY 1
NOCACHE
NOCYCLE;


-- =========================================================
-- 2. CREATE ENROLLMENT AUDIT TABLE
-- =========================================================

CREATE TABLE enrollment_audit (
    audit_id       NUMBER PRIMARY KEY,
    enrollment_id  NUMBER,
    student_id     NUMBER,
    course_id      NUMBER,

    action         CHAR(1) NOT NULL,

    old_status     VARCHAR2(20),
    new_status     VARCHAR2(20),

    old_score      NUMBER(5,2),
    new_score      NUMBER(5,2),

    old_grade      VARCHAR2(2),
    new_grade      VARCHAR2(2),

    changed_by     VARCHAR2(30) DEFAULT USER,
    changed_at     TIMESTAMP DEFAULT SYSTIMESTAMP,

    CONSTRAINT chk_enrollment_audit_action
        CHECK (action IN ('I', 'U', 'D'))
);


-- =========================================================
-- BASELINE CHECKS
-- These queries inspect existing data before triggers
-- are used. Existing grade mismatches are not corrected
-- automatically by this setup script.
-- =========================================================


-- 3. CHECK EXISTING GRADE MISMATCHES

SELECT enrollment_id,
       score,
       grade,
       CASE
           WHEN score >= 90 THEN 'A'
           WHEN score >= 80 THEN 'B'
           WHEN score >= 70 THEN 'C'
           WHEN score >= 60 THEN 'D'
           ELSE 'F'
       END AS expected_grade
FROM enrollments
WHERE score IS NOT NULL
  AND grade IS NOT NULL
  AND grade <>
      CASE
          WHEN score >= 90 THEN 'A'
          WHEN score >= 80 THEN 'B'
          WHEN score >= 70 THEN 'C'
          WHEN score >= 60 THEN 'D'
          ELSE 'F'
      END;


-- 4. CHECK COURSE CAPACITY VIOLATIONS

SELECT c.course_id,
       c.course_code,
       c.course_name,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM courses c
JOIN enrollments e
  ON e.course_id = c.course_id
WHERE UPPER(TRIM(e.status)) = 'ACTIVE'
GROUP BY c.course_id,
         c.course_code,
         c.course_name,
         c.max_students
HAVING COUNT(*) > c.max_students;


-- 5. CHECK STUDENT NAME AND EMAIL FORMATTING

SELECT student_id,
       first_name,
       last_name,
       email
FROM students
WHERE first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
   OR email <> LOWER(TRIM(email));


-- =========================================================
-- END OF SETUP AND BASELINE SCRIPT
-- =========================================================
