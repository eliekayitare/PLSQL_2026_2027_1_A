-- =====================================================================
-- 09_grants_app.sql  –  what the backend account AGRI_APP may use
-- Run as AGRI (via install.sql).
-- The backend should run  ALTER SESSION SET CURRENT_SCHEMA = AGRI  after
-- connecting, so it can call AGRI_REPORT_PKG... without the AGRI. prefix.
-- =====================================================================
GRANT EXECUTE ON AGRI_UTIL_PKG     TO AGRI_APP;
GRANT EXECUTE ON AGRI_SEC_PKG      TO AGRI_APP;
GRANT EXECUTE ON AGRI_DATA_PKG     TO AGRI_APP;
GRANT EXECUTE ON AGRI_LOAD_PKG     TO AGRI_APP;
GRANT EXECUTE ON AGRI_VALIDATE_PKG TO AGRI_APP;
GRANT EXECUTE ON AGRI_REPORT_PKG   TO AGRI_APP;
GRANT EXECUTE ON AGRI_ML_PKG       TO AGRI_APP;

-- read-only reference data for drop-down lists
GRANT SELECT ON PROVINCE    TO AGRI_APP;
GRANT SELECT ON DISTRICT    TO AGRI_APP;
GRANT SELECT ON CROP        TO AGRI_APP;
GRANT SELECT ON AGRI_SEASON TO AGRI_APP;
GRANT SELECT ON REF_CODE    TO AGRI_APP;
GRANT SELECT ON APP_ROLE    TO AGRI_APP;
-- summary views for charts (no personal or account data)
GRANT SELECT ON V_YIELD_SUMMARY     TO AGRI_APP;
GRANT SELECT ON V_SEASON_PRODUCTION TO AGRI_APP;
GRANT SELECT ON V_OPEN_DQ_ISSUES    TO AGRI_APP;
