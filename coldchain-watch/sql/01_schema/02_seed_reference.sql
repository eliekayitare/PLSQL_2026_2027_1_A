-- =====================================================================
-- ColdChain Watch - Phase 1: reference data (small fixed lists)
-- Run as COLDCHAIN with F5. Run it ONCE (running twice gives ORA-00001).
-- =====================================================================

INSERT INTO roles (role_name) VALUES ('FARMER');
INSERT INTO roles (role_name) VALUES ('TRANSPORTER');
INSERT INTO roles (role_name) VALUES ('MARKET_AGENT');
INSERT INTO roles (role_name) VALUES ('ADMIN');

-- Coordinates are approximate town centres (Open-Meteo snaps to its own grid anyway)
INSERT INTO districts (district_name, latitude, longitude) VALUES ('Kigali',    -1.94410, 30.06190);
INSERT INTO districts (district_name, latitude, longitude) VALUES ('Musanze',   -1.49980, 29.63470);
INSERT INTO districts (district_name, latitude, longitude) VALUES ('Rubavu',    -1.70280, 29.25640);
INSERT INTO districts (district_name, latitude, longitude) VALUES ('Nyagatare', -1.29830, 30.32740);

-- Produce limits from business rule 2 (admin can change them later)
INSERT INTO produce_types (produce_name, max_temp_c) VALUES ('MILK',      4);
INSERT INTO produce_types (produce_name, max_temp_c) VALUES ('FISH',      2);
INSERT INTO produce_types (produce_name, max_temp_c) VALUES ('TOMATOES', 13);

COMMIT;

SELECT 'ROLES' AS tbl, COUNT(*) AS rows_found FROM roles
UNION ALL SELECT 'DISTRICTS',     COUNT(*) FROM districts
UNION ALL SELECT 'PRODUCE_TYPES', COUNT(*) FROM produce_types;
-- expected: 4, 4, 3
