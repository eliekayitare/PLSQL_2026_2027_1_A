-- ===========================================
-- script  : 01_setup_and_baseline
-- purpose : create enrollment_audit table and sequence; capture baseline
--           state before triggers are added
-- author  : David Iyera
-- id      : 28055
-- ===========================================

SET SERVEROUTPUT ON;

-- Create the audit table that AFTER triggers will write to
DECLARE
    v_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_exists FROM user_tables WHERE table_name = 'ENROLLMENT_AUDIT';
    IF v_exists = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE enrollment_audit (
                audit_id      NUMBER PRIMARY KEY,
                enrollment_id NUMBER,
                student_id    NUMBER,
                course_id     NUMBER,
                action        CHAR(1) NOT NULL,       -- I=insert, U=update, D=delete
                old_status    VARCHAR2(20),
                new_status    VARCHAR2(20),
                old_score     NUMBER,
                new_score     NUMBER,
                old_grade     VARCHAR2(2),
                new_grade     VARCHAR2(2),
                changed_by    VARCHAR2(30) DEFAULT USER,
                changed_at    DATE         DEFAULT SYSDATE,
                CONSTRAINT ck_audit_action CHECK (action IN (''I'',''U'',''D''))
            )';
        DBMS_OUTPUT.PUT_LINE('enrollment_audit table created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('enrollment_audit already exists.');
    END IF;
END;
/

DECLARE
    v_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_exists FROM user_sequences WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';
    IF v_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('enrollment_audit_seq created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('enrollment_audit_seq already exists.');
    END IF;
END;
/

-- Baseline: current active enrollment count per course
SELECT c.course_code, c.course_name, c.max_students,
       COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_count
  FROM courses c
  LEFT JOIN enrollments e ON e.course_id = c.course_id
 GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
 ORDER BY c.course_code;

-- Baseline: existing audit rows (should be 0 before go-live)
SELECT COUNT(*) AS existing_audit_rows FROM enrollment_audit;
