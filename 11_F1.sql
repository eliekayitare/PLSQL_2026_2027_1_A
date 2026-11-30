SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ============================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF (score curve for course 101)
-- Student: AHISHAKIYE Levis | ID: 27972
-- ============================================
-- FOR UPDATE locks the selected rows when the cursor is opened. This protects
-- against another session changing or deleting these enrollments between our
-- FETCH and our UPDATE (a lost update). The locks stay until the transaction
-- ends: they are released by COMMIT or ROLLBACK, not when the cursor closes.
-- Here the block ends with ROLLBACK, so the curve is not saved.
DECLARE
  CURSOR c_curve IS
    SELECT enrollment_id, student_id, score, grade
    FROM   enrollments
    WHERE  course_id = 101
    AND    score IS NOT NULL
    AND    score < 80
    FOR UPDATE OF score, grade;

  v_new     NUMBER;
  v_grade   VARCHAR2(2);
  v_count   NUMBER := 0;

  FUNCTION letter(p_score IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN p_score >= 90 THEN 'A'
             WHEN p_score >= 80 THEN 'B'
             WHEN p_score >= 70 THEN 'C'
             WHEN p_score >= 60 THEN 'D'
             ELSE 'F'
           END;
  END letter;
BEGIN
  FOR r IN c_curve LOOP
    v_new   := LEAST(r.score + 3, 100);                 -- never above 100
    v_grade := letter(v_new);   -- a function declared in the block cannot be
                                -- called inside the UPDATE, so it is computed here

    UPDATE enrollments
    SET    score = v_new, grade = v_grade
    WHERE  CURRENT OF c_curve;

    v_count := v_count + 1;
    DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' ||
                         TO_CHAR(r.score, 'FM990.0') || ' (' || letter(r.score) || ') -> ' ||
                         TO_CHAR(v_new, 'FM990.0') || ' (' || letter(v_new) || ')');
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_count);
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/
