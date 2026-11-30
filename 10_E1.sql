SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ============================================
-- TASK E1: Cursor variable (SYS_REFCURSOR), one cursor, three reports
-- Student: AHISHAKIYE Levis | ID: 27972
-- ============================================
-- v_report holds the report type. The local procedure show_report is called
-- once for each of the four cases, so the block produces all four outputs.
DECLARE
  v_cur     SYS_REFCURSOR;
  v_report  VARCHAR2(20);

  v_id      students.student_id%TYPE;
  v_name    VARCHAR2(101);
  v_gpa     students.gpa%TYPE;
  v_date    students.enrollment_date%TYPE;

  PROCEDURE show_report IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('===== Report: ' || v_report || ' =====');

    IF v_report = 'HONOURS' THEN
      OPEN v_cur FOR
        SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
        FROM   students WHERE gpa >= 3.7 ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
      OPEN v_cur FOR
        SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
        FROM   students WHERE gpa < 3.0 ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
      OPEN v_cur FOR
        SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
        FROM   students WHERE enrollment_date >= DATE '2024-09-01'
        ORDER BY enrollment_date DESC;
    ELSE
      DBMS_OUTPUT.PUT_LINE('Unknown report type');
      RETURN;                                 -- the cursor was not opened
    END IF;

    LOOP                                      -- one common loop for all reports
      FETCH v_cur INTO v_id, v_name, v_gpa, v_date;
      EXIT WHEN v_cur%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_id || ' | ' || RPAD(v_name, 22) || ' | GPA ' ||
                           NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a') || ' | ' ||
                           TO_CHAR(v_date, 'YYYY-MM-DD'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rows: ' || v_cur%ROWCOUNT);
    CLOSE v_cur;
  EXCEPTION
    WHEN OTHERS THEN
      IF v_cur%ISOPEN THEN CLOSE v_cur; END IF;
      RAISE;
  END show_report;
BEGIN
  v_report := 'HONOURS';    show_report;
  v_report := 'PROBATION';  show_report;
  v_report := 'NEW_INTAKE'; show_report;
  v_report := 'GRADUATES';  show_report;      -- any other value
END;
/
