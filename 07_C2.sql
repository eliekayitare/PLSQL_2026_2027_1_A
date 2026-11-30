SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ============================================
-- TASK C2: Cursor attributes (%ISOPEN, %ROWCOUNT)
-- Student: AHISHAKIYE Levis | ID: 27972
-- ============================================
-- %ROWCOUNT after the loop is the number of rows FETCHED so far, not the size
-- of the table. The loop stops after 5 fetches, so it shows 5 even though the
-- table has 40 employees.
DECLARE
  CURSOR c_emp IS
    SELECT employee_id, first_name, last_name, salary
    FROM   employees
    ORDER BY salary DESC;

  v_emp c_emp%ROWTYPE;

  FUNCTION state_text(p_open IN BOOLEAN) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p_open THEN 'OPEN' ELSE 'CLOSED' END;
  END state_text;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Before OPEN : ' || state_text(c_emp%ISOPEN));
  OPEN c_emp;
  DBMS_OUTPUT.PUT_LINE('After OPEN  : ' || state_text(c_emp%ISOPEN));

  LOOP
    FETCH c_emp INTO v_emp;
    EXIT WHEN c_emp%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_emp.first_name || ' ' ||
                         v_emp.last_name || ' - ' || v_emp.salary);
    EXIT WHEN c_emp%ROWCOUNT >= 5;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('%ROWCOUNT after the loop: ' || c_emp%ROWCOUNT);
  CLOSE c_emp;
  DBMS_OUTPUT.PUT_LINE('After CLOSE : ' || state_text(c_emp%ISOPEN));
EXCEPTION
  WHEN OTHERS THEN
    IF c_emp%ISOPEN THEN CLOSE c_emp; END IF;
    RAISE;
END;
/
