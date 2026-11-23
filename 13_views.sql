-- 13_views.sql
-- Step 6.1: the views that answer the 6 questions. The chatbot reads ONLY from these views.
-- Rule 3 is applied here: "exports" always means flow X; re-exports (RX) are never counted as exports.
-- Run in the FINAL_PROJECT connection with F5 (Run Script).

------------------------------------------------------------------------------
-- Helper: one name per product, the name from its newest HS version (H6 > H5 > H4)
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_product_names AS
SELECT hs_code,
       MAX(description) KEEP (DENSE_RANK LAST ORDER BY classification_code) AS product_name
FROM   product_descriptions
GROUP  BY hs_code;

------------------------------------------------------------------------------
-- For unexpected questions: every trade row in readable form
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_trade_detail AS
SELECT t.period_year          AS trade_year,
       t.flow_code,
       f.flow_name,
       t.partner_code,
       c.iso3                 AS partner_iso,
       c.country_name         AS partner_name,
       k.continent_name       AS partner_continent,
       t.hs_code,
       n.product_name,
       SUBSTR(t.hs_code, 1, 2) AS hs_chapter,
       t.classification_code  AS hs_version,
       t.trade_value_usd,
       t.net_weight_kg,
       t.quantity,
       u.unit_abbr            AS quantity_unit,
       t.qty_estimated,
       t.weight_estimated
FROM   trade_records t
JOIN   flow_types f        ON f.flow_code    = t.flow_code
JOIN   countries c         ON c.country_code = t.partner_code
LEFT JOIN continents k     ON k.continent_id = c.continent_id
LEFT JOIN v_product_names n ON n.hs_code     = t.hs_code
LEFT JOIN quantity_units u ON u.unit_code    = t.qty_unit_code;

------------------------------------------------------------------------------
-- Q1. How did exports, imports and the trade balance change each year?
--     Both balances are shown: with re-exports (official style) and without (rule 3 style)
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_yearly_trade AS
SELECT period_year AS trade_year,
       ROUND(SUM(CASE WHEN flow_code = 'X'  THEN trade_value_usd ELSE 0 END)) AS exports_usd,
       ROUND(SUM(CASE WHEN flow_code = 'RX' THEN trade_value_usd ELSE 0 END)) AS reexports_usd,
       ROUND(SUM(CASE WHEN flow_code = 'M'  THEN trade_value_usd ELSE 0 END)) AS imports_usd,
       ROUND(SUM(CASE WHEN flow_code IN ('X', 'RX') THEN trade_value_usd
                      WHEN flow_code = 'M' THEN -trade_value_usd END))        AS balance_with_reexports_usd,
       ROUND(SUM(CASE WHEN flow_code = 'X' THEN trade_value_usd
                      WHEN flow_code = 'M' THEN -trade_value_usd ELSE 0 END)) AS balance_exports_only_usd
FROM   trade_records
GROUP  BY period_year;

------------------------------------------------------------------------------
-- Q2. Are exports becoming less dependent on a few products and buyer countries?
--     Top-5 share and HHI (sum of squared % shares, 0-10,000; above 2,500 = concentrated)
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_export_concentration AS
WITH prod AS (
  SELECT period_year, hs_code, SUM(trade_value_usd) AS val
  FROM   trade_records
  WHERE  flow_code = 'X'
  GROUP  BY period_year, hs_code
), prod_ranked AS (
  SELECT period_year, hs_code, val,
         ROW_NUMBER() OVER (PARTITION BY period_year ORDER BY val DESC) AS rn,
         SUM(val)     OVER (PARTITION BY period_year)                   AS total
  FROM   prod
), prod_year AS (
  SELECT period_year,
         MAX(total)                                                    AS total_exports,
         SUM(CASE WHEN rn <= 5 THEN val ELSE 0 END) / MAX(total) * 100 AS top5_products_pct,
         SUM(POWER(val / total * 100, 2))                              AS hhi_products,
         MAX(CASE WHEN rn = 1 THEN hs_code END)                        AS top_product_code,
         MAX(CASE WHEN rn = 1 THEN val / total * 100 END)              AS top_product_pct
  FROM   prod_ranked
  GROUP  BY period_year
), part AS (
  SELECT period_year, partner_code, SUM(trade_value_usd) AS val
  FROM   trade_records
  WHERE  flow_code = 'X'
  GROUP  BY period_year, partner_code
), part_ranked AS (
  SELECT period_year, partner_code, val,
         ROW_NUMBER() OVER (PARTITION BY period_year ORDER BY val DESC) AS rn,
         SUM(val)     OVER (PARTITION BY period_year)                   AS total
  FROM   part
), part_year AS (
  SELECT period_year,
         SUM(CASE WHEN rn <= 5 THEN val ELSE 0 END) / MAX(total) * 100 AS top5_partners_pct,
         SUM(POWER(val / total * 100, 2))                              AS hhi_partners,
         MAX(CASE WHEN rn = 1 THEN partner_code END)                   AS top_partner_code,
         MAX(CASE WHEN rn = 1 THEN val / total * 100 END)              AS top_partner_pct
  FROM   part_ranked
  GROUP  BY period_year
)
SELECT p.period_year                         AS trade_year,
       ROUND(p.total_exports)                AS exports_usd,
       ROUND(p.top5_products_pct, 1)         AS top5_products_pct,
       ROUND(p.hhi_products)                 AS hhi_products,
       CASE WHEN p.hhi_products > 2500 THEN 'Concentrated'
            WHEN p.hhi_products >= 1500 THEN 'Moderate'
            ELSE 'Diversified' END           AS products_level,
       p.top_product_code,
       n.product_name                        AS top_product_name,
       ROUND(p.top_product_pct, 1)           AS top_product_pct,
       ROUND(q.top5_partners_pct, 1)         AS top5_partners_pct,
       ROUND(q.hhi_partners)                 AS hhi_partners,
       CASE WHEN q.hhi_partners > 2500 THEN 'Concentrated'
            WHEN q.hhi_partners >= 1500 THEN 'Moderate'
            ELSE 'Diversified' END           AS partners_level,
       c.country_name                        AS top_partner_name,
       ROUND(q.top_partner_pct, 1)           AS top_partner_pct
FROM   prod_year p
JOIN   part_year q           ON q.period_year  = p.period_year
LEFT JOIN v_product_names n  ON n.hs_code      = p.top_product_code
LEFT JOIN countries c        ON c.country_code = q.top_partner_code;

------------------------------------------------------------------------------
-- Q3. Which products does Rwanda import that it also exports (flow X, any year 2014-2025)?
--     imports_to_exports shows when a product is mostly imported and sent back out
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_import_replacement AS
WITH py AS (
  SELECT hs_code, period_year,
         SUM(CASE WHEN flow_code = 'M' THEN trade_value_usd ELSE 0 END) AS imports,
         SUM(CASE WHEN flow_code = 'X' THEN trade_value_usd ELSE 0 END) AS exports
  FROM   trade_records
  GROUP  BY hs_code, period_year
)
SELECT py.period_year            AS trade_year,
       py.hs_code,
       n.product_name,
       ROUND(py.imports)         AS imports_usd,
       ROUND(py.exports)         AS exports_usd,
       CASE WHEN py.exports > 0 THEN ROUND(py.imports / py.exports, 2) END AS imports_to_exports
FROM   py
LEFT JOIN v_product_names n ON n.hs_code = py.hs_code
WHERE  py.imports > 0
AND    py.hs_code IN (SELECT hs_code FROM trade_records WHERE flow_code = 'X');

------------------------------------------------------------------------------
-- Q4. Which countries supply those products, and how much comes from each?
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_import_suppliers AS
SELECT t.period_year              AS trade_year,
       t.hs_code,
       n.product_name,
       c.country_name             AS supplier,
       k.continent_name           AS supplier_continent,
       ROUND(t.trade_value_usd)   AS imports_usd,
       ROUND(RATIO_TO_REPORT(t.trade_value_usd)
             OVER (PARTITION BY t.period_year, t.hs_code) * 100, 1) AS share_pct
FROM   trade_records t
JOIN   countries c              ON c.country_code = t.partner_code
LEFT JOIN continents k          ON k.continent_id = c.continent_id
LEFT JOIN v_product_names n     ON n.hs_code      = t.hs_code
WHERE  t.flow_code = 'M'
AND    t.hs_code IN (SELECT hs_code FROM trade_records WHERE flow_code = 'X');

------------------------------------------------------------------------------
-- Q5. Which products' imports grew the most between two chosen years?
--     One row per product per year; growth between any two years is calculated from it.
--     yoy_growth_pct = growth from the previous year.
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_product_imports_by_year AS
WITH py AS (
  SELECT hs_code, period_year, SUM(trade_value_usd) AS imports
  FROM   trade_records
  WHERE  flow_code = 'M'
  GROUP  BY hs_code, period_year
)
SELECT py.period_year  AS trade_year,
       py.hs_code,
       n.product_name,
       ROUND(py.imports) AS imports_usd,
       ROUND((py.imports - LAG(py.imports) OVER (PARTITION BY py.hs_code ORDER BY py.period_year))
             / NULLIF(LAG(py.imports) OVER (PARTITION BY py.hs_code ORDER BY py.period_year), 0) * 100, 1)
                       AS yoy_growth_pct,
       CASE WHEN py.hs_code IN (SELECT hs_code FROM trade_records WHERE flow_code = 'X')
            THEN 'Y' ELSE 'N' END AS rwanda_exports_it
FROM   py
LEFT JOIN v_product_names n ON n.hs_code = py.hs_code;

------------------------------------------------------------------------------
-- Q6. How did trade with African countries change compared with the rest of the world?
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_trade_by_continent AS
SELECT t.period_year      AS trade_year,
       t.flow_code,
       f.flow_name,
       CASE WHEN k.continent_name = 'Africa' THEN 'Africa' ELSE 'Rest of the world' END AS region,
       k.continent_name   AS continent,
       ROUND(SUM(t.trade_value_usd)) AS value_usd,
       ROUND(RATIO_TO_REPORT(SUM(t.trade_value_usd))
             OVER (PARTITION BY t.period_year, t.flow_code) * 100, 1) AS share_of_flow_pct
FROM   trade_records t
JOIN   flow_types f    ON f.flow_code    = t.flow_code
JOIN   countries c     ON c.country_code = t.partner_code
LEFT JOIN continents k ON k.continent_id = c.continent_id
GROUP  BY t.period_year, t.flow_code, f.flow_name,
          CASE WHEN k.continent_name = 'Africa' THEN 'Africa' ELSE 'Rest of the world' END,
          k.continent_name;

------------------------------------------------------------------------------
-- Checks
------------------------------------------------------------------------------
PROMPT ===== Q1: yearly trade =====
SELECT * FROM v_yearly_trade ORDER BY trade_year;

PROMPT ===== Q2: export concentration =====
SELECT trade_year, top5_products_pct, hhi_products, products_level, top_product_name, top_product_pct,
       top5_partners_pct, hhi_partners, partners_level, top_partner_name, top_partner_pct
FROM   v_export_concentration ORDER BY trade_year;

PROMPT ===== Q3: top 10 products imported AND exported in 2024, by imports =====
SELECT * FROM v_import_replacement WHERE trade_year = 2024
ORDER BY imports_usd DESC FETCH FIRST 10 ROWS ONLY;

PROMPT ===== Q4: suppliers of rice (1006) in 2024 =====
SELECT supplier, supplier_continent, imports_usd, share_pct
FROM   v_import_suppliers WHERE trade_year = 2024 AND hs_code = '1006'
ORDER  BY imports_usd DESC FETCH FIRST 5 ROWS ONLY;

PROMPT ===== Q5: biggest import growth 2020 -> 2024 (products Rwanda also exports, US$ change) =====
SELECT a.hs_code, a.product_name, a.imports_usd AS imports_2020, b.imports_usd AS imports_2024,
       b.imports_usd - a.imports_usd AS change_usd
FROM   v_product_imports_by_year a
JOIN   v_product_imports_by_year b ON b.hs_code = a.hs_code AND b.trade_year = 2024
WHERE  a.trade_year = 2020 AND a.rwanda_exports_it = 'Y'
ORDER  BY change_usd DESC FETCH FIRST 5 ROWS ONLY;

PROMPT ===== Q6: Africa vs rest of the world, exports (X) =====
SELECT trade_year, region, SUM(value_usd) AS exports_usd, SUM(share_of_flow_pct) AS share_pct
FROM   v_trade_by_continent WHERE flow_code = 'X'
GROUP  BY trade_year, region ORDER BY trade_year, region;
