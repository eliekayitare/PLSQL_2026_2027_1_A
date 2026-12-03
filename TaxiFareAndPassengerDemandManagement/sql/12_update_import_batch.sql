
-- =====================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 12_update_import_batch.sql
-- PURPOSE: Update the first import batch statistics
-- =====================================================

UPDATE IMPORT_BATCHES
SET
    TOTAL_RECORDS = 1000,
    PROCESSED_RECORDS = 0,
    ACCEPTED_RECORDS = 0,
    REJECTED_RECORDS = 0,
    BATCH_STATUS = 'RUNNING',
    IMPORT_COMPLETED_AT = NULL
WHERE BATCH_ID = 1;

COMMIT;

-- Verify the updated batch
SELECT
    BATCH_ID,
    TOTAL_RECORDS,
    PROCESSED_RECORDS,
    ACCEPTED_RECORDS,
    REJECTED_RECORDS,
    BATCH_STATUS,
    IMPORT_STARTED_AT,
    IMPORT_COMPLETED_AT
FROM IMPORT_BATCHES
WHERE BATCH_ID = 1;
