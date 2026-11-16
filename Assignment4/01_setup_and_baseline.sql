 -- ===========================================
---- FILE    : 01_setup_and_baseline.sql
-- Phase   : 0 - Setup and Baseline
-- Purpose : Creates the REGISTRAR_LOG table and its sequence, then runs
--           baseline queries (capacity, GPA check, ungraded courses)
--           before any functions or procedures are added.
-- Author  : Gisele Dushimimaana | ID: 26710
-- ===========================================
 
 -- ---------------------------------------------------------------------
 ----CREATION OF REGISTRAR_LOG TABLE-----
CREATE TABLE REGISTRAR_LOG (
    log_id NUMBER PRIMARY KEY,
    action VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id NUMBER,
    details VARCHAR2(400),
    logged_by VARCHAR2(30) DEFAULT USER,
    logged_at DATE DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action
    CHECK (
        action IN (
            'ENROLL',
            'ENROLL_REJECTED',
            'SCORE',
            'SCORE_REJECTED',
            'GPA_UPDATE'
        )
    )
);

------TESTING-----
SELECT table_name
FROM user_tables
WHERE table_name = 'REGISTRAR_LOG';

DESC REGISTRAR_LOG;

SELECT constraint_name, constraint_type, status
FROM user_constraints
WHERE table_name = 'REGISTRAR_LOG';

-----CREATION OF THE SEQUENCE------
CREATE SEQUENCE REGISTRAR_LOG_SEQ
START WITH 1
INCREMENT BY 1
NOCACHE;
---TESTING----
SELECT sequence_name, increment_by, last_number
FROM user_sequences
WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

INSERT INTO REGISTRAR_LOG (
    log_id,
    action,
    student_id,
    course_id,
    details)
VALUES (
    REGISTRAR_LOG_SEQ.NEXTVAL,
    'ENROLL',
    1010,
    103,
    'Testing registrar log insertion'
);
SELECT *
FROM REGISTRAR_LOG
WHERE details = 'Testing registrar log insertion';


-----CAPACITY OVERVIEW----
SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS seats_left,
    ROUND(
        COUNT(CASE WHEN e.status = 'Active' THEN 1 END)
        / NULLIF(c.max_students, 0) * 100,
        1
    ) AS fill_rate
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate DESC;

-----GPA CHECK----
SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    ROUND(AVG(e.score) / 25, 2) AS calculated_gpa
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - ROUND(AVG(e.score) / 25, 2)) > 0.5;

-----WAITING FOR GRADES----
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
);


