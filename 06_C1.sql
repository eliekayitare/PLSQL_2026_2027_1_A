SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ============================================
-- TASK C1: Explicit cursor with OPEN-FETCH-CLOSE and %ROWTYPE
-- Student: AHISHAKIYE Levis | ID: 27972
-- ============================================
-- The count and the GPA sum are kept inside the loop (no AVG function).
DECLARE
  CURSOR c_cohort IS
    SELECT student_id,
           first_name || ' ' || last_name AS full_name,
           email,
           gpa
    FROM   students
    WHERE  enrollment_date = DATE '2024-09-01'
    ORDER BY gpa DESC;

  v_row     c_cohort%ROWTYPE;
  v_count   NUMBER := 0;
  v_gpa_n   NUMBER := 0;     -- students that have a GPA
  v_gpa_sum NUMBER := 0;
BEGIN
  OPEN c_cohort;
  LOOP
    FETCH c_cohort INTO v_row;
    EXIT WHEN c_cohort%NOTFOUND;

    v_count := v_count + 1;
    IF v_row.gpa IS NOT NULL THEN
      v_gpa_n   := v_gpa_n + 1;
      v_gpa_sum := v_gpa_sum + v_row.gpa;
    END IF;

    DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_row.full_name || ' (' ||
                         v_row.student_id || ') | ' || v_row.email || ' | GPA ' ||
                         NVL(TO_CHAR(v_row.gpa, 'FM0.0'), 'n/a'));
  END LOOP;
  CLOSE c_cohort;

  DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
  IF v_gpa_n > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Cohort average GPA: ' ||
                         TO_CHAR(ROUND(v_gpa_sum / v_gpa_n, 2), 'FM0.00'));
  ELSE
    DBMS_OUTPUT.PUT_LINE('Cohort average GPA: n/a');
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF c_cohort%ISOPEN THEN CLOSE c_cohort; END IF;
    RAISE;
END;
/
