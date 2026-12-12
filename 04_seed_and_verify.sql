-- 04_seed_and_verify.sql

-- 1. Provinces
INSERT INTO provinces (province_id, province_name) VALUES (1, 'Kigali City');
INSERT INTO provinces (province_id, province_name) VALUES (2, 'Eastern');
INSERT INTO provinces (province_id, province_name) VALUES (3, 'Northern');
INSERT INTO provinces (province_id, province_name) VALUES (4, 'Southern');
INSERT INTO provinces (province_id, province_name) VALUES (5, 'Western');

-- 2. Districts 
INSERT INTO districts (district_id, district_name, province_id) VALUES (1, 'Nyarugenge', 1);
INSERT INTO districts (district_id, district_name, province_id) VALUES (2, 'Gasabo', 1);
INSERT INTO districts (district_id, district_name, province_id) VALUES (3, 'Kicukiro', 1);
INSERT INTO districts (district_id, district_name, province_id) VALUES (4, 'Bugesera', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (5, 'Gatsibo', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (6, 'Kayonza', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (7, 'Kirehe', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (8, 'Ngoma', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (9, 'Nyagatare', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (10, 'Rwamagana', 2);
INSERT INTO districts (district_id, district_name, province_id) VALUES (11, 'Burera', 3);
INSERT INTO districts (district_id, district_name, province_id) VALUES (12, 'Gakenke', 3);
INSERT INTO districts (district_id, district_name, province_id) VALUES (13, 'Gicumbi', 3);
INSERT INTO districts (district_id, district_name, province_id) VALUES (14, 'Musanze', 3);
INSERT INTO districts (district_id, district_name, province_id) VALUES (15, 'Rulindo', 3);
INSERT INTO districts (district_id, district_name, province_id) VALUES (16, 'Gisagara', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (17, 'Huye', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (18, 'Kamonyi', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (19, 'Muhanga', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (20, 'Nyamagabe', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (21, 'Nyanza', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (22, 'Nyaruguru', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (23, 'Ruhango', 4);
INSERT INTO districts (district_id, district_name, province_id) VALUES (24, 'Karongi', 5);
INSERT INTO districts (district_id, district_name, province_id) VALUES (25, 'Ngororero', 5);
INSERT INTO districts (district_id, district_name, province_id) VALUES (26, 'Nyabihu', 5);
INSERT INTO districts (district_id, district_name, province_id) VALUES (27, 'Nyamasheke', 5);
INSERT INTO districts (district_id, district_name, province_id) VALUES (28, 'Rubavu', 5);
INSERT INTO districts (district_id, district_name, province_id) VALUES (29, 'Rusizi', 5);
INSERT INTO districts (district_id, district_name, province_id) VALUES (30, 'Rutsiro', 5);

-- 3. Roles
INSERT INTO roles (role_id, role_name, description) VALUES (1, 'Admin', 'Manages users and thresholds');
INSERT INTO roles (role_id, role_name, description) VALUES (2, 'Analyst', 'Views all data, updates restoration');
INSERT INTO roles (role_id, role_name, description) VALUES (3, 'Officer', 'Records incidents for assigned district');

-- 4. Users 
-- Admin (id 1)
INSERT INTO users (user_id, username, role_id, district_id, is_active) 
VALUES (1, 'admin_ivan', 1, NULL, 'Y');

-- Analyst (id 2)
INSERT INTO users (user_id, username, role_id, district_id, is_active) 
VALUES (2, 'analyst_alice', 2, NULL, 'Y');

-- Active Officer for Kigali/Nyarugenge (id 3)
INSERT INTO users (user_id, username, role_id, district_id, is_active) 
VALUES (3, 'officer_grace', 3, 1, 'Y');

-- Inactive Officer (id 4) 
INSERT INTO users (user_id, username, role_id, district_id, is_active) 
VALUES (4, 'officer_john_inactive', 3, 2, 'N');

-- 5. Thresholds for all districts 
INSERT INTO thresholds (district_id, watch_pct, warning_pct, min_discharge)
SELECT district_id, 95.00, 99.00, 0.00 FROM districts;

COMMIT;

-- VERIFICATION QUERY 
SELECT 
    table_name, 
    constraint_type, 
    COUNT(*) as count
FROM user_constraints
WHERE table_name IN (
    'PROVINCES', 'DISTRICTS', 'ROLES', 'USERS', 
    'RAINFALL_READINGS', 'DISCHARGE_READINGS', 'FLOOD_INCIDENTS', 
    'WETLAND_RESTORATION', 'THRESHOLDS', 'ALERTS', 'AUDIT_LOG', 'REJECTED_ROWS'
)
GROUP BY table_name, constraint_type
ORDER BY table_name, constraint_type;