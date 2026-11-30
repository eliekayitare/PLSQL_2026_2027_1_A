
-- =====================================================
-- Schema: STOCK
-- Purpose: Create the four standard application roles.
-- =====================================================

MERGE INTO APP_ROLES target
USING (
    SELECT 'ADMIN' AS ROLE_NAME,
           'Manages application users, permissions and system administration.' AS DESCRIPTION
    FROM DUAL
    UNION ALL
    SELECT 'STOCK_MANAGER',
           'Manages inventory, stock movements, purchase orders and stock alerts.'
    FROM DUAL
    UNION ALL
    SELECT 'STOCK_CLERK',
           'Records stock movements and views inventory information.'
    FROM DUAL
    UNION ALL
    SELECT 'ANALYST',
           'Views stock reports, dashboards and inventory analytics.'
    FROM DUAL
) source
ON (target.ROLE_NAME = source.ROLE_NAME)
WHEN NOT MATCHED THEN
    INSERT (ROLE_NAME, DESCRIPTION)
    VALUES (source.ROLE_NAME, source.DESCRIPTION);

COMMIT;
