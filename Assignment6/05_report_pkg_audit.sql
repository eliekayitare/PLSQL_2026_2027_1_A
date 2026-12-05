-- ============================================================
-- Assignment 6 - Phase 4: report_pkg.audit_report
-- Author : Ntwari Bukombe Fiston | ID: 29703
--
-- !! BEFORE RUNNING !!
-- This script re-creates report_pkg. Paste the specification and body of your
-- EXISTING Assignment 5 procedures/functions where marked with  <<A5 ...>>,
-- otherwise they will be lost when the package is replaced.
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE report_pkg AS
  -- <<A5 SPECIFICATION: paste your existing procedure/function declarations here>>

  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
  -- <<A5 BODY: paste your existing procedure/function bodies here>>

  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
    -- outer cursor: distinct enrollments with audit rows since p_since
    CURSOR c_enr IS
      SELECT a.enrollment_id,
             MAX(a.student_id) AS student_id,
             MAX(a.course_id)  AS course_id
      FROM   enrollment_audit a
      WHERE  a.changed_at >= p_since
      GROUP  BY a.enrollment_id
      ORDER  BY a.enrollment_id;

    -- inner cursor with parameter: the audit rows in the order they happened
    CURSOR c_chg(p_enrollment_id NUMBER) IS
      SELECT *
      FROM   enrollment_audit
      WHERE  enrollment_id = p_enrollment_id
      AND    changed_at >= p_since
      ORDER  BY audit_id;

    r_enr     c_enr%ROWTYPE;
    v_student VARCHAR2(100);
    v_code    courses.course_code%TYPE;
    v_i       PLS_INTEGER := 0;
    v_u       PLS_INTEGER := 0;
    v_d       PLS_INTEGER := 0;

    FUNCTION fmt(p_num NUMBER) RETURN VARCHAR2 IS
    BEGIN
      RETURN NVL(TO_CHAR(p_num, 'FM990.0'), '-');
    END fmt;
  BEGIN
    OPEN c_enr;
    LOOP
      FETCH c_enr INTO r_enr;
      EXIT WHEN c_enr%NOTFOUND;

      BEGIN
        SELECT first_name || ' ' || last_name INTO v_student
        FROM   students WHERE student_id = r_enr.student_id;
      EXCEPTION WHEN NO_DATA_FOUND THEN v_student := '(unknown student)';
      END;
      BEGIN
        SELECT course_code INTO v_code
        FROM   courses WHERE course_id = r_enr.course_id;
      EXCEPTION WHEN NO_DATA_FOUND THEN v_code := '(unknown course)';
      END;

      DBMS_OUTPUT.PUT_LINE('Enrollment ' || r_enr.enrollment_id || ' | ' ||
                           v_student || ' | ' || v_code);

      FOR r IN c_chg(r_enr.enrollment_id) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || r.action ||
          ' | score ' || fmt(r.old_score) || ' -> ' || fmt(r.new_score) ||
          ' | grade ' || NVL(r.old_grade, '-') || ' -> ' || NVL(r.new_grade, '-') ||
          ' | by ' || r.changed_by ||
          ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

        v_i := v_i + CASE r.action WHEN 'I' THEN 1 ELSE 0 END;
        v_u := v_u + CASE r.action WHEN 'U' THEN 1 ELSE 0 END;
        v_d := v_d + CASE r.action WHEN 'D' THEN 1 ELSE 0 END;
      END LOOP;
    END LOOP;
    CLOSE c_enr;

    DBMS_OUTPUT.PUT_LINE('Total reported: inserts=' || v_i ||
                         ', updates=' || v_u || ', deletes=' || v_d);
  END audit_report;
END report_pkg;
/
SHOW ERRORS PACKAGE report_pkg
SHOW ERRORS PACKAGE BODY report_pkg
