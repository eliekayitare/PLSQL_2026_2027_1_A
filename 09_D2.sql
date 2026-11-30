SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ============================================
-- TASK D2: Two-parameter cursor (staff above the department average)
-- Student: AHISHAKIYE Levis | ID: 27972
-- ============================================
DECLARE
  -- EMPLOYEES stores the department NAME, so the cursor is called with the name
  CURSOR c_above (p_department employees.department%TYPE,
                  p_min_salary employees.salary%TYPE) IS
    SELECT first_name || ' ' || last_name AS full_name, salary
    FROM   employees
    WHERE  department = p_department
    AND    salary > p_min_salary
    ORDER BY salary DESC;

  v_avg      NUMBER;
  v_listed   NUMBER;
  v_total    NUMBER := 0;
BEGIN
  FOR d IN (SELECT department_id, department_name
            FROM   departments ORDER BY department_id) LOOP
    DBMS_OUTPUT.PUT_LINE('=== ' || d.department_name || ' ===');

    SELECT AVG(salary) INTO v_avg
    FROM   employees WHERE department = d.department_name;   -- NULL if no staff

    IF v_avg IS NULL THEN
      DBMS_OUTPUT.PUT_LINE('  No staff in this department');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  Average salary: ' || TO_CHAR(ROUND(v_avg, 2), 'FM999,999,990.00'));
      v_listed := 0;
      FOR e IN c_above(d.department_name, v_avg) LOOP
        v_listed := v_listed + 1;
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(e.full_name, 22) || LPAD(e.salary, 10) ||
                             '  (+' || TO_CHAR(ROUND(e.salary - v_avg, 2), 'FM999,999,990.00') ||
                             ' above average)');
      END LOOP;
      IF v_listed = 0 THEN
        DBMS_OUTPUT.PUT_LINE('  No employee earns more than the average');
      END IF;
      v_total := v_total + v_listed;
    END IF;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total);
END;
/
