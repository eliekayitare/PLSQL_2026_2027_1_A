-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose: Returns a student's first and last name.
-- Params: p_student_id IN NUMBER
-- Returns: VARCHAR2, or 'Unknown student'
-- Rules: None
-- Author: UMUTONI Hussina | ID: 28222
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN NUMBER
)
RETURN VARCHAR2
IS
    v_name VARCHAR2(200);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

