-- 05_profile_staging.sql
-- Step 3.5: find the real problems in the raw data BEFORE cleaning it.
-- Every query reads the staging table STG_COMTRADE_EXT (the 4 CSV files).
-- Run in the FINAL_PROJECT connection with F5 (Run Script) and read the Script Output.

-- The CSV writes decimals with a dot (6261.63). This tells Oracle to read them that way.
ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,';

PROMPT ===== P1. Rows per flow =====
SELECT flow_code, flow_desc, COUNT(*) AS row_count
FROM   stg_comtrade_ext
GROUP  BY flow_code, flow_desc
ORDER  BY flow_code;

PROMPT ===== P2. Missing values in important columns =====
SELECT COUNT(*)                                                        AS total_rows,
       SUM(CASE WHEN ref_year      IS NULL THEN 1 ELSE 0 END)          AS no_year,
       SUM(CASE WHEN flow_code     IS NULL THEN 1 ELSE 0 END)          AS no_flow,
       SUM(CASE WHEN partner_code  IS NULL THEN 1 ELSE 0 END)          AS no_partner,
       SUM(CASE WHEN cmd_code      IS NULL THEN 1 ELSE 0 END)          AS no_product,
       SUM(CASE WHEN cmd_desc      IS NULL THEN 1 ELSE 0 END)          AS no_product_name,
       SUM(CASE WHEN primary_value IS NULL THEN 1 ELSE 0 END)          AS no_trade_value,
       SUM(CASE WHEN net_wgt       IS NULL THEN 1 ELSE 0 END)          AS no_weight,
       SUM(CASE WHEN qty_unit_code = '-1'  THEN 1 ELSE 0 END)          AS no_qty_unit
FROM   stg_comtrade_ext;

PROMPT ===== P3. Wrong formats (text that is not a valid number or code) =====
SELECT SUM(CASE WHEN TO_NUMBER(ref_year DEFAULT NULL ON CONVERSION ERROR) IS NULL THEN 1 ELSE 0 END)      AS bad_year,
       SUM(CASE WHEN flow_code NOT IN ('X', 'M', 'RX') THEN 1 ELSE 0 END)                                 AS bad_flow,
       SUM(CASE WHEN NOT REGEXP_LIKE(cmd_code, '^[0-9]{4}$') THEN 1 ELSE 0 END)                           AS bad_product_code,
       SUM(CASE WHEN TO_NUMBER(partner_code DEFAULT NULL ON CONVERSION ERROR) IS NULL THEN 1 ELSE 0 END)  AS bad_partner_code,
       SUM(CASE WHEN primary_value IS NOT NULL
                 AND TO_NUMBER(primary_value DEFAULT NULL ON CONVERSION ERROR) IS NULL THEN 1 ELSE 0 END) AS bad_trade_value,
       SUM(CASE WHEN net_wgt IS NOT NULL
                 AND TO_NUMBER(net_wgt DEFAULT NULL ON CONVERSION ERROR) IS NULL THEN 1 ELSE 0 END)       AS bad_weight,
       SUM(CASE WHEN is_qty_estimated NOT IN ('true', 'false') THEN 1 ELSE 0 END)                         AS bad_qty_flag,
       SUM(CASE WHEN is_net_wgt_estimated NOT IN ('true', 'false') THEN 1 ELSE 0 END)                     AS bad_wgt_flag
FROM   stg_comtrade_ext;

PROMPT ===== P4. Duplicates (same year, flow, partner and product more than once) =====
SELECT COUNT(*) AS duplicate_groups
FROM  (SELECT ref_year, flow_code, partner_code, cmd_code
       FROM   stg_comtrade_ext
       GROUP  BY ref_year, flow_code, partner_code, cmd_code
       HAVING COUNT(*) > 1);

PROMPT ===== P5. "World" rows (partner code 0) =====
SELECT COUNT(*) AS world_rows
FROM   stg_comtrade_ext
WHERE  partner_code = '0';

PROMPT ===== P6. Rule 2: do partner rows add up to the World total? (difference in US$) =====
SELECT ref_year, flow_code,
       ROUND(SUM(CASE WHEN partner_code <> '0' THEN TO_NUMBER(primary_value) END)) AS sum_of_partners,
       ROUND(SUM(CASE WHEN partner_code =  '0' THEN TO_NUMBER(primary_value) END)) AS world_total,
       ROUND(SUM(CASE WHEN partner_code <> '0' THEN TO_NUMBER(primary_value) END)
           - SUM(CASE WHEN partner_code =  '0' THEN TO_NUMBER(primary_value) END), 2) AS difference
FROM   stg_comtrade_ext
GROUP  BY ref_year, flow_code
ORDER  BY ref_year, flow_code;

PROMPT ===== P7. Columns that never change (1 distinct value = carries no information) =====
SELECT COUNT(DISTINCT type_code)              AS type_code,
       COUNT(DISTINCT freq_code)              AS freq_code,
       COUNT(DISTINCT reporter_code)          AS reporter,
       COUNT(DISTINCT partner2_code)          AS partner2,
       COUNT(DISTINCT customs_code)           AS customs,
       COUNT(DISTINCT mot_code)               AS transport,
       COUNT(DISTINCT mos_code)               AS mos,
       COUNT(DISTINCT aggr_level)             AS aggr_level,
       COUNT(DISTINCT gross_wgt)              AS gross_wgt,
       COUNT(DISTINCT is_alt_qty_estimated)   AS alt_qty_flag,
       COUNT(DISTINCT is_reported)            AS is_reported,
       COUNT(DISTINCT is_aggregate)           AS is_aggregate
FROM   stg_comtrade_ext;

PROMPT ===== P8. Different units of quantity =====
SELECT qty_unit_code, qty_unit_abbr, COUNT(*) AS row_count
FROM   stg_comtrade_ext
GROUP  BY qty_unit_code, qty_unit_abbr
ORDER  BY row_count DESC;

PROMPT ===== P9. Product codes whose name changes between HS versions =====
SELECT COUNT(*) AS codes_with_several_names
FROM  (SELECT cmd_code
       FROM   stg_comtrade_ext
       GROUP  BY cmd_code
       HAVING COUNT(DISTINCT cmd_desc) > 1);

SELECT classification_code, MIN(ref_year) AS first_year, MAX(ref_year) AS last_year,
       COUNT(DISTINCT cmd_code) AS products
FROM   stg_comtrade_ext
GROUP  BY classification_code
ORDER  BY first_year;

PROMPT ===== P10. Very small, zero and very large trade values (possible outliers) =====
SELECT SUM(CASE WHEN TO_NUMBER(primary_value) = 0 THEN 1 ELSE 0 END)  AS zero_value_rows,
       SUM(CASE WHEN TO_NUMBER(primary_value) < 1 THEN 1 ELSE 0 END)  AS under_1_usd_rows,
       ROUND(MAX(TO_NUMBER(primary_value)))                            AS largest_value
FROM   stg_comtrade_ext
WHERE  partner_code <> '0';

SELECT * FROM (
  SELECT ref_year, flow_code, partner_desc, cmd_code,
         ROUND(TO_NUMBER(primary_value)) AS trade_value_usd
  FROM   stg_comtrade_ext
  WHERE  partner_code <> '0'
  ORDER  BY TO_NUMBER(primary_value) DESC)
WHERE ROWNUM <= 10;

PROMPT ===== P11. Weight problems =====
SELECT SUM(CASE WHEN TO_NUMBER(net_wgt) = 0 THEN 1 ELSE 0 END)   AS zero_weight,
       SUM(CASE WHEN net_wgt IS NULL THEN 1 ELSE 0 END)          AS missing_weight,
       SUM(CASE WHEN is_net_wgt_estimated = 'true' THEN 1 ELSE 0 END) AS estimated_weight,
       SUM(CASE WHEN is_qty_estimated     = 'true' THEN 1 ELSE 0 END) AS estimated_quantity
FROM   stg_comtrade_ext;

PROMPT ===== P12. CIF and FOB values reported as 0, by flow =====
SELECT flow_code,
       COUNT(*)                                                    AS row_count,
       SUM(CASE WHEN TO_NUMBER(cif_value) = 0 THEN 1 ELSE 0 END)   AS cif_zero,
       SUM(CASE WHEN TO_NUMBER(fob_value) = 0 THEN 1 ELSE 0 END)   AS fob_zero
FROM   stg_comtrade_ext
GROUP  BY flow_code
ORDER  BY flow_code;
