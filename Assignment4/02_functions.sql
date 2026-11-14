SET SERVEROUTPUT ON;

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- A CASE expression is tested top to bottom, so each WHEN only needs the lower bound.
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2 IS
BEGIN
    RETURN CASE
               WHEN p_score IS NULL THEN NULL
               WHEN p_score >= 90   THEN 'A'
               WHEN p_score >= 80   THEN 'B'
               WHEN p_score >= 70   THEN 'C'
               WHEN p_score >= 60   THEN 'D'
               ELSE 'F'
           END;
END fn_letter_grade;
/
