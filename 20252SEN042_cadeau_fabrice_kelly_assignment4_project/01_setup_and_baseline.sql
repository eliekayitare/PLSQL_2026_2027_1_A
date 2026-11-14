-- INSY 8311 - Assignment 4: AUCA Registrar Module
-- Phase 0 - run this once as LECTURER, before scripts 02 through 05.
-- It creates the audit log, then records three snapshots of the lab data.

SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK ON

CREATE TABLE registrar_log (
    log_id     NUMBER        CONSTRAINT registrar_log_pk PRIMARY KEY,
    action     VARCHAR2(30)  NOT NULL,
    student_id NUMBER,
    course_id  NUMBER,
    details    VARCHAR2(400),
    logged_by  VARCHAR2(30)  DEFAULT USER,
    logged_at  DATE          DEFAULT SYSDATE,
    CONSTRAINT registrar_log_action_ck CHECK
        (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;

-- LEFT JOIN keeps courses with zero enrollments in this report.
PROMPT === Capacity overview ===
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
       c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS seats_left,
       CASE WHEN NVL(c.max_students, 0) = 0 THEN 0
            ELSE ROUND(100 * COUNT(CASE WHEN e.status = 'Active' THEN 1 END)
                           / c.max_students, 1)
       END AS fill_rate_pct
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC, c.course_code;

-- Compare stored GPA with average graded score / 25, capped at 4.00.
PROMPT === GPA check (stored versus R7) ===
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa AS stored_gpa,
       ROUND(LEAST(AVG(e.score) / 25, 4), 2) AS rule7_gpa,
       ROUND(s.gpa - ROUND(LEAST(AVG(e.score) / 25, 4), 2), 2) AS difference
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(NVL(s.gpa, 0) - ROUND(LEAST(AVG(e.score) / 25, 4), 2)) > 0.5
ORDER BY s.student_id;

-- EXISTS finds students with at least one score still missing.
PROMPT === Students waiting for grades ===
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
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
