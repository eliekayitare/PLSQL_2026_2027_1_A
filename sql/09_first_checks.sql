-- Marks extreme yearly yield jumps for review and creates drop alerts for the loaded data, run as the analyst user.

SET SERVEROUTPUT ON

DECLARE
  v_user_id users.user_id%TYPE;
  v_marked  NUMBER;
  v_alerts  NUMBER;
BEGIN
  SELECT user_id INTO v_user_id FROM users WHERE username = 'analyst';

  pkg_records.mark_yield_jumps(v_user_id, v_marked);
  pkg_alerts.scan_alerts(v_user_id, NULL, v_alerts);
  COMMIT;

  DBMS_OUTPUT.PUT_LINE('Records marked NEEDS_REVIEW: ' || v_marked);
  DBMS_OUTPUT.PUT_LINE('Drop alerts created:        ' || v_alerts);
END;
/

SELECT status, COUNT(*) AS records
FROM   production_records
GROUP BY status
ORDER BY status;

SELECT measure, COUNT(*) AS open_alerts
FROM   alerts
WHERE  status = 'OPEN'
GROUP BY measure
ORDER BY measure;
