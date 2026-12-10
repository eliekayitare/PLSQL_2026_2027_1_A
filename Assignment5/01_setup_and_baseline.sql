-- INSY 8311 | Assignment 5: Registrar Module 2.0
-- Phase 0. Run as LECTURER in XEPDB1. Safe when Assignment 4 objects exist.
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK ON

DECLARE
    v_count PLS_INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'REGISTRAR_LOG';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'~CREATE TABLE registrar_log (
            log_id NUMBER PRIMARY KEY,
            action VARCHAR2(30) NOT NULL CHECK (action IN
                ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE')),
            student_id NUMBER, course_id NUMBER, details VARCHAR2(400),
            logged_by VARCHAR2(30) DEFAULT USER, logged_at DATE DEFAULT SYSDATE
        )~';
    END IF;
    SELECT COUNT(*) INTO v_count FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE';
    END IF;
END;
/

PROMPT === Tuition baseline: students 1001-1010 ===
SELECT s.student_id, s.first_name || ' ' || s.last_name AS student_name,
       COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
       NVL(SUM(CASE WHEN e.status = 'Active' THEN c.credits END), 0) AS total_credits,
       NVL(SUM(CASE WHEN e.status = 'Active' THEN c.credits END), 0) * 150000 AS tuition_rwf
FROM students s
LEFT JOIN enrollments e ON e.student_id = s.student_id
LEFT JOIN courses c ON c.course_id = e.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;

PROMPT === Computer Science grade distribution baseline ===
SELECT c.course_code,
       COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS grade_a,
       COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS grade_b,
       COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS grade_c,
       COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS grade_d,
       COUNT(CASE WHEN e.score < 60 THEN 1 END) AS grade_f,
       COUNT(CASE WHEN e.score IS NULL THEN 1 END) AS ungraded
FROM courses c LEFT JOIN enrollments e ON e.course_id = c.course_id
WHERE UPPER(c.department) = 'COMPUTER SCIENCE'
GROUP BY c.course_code ORDER BY c.course_code;

PROMPT === Existing standalone routines to replace ===
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION','PROCEDURE')
ORDER BY object_type, object_name;
