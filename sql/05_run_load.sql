-- Runs the load as the admin user and shows the load report: counts, rejected rows by reason, and what ended up in each table.

SET SERVEROUTPUT ON
SET LINESIZE 200 PAGESIZE 100
COLUMN reason_code FORMAT A18
COLUMN reason_text FORMAT A65
COLUMN status      FORMAT A10

DECLARE
  v_user_id users.user_id%TYPE;
BEGIN
  SELECT user_id INTO v_user_id FROM users WHERE username = 'admin';
  run_load(v_user_id);
END;
/

SELECT run_id, status, rows_read, rows_loaded, rows_rejected,
       rows_loaded + rows_rejected AS loaded_plus_rejected
FROM   load_runs
ORDER BY run_id;

SELECT reason_code, reason_text, COUNT(*) AS rows_rejected
FROM   rejected_records
WHERE  run_id = (SELECT MAX(run_id) FROM load_runs)
GROUP BY reason_code, reason_text
ORDER BY rows_rejected DESC;

SELECT 'production_records' AS table_name, COUNT(*) AS table_rows FROM production_records
UNION ALL
SELECT 'other_measures', COUNT(*) FROM other_measures
UNION ALL
SELECT 'rejected_records', COUNT(*) FROM rejected_records;

SELECT i.item_type,
       COUNT(*)            AS records,
       COUNT(p.area_harvested) AS with_area,
       COUNT(p.production) AS with_production,
       COUNT(p.yield)      AS with_yield,
       COUNT(p.stocks)     AS with_stocks
FROM   production_records p
JOIN   items i ON i.item_id = p.item_id
GROUP BY i.item_type
ORDER BY i.item_type;
