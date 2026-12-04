SET DEFINE OFF;
SET SERVEROUTPUT ON;

MERGE INTO compliance_rules d
USING (
    SELECT 'R01_UNLICENSED' AS rule_code, 'Property operating without a valid City of Cape Town short-term rental permit/license' AS rule_description, 90 AS max_annual_nights, 5 AS max_host_listings FROM dual UNION ALL
    SELECT 'R02_PORTFOLIO_CAP', 'Commercial host exceeding the residential portfolio cap of 5 active listings', 90, 5 FROM dual UNION ALL
    SELECT 'R03_PRICE_ANOMALY', 'Nightly tariff exceeding 3x ward median or suspiciously below R150/night', 90, 5 FROM dual UNION ALL
    SELECT 'R04_SAFETY_RISK', 'Repeated guest safety, noise, or illegal operation flags in verified reviews', 90, 5 FROM dual
) s
ON (d.rule_code = s.rule_code)
WHEN NOT MATCHED THEN
    INSERT (rule_code, rule_description, max_annual_nights, max_host_listings, is_active)
    VALUES (s.rule_code, s.rule_description, s.max_annual_nights, s.max_host_listings, 'Y');

MERGE INTO app_users d
USING (
    SELECT 'citizen_guest' AS username, 'Thabo Mokoena (Public Resident)' AS full_name, 'CITIZEN' AS role_name FROM dual UNION ALL
    SELECT 'analyst_kct', 'Amina Abrahams (Urban Data Analyst)', 'ANALYST' FROM dual UNION ALL
    SELECT 'officer_vanwyk', 'Pieter van Wyk (Municipal Compliance Officer)', 'OFFICER' FROM dual UNION ALL
    SELECT 'admin_kelly', 'Kelly Tuyisenge (System Administrator)', 'ADMIN' FROM dual
) s
ON (d.username = s.username)
WHEN NOT MATCHED THEN
    INSERT (username, full_name, role_name, is_active)
    VALUES (s.username, s.full_name, s.role_name, 'Y');

COMMIT;
EXIT;
