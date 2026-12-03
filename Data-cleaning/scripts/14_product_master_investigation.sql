
SET LINESIZE 220;
SET PAGESIZE 100;

PROMPT ==========================================
PROMPT PRODUCT MASTER INVESTIGATION
PROMPT ==========================================

-- 1. Inspect the columns in the relevant tables.
SELECT
    TABLE_NAME,
    COLUMN_NAME,
    DATA_TYPE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME IN (
    'PRODUCTS',
    'STG_SALES',
    'STG_INVENTORY',
    'INVENTORY_SNAPSHOTS'
)
ORDER BY TABLE_NAME, COLUMN_ID;

-- 2. Inspect actual product master records.
SELECT *
FROM PRODUCTS
FETCH FIRST 10 ROWS ONLY;

-- 3. Compare product numbers in sales staging
-- against the product master.
SELECT
    COUNT(*) AS TOTAL_SALES_RECORDS,
    SUM(
        CASE WHEN EXISTS (
            SELECT 1
            FROM PRODUCTS P
            WHERE P.PRODUCT_NO = S.PRODUCT_NO
        )
        THEN 1 ELSE 0 END
    ) AS PRODUCT_NO_FOUND_IN_MASTER,
    SUM(
        CASE WHEN NOT EXISTS (
            SELECT 1
            FROM PRODUCTS P
            WHERE P.PRODUCT_NO = S.PRODUCT_NO
        )
        THEN 1 ELSE 0 END
    ) AS PRODUCT_NO_NOT_FOUND_IN_MASTER
FROM STG_SALES S
WHERE S.PRODUCT_NO IS NOT NULL;

PROMPT ==========================================
PROMPT INVESTIGATION COMPLETED
PROMPT ==========================================
