--------------------------------------------------------
--  DDL for Package Body PKG_LOAD
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STUDENT_SUPPORT"."PKG_LOAD" AS
  PROCEDURE run_load(p_user_id IN NUMBER, p_full IN VARCHAR2 DEFAULT 'N') IS
    v_start TIMESTAMP := SYSTIMESTAMP;
    v_n     NUMBER;
  BEGIN
    pkg_security.require_role(p_user_id, 'ADMIN');
    DBMS_OUTPUT.PUT_LINE('Load started ' || TO_CHAR(SYSDATE, 'DD-MON-YYYY HH24:MI:SS'));

    load_courses;

    IF UPPER(p_full) = 'Y' THEN load_students;
    ELSE DBMS_OUTPUT.PUT_LINE('students already loaded - skipped in quick mode'); END IF;

    load_enrollments;

    SELECT COUNT(*) INTO v_n FROM assessments;
    IF v_n = 0 THEN load_assessments;
    ELSE DBMS_OUTPUT.PUT_LINE('assessments already loaded - skipped'); END IF;

    SELECT COUNT(*) INTO v_n FROM student_assessments;
    IF v_n = 0 THEN load_student_assessments;
    ELSE DBMS_OUTPUT.PUT_LINE('student_assessments already loaded - skipped'); END IF;

    IF UPPER(p_full) = 'Y' THEN
      load_weekly_engagement;
    ELSE
      DBMS_OUTPUT.PUT_LINE('weekly_engagement (10.6M click rows) skipped in quick mode');
    END IF;

    DBMS_OUTPUT.PUT_LINE('--- Load report ---');
    FOR r IN (SELECT * FROM v_load_report) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.source, 30) || ' read ' || r.raw_rows
        || ' | loaded ' || r.loaded_rows || ' | rejected ' || r.rejected_rows);
      DBMS_OUTPUT.PUT_LINE('    how handled: ' || r.note);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Rejected by reason:');
    FOR j IN (SELECT source_table, reason, COUNT(*) AS n
              FROM load_rejects GROUP BY source_table, reason) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || j.source_table || ' - ' || j.reason || ' ........ ' || j.n);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Load finished in '
      || ROUND(EXTRACT(SECOND FROM (SYSTIMESTAMP - v_start))
             + 60 * EXTRACT(MINUTE FROM (SYSTIMESTAMP - v_start))) || ' s');
  END run_load;
END pkg_load;
