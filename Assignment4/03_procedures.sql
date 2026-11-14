SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE   DEFAULT NULL
-- Returns : nothing (procedure)
-- Rules   : R8, R9 (no COMMIT or ROLLBACK)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- USER and SYSDATE are written explicitly so the log always shows who did what and when.
-- Every other procedure of the module logs through this one.
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE   DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400), USER, SYSDATE);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 and hands it back in the same variable
-- Params  : p_score IN OUT NUMBER
-- Returns : nothing (the rounded value comes back in p_score)
-- Rules   : R5, R9
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- Doubling the score, rounding to a whole number and halving gives the nearest 0.5
-- (87.3 -> 174.6 -> 175 -> 87.5). A NULL stays NULL.
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/
 
-- Test block for pr_round_score: the variable holds 87.3 before and 87.5 after the call
DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('After : ' || v_score);
END;
/
 