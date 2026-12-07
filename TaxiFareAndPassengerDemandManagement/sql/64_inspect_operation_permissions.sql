SET LINESIZE 150
SET PAGESIZE 100

COLUMN operation           FORMAT A32
COLUMN object_type         FORMAT A14
COLUMN direct_security_ref FORMAT A19
COLUMN grantee             FORMAT A25
COLUMN table_name          FORMAT A32
COLUMN privilege           FORMAT A12

PROMPT 1. Which report and import objects directly reference PKG_USER_SECURITY?

SELECT o.object_name AS operation,
       o.object_type,
       CASE WHEN EXISTS (
           SELECT 1
           FROM user_dependencies d
           WHERE d.name = o.object_name
             AND d.type = o.object_type
             AND d.referenced_owner = USER
             AND d.referenced_name = 'PKG_USER_SECURITY'
             AND d.referenced_type = 'PACKAGE'
       ) THEN 'YES' ELSE 'NO' END AS direct_security_ref
FROM user_objects o
WHERE o.object_type IN ('PACKAGE BODY', 'PROCEDURE')
  AND o.object_name IN (
      'PKG_TAXI_ANALYTICS',
      'PKG_TAXI_PERIOD_REPORTS',
      'PKG_TAXI_PROCESSING',
      'PRC_CLEAN_TAXI_BATCH',
      'PRC_IMPORT_NEXT_TAXI_BATCH',
      'PRC_IMPORT_ALL_REMAINING'
  )
ORDER BY o.object_name;

PROMPT 2. Who has explicit grants on these operations or their underlying tables?

SELECT grantee, table_name, privilege
FROM user_tab_privs_made
WHERE table_name IN (
    'PKG_USER_SECURITY',
    'PKG_TAXI_ANALYTICS',
    'PKG_TAXI_PERIOD_REPORTS',
    'PKG_TAXI_PROCESSING',
    'PRC_CLEAN_TAXI_BATCH',
    'PRC_IMPORT_NEXT_TAXI_BATCH',
    'PRC_IMPORT_ALL_REMAINING',
    'TAXI_TRIPS',
    'STG_TAXI_TRIPS',
    'USER_ACCOUNTS',
    'USER_ROLE_ASSIGNMENTS'
)
ORDER BY grantee, table_name, privilege;