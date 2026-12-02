-- =====================================================================
-- ColdChain Watch - Phase 3, Part A: test users, one or two per role
-- Run as COLDCHAIN with F5. Run it ONCE.
-- (Later the admin procedures can create users; this is just starting data.)
-- =====================================================================

-- Farmers
INSERT INTO app_users (username, full_name, role_id, district_id, is_active)
VALUES ('farmer_jean',  'Jean Habimana',    (SELECT role_id FROM roles WHERE role_name = 'FARMER'),
        (SELECT district_id FROM districts WHERE district_name = 'Musanze'), 'Y');
INSERT INTO app_users (username, full_name, role_id, district_id, is_active)
VALUES ('farmer_marie', 'Marie Uwase',      (SELECT role_id FROM roles WHERE role_name = 'FARMER'),
        (SELECT district_id FROM districts WHERE district_name = 'Nyagatare'), 'Y');

-- Transporters
INSERT INTO app_users (username, full_name, role_id, district_id, is_active)
VALUES ('transporter_paul',  'Paul Nsengiyumva', (SELECT role_id FROM roles WHERE role_name = 'TRANSPORTER'),
        (SELECT district_id FROM districts WHERE district_name = 'Kigali'), 'Y');
INSERT INTO app_users (username, full_name, role_id, district_id, is_active)
VALUES ('transporter_aline', 'Aline Mukamana',   (SELECT role_id FROM roles WHERE role_name = 'TRANSPORTER'),
        (SELECT district_id FROM districts WHERE district_name = 'Rubavu'), 'Y');

-- Market agents
INSERT INTO app_users (username, full_name, role_id, district_id, is_active)
VALUES ('market_eric',  'Eric Ndayisaba',   (SELECT role_id FROM roles WHERE role_name = 'MARKET_AGENT'),
        (SELECT district_id FROM districts WHERE district_name = 'Kigali'), 'Y');
INSERT INTO app_users (username, full_name, role_id, district_id, is_active)
VALUES ('market_grace', 'Grace Uwimana',    (SELECT role_id FROM roles WHERE role_name = 'MARKET_AGENT'),
        (SELECT district_id FROM districts WHERE district_name = 'Kigali'), 'Y');

-- An INACTIVE farmer, used in the demo to prove Rule 1 blocks inactive accounts
INSERT INTO app_users (username, full_name, role_id, district_id, is_active)
VALUES ('farmer_samuel', 'Samuel Hakizimana', (SELECT role_id FROM roles WHERE role_name = 'FARMER'),
        (SELECT district_id FROM districts WHERE district_name = 'Rubavu'), 'N');

-- Every handler (everyone except the admin) starts with a compliance score row: 0 readings, 100 %
INSERT INTO handler_compliance (user_id)
SELECT u.user_id
FROM   app_users u JOIN roles r ON r.role_id = u.role_id
WHERE  r.role_name <> 'ADMIN'
AND    NOT EXISTS (SELECT 1 FROM handler_compliance h WHERE h.user_id = u.user_id);

COMMIT;

-- Check: 8 users (1 admin + 7), 7 compliance rows
SELECT u.user_id, u.username, r.role_name, d.district_name, u.is_active
FROM   app_users u
JOIN   roles r ON r.role_id = u.role_id
LEFT   JOIN districts d ON d.district_id = u.district_id
ORDER  BY u.user_id;

SELECT COUNT(*) AS compliance_rows FROM handler_compliance;
