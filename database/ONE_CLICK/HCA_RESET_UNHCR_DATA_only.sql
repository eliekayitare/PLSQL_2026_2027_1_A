-- Run as HCA_OWNER: empties ONLY the UNHCR staging/production/rejected tables (before re-loading the real data).
DELETE FROM unhcr_population; DELETE FROM rejected_records; DELETE FROM stg_unhcr_population; DELETE FROM data_batches;
DELETE FROM countries WHERE iso3_code NOT IN ('BDI','COD','KEN','RWA','SSD','TZA','UGA')
  AND country_id NOT IN (SELECT country_id FROM regions) AND country_id NOT IN (SELECT country_id FROM organisations) AND country_id NOT IN (SELECT country_id FROM users_account WHERE country_id IS NOT NULL);
COMMIT;
