
SET LINESIZE 220;
SET PAGESIZE 100;

PROMPT ==========================================
PROMPT EVOLUA PRODUCT TEXT EXTRACTION
PROMPT ==========================================

-- 1. Display the original product descriptions

PROMPT 1. ORIGINAL PRODUCT DESCRIPTIONS

SELECT
    PRODUCT_DESCRIPTION
FROM STG_SALES
WHERE PRODUCT_DESCRIPTION IS NOT NULL
FETCH FIRST 15 ROWS ONLY;


-- 2. Extract the product code embedded in the text

PROMPT 2. EXTRACT PRODUCT CODE

SELECT
    PRODUCT_DESCRIPTION,
    REGEXP_SUBSTR(
        PRODUCT_DESCRIPTION,
        '^PROD-[0-9]+'
    ) AS EXTRACTED_PRODUCT_CODE
FROM STG_SALES
WHERE PRODUCT_DESCRIPTION IS NOT NULL
FETCH FIRST 15 ROWS ONLY;


-- 3. Extract the segment code and product name

PROMPT 3. EXTRACT SEGMENT AND PRODUCT NAME

SELECT
    PRODUCT_DESCRIPTION,

    REGEXP_SUBSTR(
        PRODUCT_DESCRIPTION,
        '^PROD-[0-9]+'
    ) AS EXTRACTED_PRODUCT_CODE,

    REGEXP_SUBSTR(
        PRODUCT_DESCRIPTION,
        'SEG-[0-9]+'
    ) AS EXTRACTED_SEGMENT_CODE,

    TRIM(
        REGEXP_REPLACE(
            PRODUCT_DESCRIPTION,
            '^PROD-[0-9]+[[:space:]]+SEG-[0-9]+[[:space:]]*',
            ''
        )
    ) AS EXTRACTED_PRODUCT_NAME

FROM STG_SALES
WHERE PRODUCT_DESCRIPTION IS NOT NULL
FETCH FIRST 15 ROWS ONLY;


-- 4. Identify descriptions that do not follow the expected format

PROMPT 4. INVALID PRODUCT DESCRIPTION FORMATS

SELECT
    COUNT(*) AS TOTAL_DESCRIPTIONS,

    SUM(
        CASE
            WHEN REGEXP_LIKE(
                PRODUCT_DESCRIPTION,
                '^PROD-[0-9]+[[:space:]]+SEG-[0-9]+[[:space:]]+.+$'
            )
            THEN 0
            ELSE 1
        END
    ) AS INVALID_FORMATS

FROM STG_SALES;


-- 5. Summarise missing product descriptions

PROMPT 5. MISSING PRODUCT DESCRIPTIONS

SELECT
    COUNT(*) AS TOTAL_RECORDS,
    COUNT(PRODUCT_DESCRIPTION) AS AVAILABLE_DESCRIPTIONS,
    COUNT(*) - COUNT(PRODUCT_DESCRIPTION) AS MISSING_DESCRIPTIONS
FROM STG_SALES;

PROMPT ==========================================
PROMPT TEXT EXTRACTION COMPLETED
PROMPT ==========================================
