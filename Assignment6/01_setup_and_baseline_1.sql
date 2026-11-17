-- =====================================================================
-- Assignment 6 - Script 01 : setup and SQL baseline (Phase 0)
-- Author : Semigabo Irakoze Klevis | ID: 27974
-- Requires the Assignment 5 packages (reg_constants_pkg, reg_util_pkg,
-- report_pkg) to be installed already.
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 0.1 ENROLLMENT_AUDIT and ENROLLMENT_AUDIT_SEQ
-- Created only when missing, so the script can be run again later
-- (dropping the table would break trg_enrollments_audit).
-- The old_/new_ columns copy their data types from ENROLLMENTS, read
-- from USER_TAB_COLUMNS, instead of typing them by hand.
-- ---------------------------------------------------------------------
DECLARE
    v_count  NUMBER;
    v_start  NUMBER;
    v_sql    VARCHAR2(4000);

    -- returns the data type of one ENROLLMENTS column, e.g. NUMBER(5,2)
    FUNCTION col_type (p_column IN VARCHAR2) RETURN VARCHAR2 IS
        v_type   user_tab_columns.data_type%TYPE;
        v_len    user_tab_columns.char_length%TYPE;
        v_used   user_tab_columns.char_used%TYPE;
        v_prec   user_tab_columns.data_precision%TYPE;
        v_scale  user_tab_columns.data_scale%TYPE;
    BEGIN
        SELECT data_type, char_length, char_used, data_precision, data_scale
        INTO   v_type, v_len, v_used, v_prec, v_scale
        FROM   user_tab_columns
        WHERE  table_name  = 'ENROLLMENTS'
        AND    column_name = p_column;

        IF v_type IN ('VARCHAR2', 'CHAR') THEN
            RETURN v_type || '(' || v_len
                   || CASE WHEN v_used = 'C' THEN ' CHAR' END || ')';
        ELSIF v_type = 'NUMBER' AND v_prec IS NOT NULL THEN
            RETURN 'NUMBER(' || v_prec || ',' || NVL(v_scale, 0) || ')';
        ELSE
            RETURN v_type;
        END IF;
    END col_type;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM   user_tables
    WHERE  table_name = 'ENROLLMENT_AUDIT';

    IF v_count = 0 THEN
        v_sql := 'CREATE TABLE enrollment_audit ('
              || '  audit_id      NUMBER CONSTRAINT pk_enrollment_audit PRIMARY KEY,'
              || '  enrollment_id ' || col_type('ENROLLMENT_ID') || ','
              || '  student_id    ' || col_type('STUDENT_ID')    || ','
              || '  course_id     ' || col_type('COURSE_ID')     || ','
              || '  action        CHAR(1) NOT NULL'
              || '                CONSTRAINT ck_enrollment_audit_action'
              || '                CHECK (action IN (''I'', ''U'', ''D'')),'
              || '  old_status    ' || col_type('STATUS') || ','
              || '  new_status    ' || col_type('STATUS') || ','
              || '  old_score     ' || col_type('SCORE')  || ','
              || '  new_score     ' || col_type('SCORE')  || ','
              || '  old_grade     ' || col_type('GRADE')  || ','
              || '  new_grade     ' || col_type('GRADE')  || ','
              || '  changed_by    VARCHAR2(30) DEFAULT USER,'
              || '  changed_at    TIMESTAMP    DEFAULT SYSTIMESTAMP)';
        EXECUTE IMMEDIATE v_sql;
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists - kept.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM   user_sequences
    WHERE  sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'SELECT NVL(MAX(audit_id), 0) + 1 FROM enrollment_audit'
            INTO v_start;
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH '
                          || v_start || ' INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created, starting at ' || v_start || '.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists - kept.');
    END IF;
END;
/

-- the structure now in place, next to the ENROLLMENTS columns it copies
SELECT table_name, column_name, data_type, data_length, data_precision,
       data_scale, nullable, data_default
FROM   user_tab_columns
WHERE  table_name = 'ENROLLMENT_AUDIT'
   OR (table_name = 'ENROLLMENTS' AND column_name IN ('STATUS', 'SCORE', 'GRADE'))
ORDER  BY table_name, column_id;

SELECT constraint_name, constraint_type, search_condition
FROM   user_constraints
WHERE  table_name = 'ENROLLMENT_AUDIT';

-- =====================================================================
-- 0.2 SQL baseline: how clean is the data BEFORE any trigger exists?
-- The same three queries run again at the end (script 07).
-- =====================================================================

-- (a) Grade mismatches: graded enrollments whose stored grade is not the
--     grade rule R5 gives for the score (calculated with CASE)
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade                            AS stored_grade,
       x.correct_grade
FROM  (SELECT enrollment_id,
              CASE
                  WHEN score >= 90 THEN 'A'
                  WHEN score >= 80 THEN 'B'
                  WHEN score >= 70 THEN 'C'
                  WHEN score >= 60 THEN 'D'
                  ELSE 'F'
              END AS correct_grade
       FROM   enrollments
       WHERE  score IS NOT NULL) x
       JOIN enrollments e ON e.enrollment_id = x.enrollment_id
       JOIN students    s ON s.student_id    = e.student_id
       JOIN courses     c ON c.course_id     = e.course_id
WHERE  NVL(e.grade, '-') <> x.correct_grade
ORDER  BY e.enrollment_id;

-- (b) Capacity check: courses with more Active enrollments than seats.
--     An empty result ("no rows selected") is a valid answer.
SELECT c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses c
       JOIN enrollments e
         ON  e.course_id = c.course_id
         AND e.status    = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER  BY c.course_code;

-- (c) Formatting check: e-mail not in lower case, or a name not in
--     proper case
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER  BY student_id;

-- number of rows each baseline query returned (for the README)
SELECT
   (SELECT COUNT(*)
    FROM   enrollments
    WHERE  score IS NOT NULL
    AND    NVL(grade, '-') <> CASE
                                  WHEN score >= 90 THEN 'A'
                                  WHEN score >= 80 THEN 'B'
                                  WHEN score >= 70 THEN 'C'
                                  WHEN score >= 60 THEN 'D'
                                  ELSE 'F'
                              END)                          AS grade_mismatches,
   (SELECT COUNT(*)
    FROM  (SELECT c.course_id
           FROM   courses c
                  JOIN enrollments e
                    ON e.course_id = c.course_id AND e.status = 'Active'
           GROUP  BY c.course_id, c.max_students
           HAVING COUNT(*) > c.max_students))               AS over_capacity_courses,
   (SELECT COUNT(*)
    FROM   students
    WHERE  email      <> LOWER(email)
       OR  first_name <> INITCAP(first_name)
       OR  last_name  <> INITCAP(last_name))                AS badly_formatted_students
FROM dual;
