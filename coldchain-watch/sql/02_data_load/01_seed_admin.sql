-- =====================================================================
-- ColdChain Watch - Phase 2: the first application user (an Admin)
-- Run as COLDCHAIN with F5. Run it ONCE.
-- This is an APPLICATION user (a row in APP_USERS), not an Oracle login.
-- =====================================================================
INSERT INTO app_users (username, full_name, role_id, district_id, is_active)
VALUES ('admin_nicole',
        'IRAKOZE Nicole Promesse (Admin)',
        (SELECT role_id     FROM roles     WHERE role_name     = 'ADMIN'),
        (SELECT district_id FROM districts WHERE district_name = 'Kigali'),
        'Y');

COMMIT;

SELECT u.user_id, u.username, r.role_name, u.is_active
FROM   app_users u JOIN roles r ON r.role_id = u.role_id;
-- expected: 1 row -> admin_nicole | ADMIN | Y
