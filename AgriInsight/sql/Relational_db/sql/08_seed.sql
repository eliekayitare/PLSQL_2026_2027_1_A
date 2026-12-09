-- =====================================================================
-- 08_seed.sql  –  roles, seasons and the first administrator
-- Run as AGRI (via install.sql). Safe to re-run: existing rows are kept.
-- Season dates follow the AHS 2024 reference period (September 2023 – August 2024).
-- =====================================================================

MERGE INTO APP_ROLE r
USING (SELECT 'GENERAL_USER' AS ROLE_CODE, 'General User' AS ROLE_NAME, 1 AS ROLE_LEVEL,
              'View and search records, reports and charts; request yield estimates' AS DESCRIPTION FROM DUAL
       UNION ALL
       SELECT 'DATA_OFFICER', 'Data Officer', 2,
              'Register and update farmers, farms, plots, crops, seasons and production; run validation; see own audit entries' FROM DUAL
       UNION ALL
       SELECT 'ADMINISTRATOR', 'Administrator', 3,
              'Manage users and roles, restricted operations, full audit log, model versions, dataset loading' FROM DUAL) s
ON (r.ROLE_CODE = s.ROLE_CODE)
WHEN NOT MATCHED THEN INSERT (ROLE_CODE, ROLE_NAME, ROLE_LEVEL, DESCRIPTION)
     VALUES (s.ROLE_CODE, s.ROLE_NAME, s.ROLE_LEVEL, s.DESCRIPTION);

MERGE INTO AGRI_SEASON t
USING (SELECT '2024A' AS SEASON_CODE, 2024 AS AGRIC_YEAR, 'A' AS SEASON_LETTER, 'Season A 2024' AS SEASON_NAME,
              DATE '2023-09-01' AS START_DATE, DATE '2024-02-29' AS END_DATE, 1 AS SOURCE_SEASON_NO FROM DUAL
       UNION ALL
       SELECT '2024B', 2024, 'B', 'Season B 2024', DATE '2024-03-01', DATE '2024-06-30', 2 FROM DUAL
       UNION ALL
       SELECT '2024C', 2024, 'C', 'Season C 2024', DATE '2024-07-01', DATE '2024-08-31', 3 FROM DUAL) s
ON (t.SEASON_CODE = s.SEASON_CODE)
WHEN NOT MATCHED THEN INSERT (SEASON_CODE, AGRIC_YEAR, SEASON_LETTER, SEASON_NAME, START_DATE, END_DATE, SOURCE_SEASON_NO)
     VALUES (s.SEASON_CODE, s.AGRIC_YEAR, s.SEASON_LETTER, s.SEASON_NAME, s.START_DATE, s.END_DATE, s.SOURCE_SEASON_NO);

-- First administrator. The password hash is a placeholder: the backend must set a real
-- hash with AGRI_SEC_PKG.SET_PASSWORD_HASH('admin', <bcrypt hash>) before first login.
MERGE INTO APP_USER u
USING (SELECT 'admin' AS USERNAME FROM DUAL) s
ON (u.USERNAME = s.USERNAME)
WHEN NOT MATCHED THEN INSERT (USERNAME, FULL_NAME, EMAIL, PASSWORD_HASH, ROLE_CODE)
     VALUES ('admin', 'System Administrator', NULL, '!PLACEHOLDER-SET-BY-BACKEND!', 'ADMINISTRATOR');

COMMIT;
