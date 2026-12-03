-- Phase 4 : report_pkg.audit_report
-- ============================================================
SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE report_pkg AS
  -- >>> paste your Assignment 5 specification items here <<<
  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
  -- >>> paste your Assignment 5 bodies here <<<

  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
    -- outer: distinct enrollments with audit rows since p_since
    CURSOR c_enr IS
      SELECT DISTINCT a.enrollment_id,
             s.first_name || ' ' || s.last_name AS student_name,
             c.course_code
      FROM   enrollment_audit a
      LEFT JOIN students s ON s.student_id = a.student_id
      LEFT JOIN courses  c ON c.course_id  = a.course_id
      WHERE  a.changed_at >= p_since
      ORDER  BY a.enrollment_id;

    -- inner: parameterised, changes in the order they happened
    CURSOR c_chg(p_enrollment_id enrollment_audit.enrollment_id%TYPE) IS
      SELECT action, old_score, new_score, old_grade, new_grade,
             changed_by, changed_at
      FROM   enrollment_audit
      WHERE  enrollment_id = p_enrollment_id
      AND    changed_at   >= p_since
      ORDER  BY audit_id;

    v_enr  c_enr%ROWTYPE;
    v_ins  PLS_INTEGER := 0;
    v_upd  PLS_INTEGER := 0;
    v_del  PLS_INTEGER := 0;
    FUNCTION f(p_n NUMBER) RETURN VARCHAR2 IS
    BEGIN
      RETURN NVL(TO_CHAR(p_n, 'FM990.0'), '-');
    END f;
  BEGIN
    OPEN c_enr;
    LOOP
      FETCH c_enr INTO v_enr;
      EXIT WHEN c_enr%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id || ' | '
                           || v_enr.student_name || ' | ' || v_enr.course_code);
      FOR r IN c_chg(v_enr.enrollment_id) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || r.action
          || ' | score ' || f(r.old_score) || ' -> ' || f(r.new_score)
          || ' | grade ' || NVL(r.old_grade, '-') || ' -> ' || NVL(r.new_grade, '-')
          || ' | by ' || r.changed_by
          || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));
        v_ins := v_ins + CASE r.action WHEN 'I' THEN 1 ELSE 0 END;
        v_upd := v_upd + CASE r.action WHEN 'U' THEN 1 ELSE 0 END;
        v_del := v_del + CASE r.action WHEN 'D' THEN 1 ELSE 0 END;
      END LOOP;
    END LOOP;
    CLOSE c_enr;
    DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_ins || ' | Updates: ' || v_upd
                         || ' | Deletes: ' || v_del);
  END audit_report;
END report_pkg;
/
