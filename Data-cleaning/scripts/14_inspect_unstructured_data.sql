
SET LINESIZE 220;
SET PAGESIZE 100;

PROMPT ==========================================
PROMPT SALES AND INVENTORY PRODUCT COMPARISON
PROMPT ==========================================

-- 1. Check whether sales product numbers exist in inventory.
SELECT
    COUNT(*) AS TOTAL_SALES_RECORDS,
    SUM(
        CASE
            WHEN EXISTS (
                SELECT 1
                FROM STG_INVENTORY i
                WHERE i.PRODUCT_NO = s.PRODUCT_NO
            )
            THEN 1 ELSE 0
        END
    ) AS FOUND_IN_INVENTORY,
    SUM(
        CASE
            WHEN NOT EXISTS (
                SELECT 1
                FROM STG_INVENTORY i
                WHERE i.PRODUCT_NO = s.PRODUCT_NO
            )
            THEN 1 ELSE 0
        END
    ) AS NOT_FOUND_IN_INVENTORY
FROM STG_SALES s
WHERE s.PRODUCT_NO IS NOT NULL;

PROMPT ==========================================
PROMPT 2. CHECK PRODUCT DESCRIPTION CONSISTENCY
PROMPT ==========================================

-- Check whether the description for a sales product
-- agrees with the description stored in inventory.
SELECT
    COUNT(*) AS MATCHED_PRODUCT_NUMBERS,
    SUM(
        CASE
            WHEN EXISTS (
                SELECT 1
                FROM STG_INVENTORY i
                WHERE i.PRODUCT_NO = s.PRODUCT_NO
                  AND i.PRODUCT_DESCRIPTION = s.PRODUCT_DESCRIPTION
            )
            THEN 1 ELSE 0
        END
    ) AS MATCHING_DESCRIPTIONS,
    SUM(
        CASE
            WHEN NOT EXISTS (
                SELECT 1
                FROM STG_INVENTORY i
                WHERE i.PRODUCT_NO = s.PRODUCT_NO
                  AND i.PRODUCT_DESCRIPTION = s.PRODUCT_DESCRIPTION
            )
            THEN 1 ELSE 0
        END
    ) AS DIFFERENT_DESCRIPTIONS
FROM STG_SALES s
WHERE s.PRODUCT_NO IS NOT NULL
  AND s.PRODUCT_DESCRIPTION IS NOT NULL;

PROMPT ==========================================
PROMPT 3. SAMPLE SALES PRODUCT RECORDS
PROMPT ==========================================

SELECT
    s.PRODUCT_NO,
    s.PRODUCT_DESCRIPTION,
    REGEXP_SUBSTR(s.PRODUCT_DESCRIPTION, '^PROD-[0-9]+')
        AS DESCRIPTION_PRODUCT_ID
FROM STG_SALES s
FETCH FIRST 15 ROWS ONLY;

PROMPT ==========================================
PROMPT COMPARISON COMPLETED
PROMPT ==========================================
    