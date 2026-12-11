-- 12: the extra view for the AI feature + rights.  as PROJECT.
-- The AI program logs in as analyst1 and reads ONLY views. This view lets it answer
-- "from which country to which country" questions.

CREATE OR REPLACE VIEW v_migration_routes AS
SELECT o.country_name AS origin,
       d.country_name AS destination,
       m.year_value,
       m.migrants
  FROM migrant_stock m
  JOIN country o ON o.country_id = m.origin_id
  JOIN country d ON d.country_id = m.destination_id
  JOIN sex_ref s ON s.sex_id     = m.sex_id
 WHERE s.sex_name = 'Both sexes';

GRANT SELECT ON v_migration_routes TO analyst_user;
GRANT SELECT ON v_migration_routes TO data_entry_user;
GRANT SELECT ON v_migration_routes TO migration_admin;

-- Check (as PROJECT):
 SELECT * FROM v_migration_routes WHERE year_value = 2024 ORDER BY migrants DESC FETCH FIRST 3 ROWS ONLY;