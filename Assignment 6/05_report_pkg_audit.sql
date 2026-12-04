-- Nziza Ian | ID: 29188
SET SERVEROUTPUT ON

-- >>> Re-create your Assignment 5 report_pkg here: paste your existing spec and body members
-- >>> where marked, then keep audit_report. Delete these marker lines afterwards.

CREATE OR REPLACE PACKAGE report_pkg AS
  -- >>> PASTE existing Assignment 5 spec members here
  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
  -- >>> PASTE existing Assignment 5 body members here

  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
    CURSOR c_enr IS
      SELECT DISTINCT a.enrollment_id, s.first_name || ' ' || s.last_name AS student_name, c.course_code
      FROM enrollment_audit a
      JOIN students s ON s.student_id = a.student_id
      JOIN courses  c ON c.course_id  = a.course_id
      WHERE a.changed_at >= p_since
      ORDER BY a.enrollment_id;

    CURSOR c_chg(p_enrollment_id enrollment_audit.enrollment_id%TYPE) IS
      SELECT audit_id, action, old_score, new_score, old_grade, new_grade, changed_by, changed_at
      FROM enrollment_audit
      WHERE enrollment_id = p_enrollment_id AND changed_at >= p_since
      ORDER BY changed_at, audit_id;

    v_enr_id enrollment_audit.enrollment_id%TYPE;
    v_name   VARCHAR2(100);
    v_code   courses.course_code%TYPE;
    v_ins    PLS_INTEGER := 0;
    v_upd    PLS_INTEGER := 0;
    v_del    PLS_INTEGER := 0;
  BEGIN
    OPEN c_enr;
    LOOP
      FETCH c_enr INTO v_enr_id, v_name, v_code;
      EXIT WHEN c_enr%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr_id || ' | ' || v_name || ' | ' || v_code);
      FOR r IN c_chg(v_enr_id) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || r.action
          || ' | score ' || NVL(TO_CHAR(r.old_score), 'NULL') || ' -> ' || NVL(TO_CHAR(r.new_score), 'NULL')
          || ' | grade ' || NVL(r.old_grade, 'NULL') || ' -> ' || NVL(r.new_grade, 'NULL')
          || ' | by ' || r.changed_by || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));
        v_ins := v_ins + CASE r.action WHEN 'I' THEN 1 ELSE 0 END;
        v_upd := v_upd + CASE r.action WHEN 'U' THEN 1 ELSE 0 END;
        v_del := v_del + CASE r.action WHEN 'D' THEN 1 ELSE 0 END;
      END LOOP;
    END LOOP;
    CLOSE c_enr;
    DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_ins || ' | Updates: ' || v_upd || ' | Deletes: ' || v_del);
  END audit_report;
END report_pkg;
/
