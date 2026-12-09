-- =====================================================================
-- 01_grant_staging_to_agri.sql  –  let AGRI read the staging data
-- Run as AHS_STG (owner of the staging schema). F5 in SQL Developer.
-- Grants are direct (not through a role) because PL/SQL packages need them.
-- =====================================================================
GRANT SELECT ON ETL_LOAD_BATCH                 TO AGRI;
GRANT SELECT ON STG_HOUSEHOLD                  TO AGRI;
GRANT SELECT ON STG_HOUSEHOLD_MEMBER           TO AGRI;
GRANT SELECT ON STG_PLOT                       TO AGRI;
GRANT SELECT ON STG_PLOT_CROP                  TO AGRI;
GRANT SELECT ON STG_PLOT_INPUT_PRACTICE        TO AGRI;
GRANT SELECT ON STG_PLOT_INORGANIC_FERTILIZER  TO AGRI;
GRANT SELECT ON STG_PLOT_PESTICIDE             TO AGRI;
GRANT SELECT ON STG_CODEBOOK                   TO AGRI;
PROMPT Staging tables granted to AGRI. Next: connect as AGRI and run install.sql
