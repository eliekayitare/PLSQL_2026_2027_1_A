SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 0.1: REGISTRAR_LOG table and sequence
-- Purpose : creates the audit table used by rule R8 and its sequence
-- Rules   : R8
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The two drop blocks only make the script safe to re-run: on a fresh lab
-- database the objects do not exist yet, so the error is swallowed.
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

-- logged_by and logged_at get their values from the DEFAULT clauses (USER, SYSDATE);
-- the CHECK constraint limits action to the five values the module may log.
CREATE TABLE registrar_log (
    log_id      NUMBER         PRIMARY KEY,
    action      VARCHAR2(30)   NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30)   DEFAULT USER,
    logged_at   DATE           DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action
        CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

-- ===========================================
-- PHASE 0.2 (a): Capacity overview
-- Purpose : seats and fill rate of every course, counting Active enrollments only
-- Rules   : R3 (capacity)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The Active condition sits in the ON clause (not in WHERE) so that the LEFT JOIN
-- still returns courses that have no Active enrollments, with a count of 0.
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                   AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                  AS seats_left,
       ROUND(COUNT(e.enrollment_id) / c.max_students * 100, 1)  AS fill_rate_pct
FROM   courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
      AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC;

-- ===========================================
-- PHASE 0.2 (a): Capacity overview
-- Purpose : seats and fill rate of every course, counting Active enrollments only
-- Rules   : R3 (capacity)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The Active condition sits in the ON clause (not in WHERE) so that the LEFT JOIN
-- still returns courses that have no Active enrollments, with a count of 0.
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                   AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                  AS seats_left,
       ROUND(COUNT(e.enrollment_id) / c.max_students * 100, 1)  AS fill_rate_pct
FROM   courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
      AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC;

-- ===========================================
-- PHASE 0.2 (b): GPA check
-- Purpose : students whose stored GPA is more than 0.5 away from the R7 GPA
-- Rules   : R7
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- The inline view computes the R7 GPA (average graded score / 25, 2 decimals,
-- capped at 4.00) for every student with at least one graded course; only those
-- students can be compared. The average is rounded to 2 decimals first, exactly
-- like fn_student_average will do later, so both approaches agree.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       s.gpa                              AS stored_gpa,
       calc.r7_gpa
FROM   students s
JOIN  (SELECT student_id,
              LEAST(ROUND(ROUND(AVG(score), 2) / 25, 2), 4) AS r7_gpa
       FROM   enrollments
       WHERE  score IS NOT NULL
       GROUP BY student_id) calc
       ON calc.student_id = s.student_id
WHERE  ABS(s.gpa - calc.r7_gpa) > 0.5
ORDER BY ABS(s.gpa - calc.r7_gpa) DESC, s.student_id;

-- ===========================================
-- PHASE 0.2 (c): Waiting for grades
-- Purpose : students with at least one enrollment that has no score yet
-- Rules   : none (information only)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- EXISTS decides which students appear; a scalar subquery in the SELECT list
-- counts their ungraded courses. No join is used, as the task requires.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       (SELECT COUNT(*)
        FROM   enrollments e
        WHERE  e.student_id = s.student_id
        AND    e.score IS NULL)            AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NULL)
ORDER BY ungraded_courses DESC, s.student_id;
