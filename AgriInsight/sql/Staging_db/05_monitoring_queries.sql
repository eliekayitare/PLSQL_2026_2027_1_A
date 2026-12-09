-- =====================================================================
-- 05_monitoring_queries.sql  –  useful queries after a load (run as AHS_STG)
-- Run one at a time with Ctrl+Enter in SQL Developer.
-- =====================================================================

-- 1. All batches with timestamps and totals
SELECT * FROM V_BATCH_SUMMARY ORDER BY LOAD_ID DESC;

-- 2. File-by-file check of the latest batch (expected vs loaded rows)
SELECT f.LOAD_ORDER, f.ENTITY_NAME, f.FILE_NAME, f.EXPECTED_ROWS, f.LOADED_ROWS, f.STATUS, f.CHECKED_AT
FROM   ETL_LOAD_FILE f
WHERE  f.LOAD_ID = (SELECT MAX(LOAD_ID) FROM ETL_LOAD_BATCH)
ORDER  BY f.LOAD_ORDER;

-- 3. How long each load took
SELECT LOAD_ID, BATCH_LABEL, STATUS, LOAD_STARTED_AT, LOAD_FINISHED_AT,
       LOAD_FINISHED_AT - LOAD_STARTED_AT AS DURATION
FROM   ETL_LOAD_BATCH ORDER BY LOAD_ID DESC;

-- 4. Data-quality findings of the latest verified batch, by rule
SELECT SEVERITY, ENTITY_NAME, RULE_ID, COLUMN_NAME, COUNT(*) AS FINDINGS
FROM   V_DQ_EXCEPTION_LATEST
GROUP  BY SEVERITY, ENTITY_NAME, RULE_ID, COLUMN_NAME
ORDER  BY SEVERITY, FINDINGS DESC;

-- 5. Compare two batches: households per district (change :old / :new)
SELECT DISTRICT,
       COUNT(CASE WHEN LOAD_ID = :old_load_id THEN 1 END) AS HH_OLD,
       COUNT(CASE WHEN LOAD_ID = :new_load_id THEN 1 END) AS HH_NEW
FROM   STG_HOUSEHOLD
WHERE  LOAD_ID IN (:old_load_id, :new_load_id)
GROUP  BY DISTRICT ORDER BY DISTRICT;

-- 6. Example analysis on the latest data: harvest by crop with labels
SELECT c.S3_Q4 AS CROP_CODE, cb.CODE_LABEL AS CROP, COUNT(*) AS PLOTS,
       ROUND(SUM(c.S3_Q20)) AS HARVEST_KG
FROM   V_PLOT_CROP_LATEST c
LEFT JOIN V_CODEBOOK_LATEST cb
       ON cb.VARIABLE_NAME = 's3_q4_1' AND cb.CODE_VALUE = TO_CHAR(c.S3_Q4)
GROUP  BY c.S3_Q4, cb.CODE_LABEL
ORDER  BY HARVEST_KG DESC NULLS LAST;

-- 7. Remove a failed or test batch (deletes all its rows)
-- EXEC AHS_STG_CTL.PURGE_BATCH(<load_id>);
