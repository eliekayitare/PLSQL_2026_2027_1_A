
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 20_setup_security_roles.sql
-- PURPOSE: Create the three application security roles
-- DATABASE: Oracle Database 21c XE
-- ============================================================

-- MERGE prevents duplicate insertion when this script
-- is executed again.

MERGE INTO ROLES r
USING (
    SELECT
        1 AS ROLE_ID,
        'ADMINISTRATOR' AS ROLE_NAME,
        'Manages system users, roles and operations'
            AS DESCRIPTION,
        'Y' AS IS_ACTIVE
    FROM DUAL

    UNION ALL

    SELECT
        2,
        'OPERATOR',
        'Imports, cleans and manages taxi trip data',
        'Y'
    FROM DUAL

    UNION ALL

    SELECT
        3,
        'ANALYST',
        'Views analytics, reports and demand predictions',
        'Y'
    FROM DUAL

) s

ON (r.ROLE_ID = s.ROLE_ID)

WHEN NOT MATCHED THEN
    INSERT (
        ROLE_ID,
        ROLE_NAME,
        DESCRIPTION,
        IS_ACTIVE
    )
    VALUES (
        s.ROLE_ID,
        s.ROLE_NAME,
        s.DESCRIPTION,
        s.IS_ACTIVE
    );

COMMIT;


-- ============================================================
-- VERIFY THE CREATED ROLES
-- ============================================================

SELECT
    ROLE_ID,
    ROLE_NAME,
    DESCRIPTION,
    IS_ACTIVE
FROM ROLES
ORDER BY ROLE_ID;


-- ============================================================
-- VERIFY THE NUMBER OF ROLES
-- ============================================================

SELECT COUNT(*) AS TOTAL_ROLES
FROM ROLES;
