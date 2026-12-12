-- ============================================================
-- IVACMS - 05_demo_tests.sql  : run during the demo
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
  v_vid NUMBER; v_visit NUMBER; v_hid NUMBER; v_point NUMBER;
  PROCEDURE try(p_label VARCHAR2, p_code VARCHAR2) IS
  BEGIN EXECUTE IMMEDIATE p_code; DBMS_OUTPUT.PUT_LINE('OK   : '||p_label);
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED: '||p_label||' -> '||SQLERRM); END;
BEGIN
  SELECT MIN(host_id) INTO v_hid FROM hosts WHERE location_id=1;
  SELECT MIN(point_id) INTO v_point FROM access_points WHERE location_id=1;

  DBMS_OUTPUT.PUT_LINE('--- 1. Roles: guard cannot register a visitor ---');
  pkg_ivacms.login('guard1');
  try('guard registers visitor','DECLARE x NUMBER; BEGIN pkg_ivacms.register_visitor(''Test'',''1199000000099999'',NULL,NULL,x); END;');

  DBMS_OUTPUT.PUT_LINE('--- 2. Inactive account ---');
  try('login inactive guard3','BEGIN pkg_ivacms.login(''guard3''); END;');

  DBMS_OUTPUT.PUT_LINE('--- 3. Happy path ---');
  pkg_ivacms.login('reception1');
  pkg_ivacms.register_visitor('alice mukamana','1199000000088888','0788123456','alice@mail.rw',v_vid);
  pkg_ivacms.request_visit(v_vid,v_hid,'Family visit',SYSDATE-1/24,SYSDATE+3/24,v_visit);
  COMMIT;  -- needed: denied-attempt logging runs in an autonomous transaction and must see the visit
  DBMS_OUTPUT.PUT_LINE('Visit '||v_visit||' authorized before approval? '||pkg_ivacms.is_authorized(v_visit));

  DBMS_OUTPUT.PUT_LINE('--- 4. Entry before approval must fail (rule 3) ---');
  pkg_ivacms.login('guard1');
  BEGIN pkg_ivacms.record_entry(v_visit,v_point);
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED: '||SQLERRM); END;

  pkg_ivacms.login('approver1');
  pkg_ivacms.decide_visit(v_visit,'APPROVE');
  COMMIT;
  pkg_ivacms.login('guard1');
  pkg_ivacms.record_entry(v_visit,v_point);
  DBMS_OUTPUT.PUT_LINE('Entry recorded.');

  DBMS_OUTPUT.PUT_LINE('--- 5. Second entry while inside must fail (rule 6) ---');
  BEGIN pkg_ivacms.record_entry(v_visit,v_point); EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED: '||SQLERRM); END;

  pkg_reports.inside_now;
  pkg_ivacms.record_exit(v_visit);
  DBMS_OUTPUT.PUT_LINE('--- 6. Second exit must fail (rule 7) ---');
  BEGIN pkg_ivacms.record_exit(v_visit); EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED: '||SQLERRM); END;

  DBMS_OUTPUT.PUT_LINE('--- 7. Delete visitor with history (rule 9) ---');
  BEGIN DELETE FROM visitors WHERE visitor_id=v_vid; EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('BLOCKED: '||SQLERRM); END;
  COMMIT;
  pkg_ivacms.logout;
END;
/
SELECT * FROM audit_log ORDER BY audit_id DESC FETCH FIRST 8 ROWS ONLY;
SELECT * FROM alerts    ORDER BY alert_id DESC FETCH FIRST 5 ROWS ONLY;

-- Reports, charts, 3 findings, prediction
EXEC pkg_reports.status_summary;
EXEC pkg_reports.top_visitors(5);
EXEC pkg_reports.top_hosts(5);
EXEC pkg_reports.peak_hours(1);
EXEC pkg_reports.chart_daily(1,14);
EXEC pkg_reports.denied_attempts;
EXEC pkg_forecast.run(1);

-- Ask the system (needs Ollama running; otherwise it prints the data it found)
EXEC pkg_ask.ask('Who is currently inside the facility?');
EXEC pkg_ask.ask('Which people receive the most visits?');
EXEC pkg_ask.ask('What are the peak visiting days and times?');
