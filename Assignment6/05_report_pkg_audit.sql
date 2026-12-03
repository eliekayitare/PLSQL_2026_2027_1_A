-- ============================================================
-- FILE : 05_report_pkg_audit.sql
-- Phase : Phase 4 - Audit Report in report_pkg
-- Author: Cyomoro Ruzigana Kenny | ID: 29323
-- ============================================================

CREATE OR REPLACE PACKAGE report_pkg AS
  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
    CURSOR c_outer IS
      SELECT DISTINCT a.enrollment_id, s.first_name || ' ' || s.last_name AS sname, c.course_code
      FROM   ENROLLMENT_AUDIT a
      JOIN   ENROLLMENTS e ON e.enrollment_id = a.enrollment_id
      JOIN   STUDENTS    s ON s.student_id    = e.student_id
      JOIN   COURSES     c ON c.course_id     = e.course_id
      WHERE  a.changed_at >= p_since
      ORDER BY a.enrollment_id;

    CURSOR c_inner(p_enrollment_id NUMBER) IS
      SELECT action, old_status, new_status, old_score, new_score,
             old_grade, new_grade, changed_by, changed_at
      FROM   ENROLLMENT_AUDIT
      WHERE  enrollment_id = p_enrollment_id
      AND    changed_at >= p_since
      ORDER BY changed_at, audit_id;

    v_rec    c_outer%ROWTYPE;
    v_a      c_inner%ROWTYPE;
    v_i_cnt  NUMBER := 0;
    v_u_cnt  NUMBER := 0;
    v_d_cnt  NUMBER := 0;
  BEGIN
    OPEN c_outer;
    LOOP
      FETCH c_outer INTO v_rec;
      EXIT WHEN c_outer%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_rec.enrollment_id || ' | ' || v_rec.sname || ' | ' || v_rec.course_code);
      OPEN c_inner(v_rec.enrollment_id);
      LOOP
        FETCH c_inner INTO v_a;
        EXIT WHEN c_inner%NOTFOUND;
        CASE v_a.action
          WHEN 'I' THEN v_i_cnt := v_i_cnt + 1;
          WHEN 'U' THEN v_u_cnt := v_u_cnt + 1;
          WHEN 'D' THEN v_d_cnt := v_d_cnt + 1;
        END CASE;
        DBMS_OUTPUT.PUT_LINE(
          v_a.action || ' | score ' || NVL(TO_CHAR(v_a.old_score),'NULL') || ' -> ' || NVL(TO_CHAR(v_a.new_score),'NULL') ||
          ' | grade ' || NVL(v_a.old_grade,'NULL') || ' -> ' || NVL(v_a.new_grade,'NULL') ||
          ' | by ' || v_a.changed_by || ' at ' || TO_CHAR(v_a.changed_at,'HH24:MI:SS')
        );
      END LOOP;
      CLOSE c_inner;
    END LOOP;
    CLOSE c_outer;
    DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_i_cnt || ' Updates: ' || v_u_cnt || ' Deletes: ' || v_d_cnt);
  END audit_report;
END report_pkg;
/