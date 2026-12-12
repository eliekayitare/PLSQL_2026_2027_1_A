-- =============================================================================
-- Name         : Cyomoro Ruzigana Kenny
-- ID           : 29323
-- Document     : 06_run_cleaning.sql  —  Execute Data Cleaning
-- Description  : Calls BUS_CLEAN_PKG.CLEAN_STAGING to process every row in
--                STG_BUS_DELAYS, then prints the loading report.
--                Run AFTER 05_triggers.sql (and after 03_load_staging.sql
--                has finished loading all 13,345 staging rows).

-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

PROMPT
PROMPT ============================================================
PROMPT  Starting data cleaning ...
PROMPT ============================================================
PROMPT

-- Call the cleaning procedure with batch size 1000
BEGIN
    BUS_CLEAN_PKG.clean_staging(p_batch_size => 1000);
END;
/

-- Print the loading / rejection summary report
BEGIN
    BUS_CLEAN_PKG.loading_report;
END;
/

SELECT 'TRIPS'            AS table_name, COUNT(*) AS row_count FROM TRIPS       UNION ALL
SELECT 'DELAY_LOGS',                     COUNT(*)              FROM DELAY_LOGS   UNION ALL
SELECT 'SERVICE_ALERTS',                 COUNT(*)              FROM SERVICE_ALERTS UNION ALL
SELECT 'REJECTED_RECORDS',               COUNT(*)              FROM REJECTED_RECORDS UNION ALL
SELECT 'AUDIT_LOG',                      COUNT(*)              FROM AUDIT_LOG;

PROMPT
PROMPT ============================================================
PROMPT  06_run_cleaning.sql completed.
PROMPT ============================================================

BEGIN
    BUS_CLEAN_PKG.clean_staging(1000);
END;
/