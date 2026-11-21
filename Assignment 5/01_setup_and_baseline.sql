-- Name: NZIZA Ian | ID: 29188

SET SERVEROUTPUT ON

DECLARE
    v_exists NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_exists
    FROM user_sequences
    WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
    END IF;

    SELECT COUNT(*)
    INTO v_exists
    FROM user_tables
    WHERE table_name = 'REGISTRAR_LOG';

    IF v_exists = 0 THEN
        EXECUTE IMMEDIATE q'[CREATE TABLE registrar_log (
            log_id     NUMBER PRIMARY KEY,
            action     VARCHAR2(30) NOT NULL,
            student_id NUMBER,
            course_id  NUMBER,
            details    VARCHAR2(400),
            logged_by  VARCHAR2(30) DEFAULT USER,
            logged_at  DATE DEFAULT SYSDATE,
            CONSTRAINT chk_registrar_log_action CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')))]';
    END IF;
END;
/

SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       COUNT(e.enrollment_id) AS active_enrollments,
       NVL(SUM(c.credits), 0) AS total_credits,
       NVL(SUM(c.credits), 0) * 150000 AS tuition
FROM students s
LEFT JOIN enrollments e ON e.student_id = s.student_id AND e.status = 'Active'
LEFT JOIN courses c ON c.course_id = e.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;

SELECT c.course_code,
       COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS grade_a,
       COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS grade_b,
       COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS grade_c,
       COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS grade_d,
       COUNT(CASE WHEN e.score < 60 THEN 1 END) AS grade_f,
       COUNT(CASE WHEN e.enrollment_id IS NOT NULL AND e.score IS NULL THEN 1 END) AS ungraded
FROM courses c
JOIN departments d ON d.department_id = c.department_id
LEFT JOIN enrollments e ON e.course_id = c.course_id
WHERE d.department_name = 'Computer Science'
GROUP BY c.course_code
ORDER BY c.course_code;

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;
