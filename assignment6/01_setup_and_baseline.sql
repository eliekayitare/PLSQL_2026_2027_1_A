-- ===========================================
-- SCRIPT : 01_setup_and_baseline.sql (Assignment 6, Phase 0)
-- Purpose: 0.1 audit table and sequence, 0.2 SQL baseline
-- Author : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------- Part 1: 0.1 the audit table ----------
PROMPT === 0.1 ENROLLMENT_AUDIT ===
DECLARE
  v_count NUMBER;

  -- Data type of an ENROLLMENTS column, so the audit columns always match it
  FUNCTION col_type (p_column IN VARCHAR2) RETURN VARCHAR2 IS
    v_col user_tab_columns%ROWTYPE;
  BEGIN
    SELECT * INTO v_col
    FROM   user_tab_columns
    WHERE  table_name = 'ENROLLMENTS' AND column_name = p_column;

    IF v_col.data_type = 'NUMBER' THEN
      IF v_col.data_precision IS NULL THEN
        RETURN 'NUMBER';
      END IF;
      RETURN 'NUMBER(' || v_col.data_precision || ',' || NVL(v_col.data_scale, 0) || ')';
    ELSIF v_col.data_type = 'VARCHAR2' THEN
      RETURN 'VARCHAR2(' || v_col.data_length || ')';
    END IF;
    RETURN v_col.data_type;
  END col_type;
BEGIN
  SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'ENROLLMENT_AUDIT';
  IF v_count = 0 THEN
    EXECUTE IMMEDIATE
         'CREATE TABLE enrollment_audit ('
      || ' audit_id NUMBER CONSTRAINT pk_enrollment_audit PRIMARY KEY,'
      || ' enrollment_id ' || col_type('ENROLLMENT_ID') || ','
      || ' student_id ' || col_type('STUDENT_ID') || ','
      || ' course_id ' || col_type('COURSE_ID') || ','
      || ' action CHAR(1) NOT NULL CONSTRAINT ck_audit_action CHECK (action IN (''I'', ''U'', ''D'')),'
      || ' old_status ' || col_type('STATUS') || ','
      || ' new_status ' || col_type('STATUS') || ','
      || ' old_score ' || col_type('SCORE') || ','
      || ' new_score ' || col_type('SCORE') || ','
      || ' old_grade ' || col_type('GRADE') || ','
      || ' new_grade ' || col_type('GRADE') || ','
      || ' changed_by VARCHAR2(30) DEFAULT USER,'
      || ' changed_at TIMESTAMP DEFAULT SYSTIMESTAMP)';
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists - kept.');
  END IF;

  SELECT COUNT(*) INTO v_count FROM user_sequences WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';
  IF v_count = 0 THEN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE';
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists - kept.');
  END IF;
END;
/

COLUMN column_name     FORMAT A14
COLUMN data_type       FORMAT A10
COLUMN constraint_name FORMAT A22
COLUMN search_condition FORMAT A36

SELECT column_id AS id, column_name, data_type,
       NVL(data_precision, data_length) AS len, data_scale AS scale, nullable
FROM   user_tab_columns
WHERE  table_name = 'ENROLLMENT_AUDIT'
ORDER BY column_id;

SELECT constraint_name, constraint_type AS type, search_condition
FROM   user_constraints
WHERE  table_name = 'ENROLLMENT_AUDIT'
ORDER BY constraint_type DESC, constraint_name;

-- ---------- Part 2: 0.2 SQL baseline ----------
PROMPT === 0.2a Grade mismatches ===
COLUMN student_name  FORMAT A20
COLUMN course_code   FORMAT A8
COLUMN stored_grade  FORMAT A12
COLUMN correct_grade FORMAT A13
SELECT enrollment_id, student_name, course_code, score, stored_grade, correct_grade
FROM  (SELECT e.enrollment_id,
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
       FROM   enrollments e
       JOIN   students s ON s.student_id = e.student_id
       JOIN   courses  c ON c.course_id  = e.course_id
       WHERE  e.score IS NOT NULL)
WHERE  NVL(stored_grade, '-') <> correct_grade
ORDER BY enrollment_id;

PROMPT === 0.2b Capacity check ===
SELECT c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

PROMPT === 0.2c Formatting check ===
COLUMN first_name FORMAT A14
COLUMN last_name  FORMAT A14
COLUMN email      FORMAT A34
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
OR     first_name <> INITCAP(first_name)
OR     last_name  <> INITCAP(last_name)
ORDER BY student_id;