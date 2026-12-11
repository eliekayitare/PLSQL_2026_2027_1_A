/* =====================================================================
   Kliniki360 - 13_web_user.sql
   Requires a DBA account (creates a user).

   Creates KLINIKI_WEB, the account the website uses. It can:
     * EXECUTE the Kliniki360 packages (all rules and role checks are inside)
     * SELECT the public views (facility lists, summaries, lookups)
   It cannot read or change any table directly.
   ===================================================================== */

CREATE USER kliniki_web IDENTIFIED BY "KlinikiWeb#2026";
GRANT CREATE SESSION TO kliniki_web;

-- actions (every staff action checks the session token and role itself)
GRANT EXECUTE ON kliniki.kl_app      TO kliniki_web;
GRANT EXECUTE ON kliniki.kl_security TO kliniki_web;
GRANT EXECUTE ON kliniki.kl_ussd     TO kliniki_web;
GRANT EXECUTE ON kliniki.kl_web      TO kliniki_web;

-- public read-only views
GRANT SELECT ON kliniki.v_public_facility             TO kliniki_web;
GRANT SELECT ON kliniki.v_country_summary             TO kliniki_web;
GRANT SELECT ON kliniki.v_q2_facilities_by_region     TO kliniki_web;
GRANT SELECT ON kliniki.v_q3_regions_without_hospital TO kliniki_web;
GRANT SELECT ON kliniki.v_q4_ownership_mix            TO kliniki_web;
GRANT SELECT ON kliniki.v_q5_location_quality         TO kliniki_web;
GRANT SELECT ON kliniki.v_q6_facility_services        TO kliniki_web;
GRANT SELECT ON kliniki.v_q8_status_changes           TO kliniki_web;
GRANT SELECT ON kliniki.v_coverage_forecast           TO kliniki_web;

-- drop-down lists
GRANT SELECT ON kliniki.v_lk_countries     TO kliniki_web;
GRANT SELECT ON kliniki.v_lk_regions       TO kliniki_web;
GRANT SELECT ON kliniki.v_lk_types         TO kliniki_web;
GRANT SELECT ON kliniki.v_lk_ownership     TO kliniki_web;
GRANT SELECT ON kliniki.v_lk_coord_sources TO kliniki_web;
GRANT SELECT ON kliniki.v_lk_services      TO kliniki_web;

-- privileges granted to KLINIKI_WEB
SELECT privilege, table_name FROM dba_tab_privs
WHERE grantee = 'KLINIKI_WEB' ORDER BY privilege, table_name;
