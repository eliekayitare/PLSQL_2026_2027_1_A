
SET LINESIZE 220;
SET PAGESIZE 100;

PROMPT ==========================================
PROMPT PRODUCT DATA CONSISTENCY INVESTIGATION
PROMPT ==========================================

-- 1. Compare the product number with the code
--    embedded in the product description.

PROMPT 1. PRODUCT ID MATCHING SUMMARY

SELECT
    COUNT(*) AS TOTAL_RECORDS,

    SUM(
        CASE
            WHEN PRODUCT_NO =
                 REGEXP_SUBSTR(
                     PRODUCT_DESCRIPTION,
                     '^PROD-[0-9]+'
                 )
            THEN 1
            ELSE 0
        END
    ) AS MATCHING_PRODUCT_IDS,

    SUM(
        CASE
            WHEN PRODUCT_NO <>
                 REGEXP_SUBSTR(
                     PRODUCT_DESCRIPTION,
                     '^PROD-[0-9]+'
                 )
            THEN 1
            ELSE 0
        END
    ) AS MISMATCHED_PRODUCT_IDS

FROM STG_SALES
WHERE PRODUCT_NO IS NOT NULL
  AND PRODUCT_DESCRIPTION IS NOT NULL;


-- 2. Display examples of mismatched product IDs.

PROMPT 2. SAMPLE PRODUCT ID MISMATCHES

SELECT
    PRODUCT_NO,
    REGEXP_SUBSTR(
        PRODUCT_DESCRIPTION,
        '^PROD-[0-9]+'
    ) AS DESCRIPTION_PRODUCT_ID,
    PRODUCT_DESCRIPTION
FROM STG_SALES
WHERE PRODUCT_NO <>
      REGEXP_SUBSTR(
          PRODUCT_DESCRIPTION,
          '^PROD-[0-9]+'
      )
FETCH FIRST 20 ROWS ONLY;


-- 3. Compare segment IDs.

PROMPT 3. SEGMENT ID CONSISTENCY

SELECT
    COUNT(*) AS TOTAL_RECORDS,

    SUM(
        CASE
            WHEN REGEXP_SUBSTR(
                     PRODUCT_SEGMENT,
                     'SEG-[0-9]+'
                 ) =
                 REGEXP_SUBSTR(
                     PRODUCT_DESCRIPTION,
                     'SEG-[0-9]+'
                 )
            THEN 1
            ELSE 0
        END
    ) AS MATCHING_SEGMENTS,

    SUM(
        CASE
            WHEN REGEXP_SUBSTR(
                     PRODUCT_SEGMENT,
                     'SEG-[0-9]+'
                 ) <>
                 REGEXP_SUBSTR(
                     PRODUCT_DESCRIPTION,
                     'SEG-[0-9]+'
                 )
            THEN 1
            ELSE 0
        END
    ) AS MISMATCHED_SEGMENTS

FROM STG_SALES
WHERE PRODUCT_SEGMENT IS NOT NULL
  AND PRODUCT_DESCRIPTION IS NOT NULL;

PROMPT ==========================================
PROMPT CONSISTENCY INVESTIGATION COMPLETED
PROMPT ==========================================
