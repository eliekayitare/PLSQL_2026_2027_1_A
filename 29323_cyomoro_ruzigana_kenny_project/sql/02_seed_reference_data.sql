-- =============================================================================
-- Name         : Cyomoro Ruzigana Kenny
-- ID           : 29323
-- Document     : 02_seed_reference_data.sql  —  Reference / Seed Data
-- Course       : INSY 8311 – Database Development with PL/SQL
-- Instructor   : Elie Kayitare
-- Institution  : Adventist University of Central Africa (AUCA)
-- Date         : December 2026
-- Description  : Populates lookup tables and system accounts that must
--                exist before any operational data can be loaded.
--                Run AFTER 01_create_tables.sql.
-- =============================================================================

SET SERVEROUTPUT ON;

-- =============================================================================
-- 1. INCIDENT_TYPES
--    Exactly the 13 incident codes found in the TTC dataset.
--    is_mechanical = 'YES' marks the codes counted for the fleet-inspection rule.
-- =============================================================================
INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'Mechanical',
        'Vehicle mechanical failure requiring repair or tow',
        'YES');

INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'Diversion',
        'Route diverted due to road closure or special event',
        'NO');

INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'Security',
        'Police or security-related hold on the vehicle',
        'NO');

INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'Emergency Services',
        'Vehicle held for emergency services response',
        'NO');

INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'General Delay',
        'Unspecified operational delay',
        'NO');

INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'Held By',
        'Vehicle held by another TTC vehicle or instruction',
        'NO');

INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'Investigation',
        'Vehicle held for investigation',
        'NO');

INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'Operations - Operator',
        'Operator-related operational issue',
        'NO');

INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'Collision - TTC',
        'Collision involving a TTC vehicle',
        'YES');

INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'Road Blocked - NON-TTC Collision',
        'Road blocked by non-TTC vehicle collision',
        'NO');

INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'Cleaning - Unsanitary',
        'Vehicle removed from service for cleaning',
        'NO');

INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'Utilized Off Route',
        'Vehicle diverted to service another route',
        'NO');

INSERT INTO INCIDENT_TYPES (incident_type_id, incident_code, description, is_mechanical)
VALUES (SEQ_INCIDENT_TYPES.NEXTVAL,
        'Vision',
        'Visibility-related delay (fog, glare, etc.)',
        'NO');

-- =============================================================================
-- 2. SYSTEM_USERS
--    Three user accounts — one per role — to demonstrate access control.
--    In production, passwords are managed by Oracle accounts or the application.
-- =============================================================================

-- Admin account (Transit Operations Admin)
INSERT INTO SYSTEM_USERS (
    user_id, username, full_name, email, phone,
    user_role, account_status, created_by
) VALUES (
    SEQ_SYSTEM_USERS.NEXTVAL,
    'admin_transit',
    'Transit Operations Admin',
    'admin@ttcbus.ca',
    '+1-416-555-0100',
    'ADMIN',
    'ACTIVE',
    'SYSTEM'
);

-- Dispatcher account
INSERT INTO SYSTEM_USERS (
    user_id, username, full_name, email, phone,
    user_role, account_status, created_by
) VALUES (
    SEQ_SYSTEM_USERS.NEXTVAL,
    'dispatcher_01',
    'Route Dispatcher One',
    'dispatcher01@ttcbus.ca',
    '+1-416-555-0101',
    'DISPATCHER',
    'ACTIVE',
    'admin_transit'
);

-- Passenger account (read-only)
INSERT INTO SYSTEM_USERS (
    user_id, username, full_name, email, phone,
    user_role, account_status, created_by
) VALUES (
    SEQ_SYSTEM_USERS.NEXTVAL,
    'passenger_01',
    'Sample Passenger',
    'passenger01@email.com',
    NULL,
    'PASSENGER',
    'ACTIVE',
    'admin_transit'
);

-- Inactive user (used to test Business Rule 1 — INACTIVE users are blocked)
INSERT INTO SYSTEM_USERS (
    user_id, username, full_name, email, phone,
    user_role, account_status, created_by
) VALUES (
    SEQ_SYSTEM_USERS.NEXTVAL,
    'dispatcher_old',
    'Former Dispatcher',
    'old.dispatcher@ttcbus.ca',
    NULL,
    'DISPATCHER',
    'INACTIVE',
    'admin_transit'
);

-- =============================================================================
-- 3. BUSES  (sample fleet — vehicle numbers match values seen in the dataset)
-- =============================================================================
INSERT INTO BUSES (bus_id, vehicle_no, bus_model, year_of_mfg, fleet_status)
VALUES (SEQ_BUSES.NEXTVAL, '8772',  'Nova Bus LFS',         2018, 'ACTIVE');

INSERT INTO BUSES (bus_id, vehicle_no, bus_model, year_of_mfg, fleet_status)
VALUES (SEQ_BUSES.NEXTVAL, '8407',  'Orion VII NG HEV',     2016, 'ACTIVE');

INSERT INTO BUSES (bus_id, vehicle_no, bus_model, year_of_mfg, fleet_status)
VALUES (SEQ_BUSES.NEXTVAL, '1051',  'Nova Bus LFS HEV',     2019, 'ACTIVE');

INSERT INTO BUSES (bus_id, vehicle_no, bus_model, year_of_mfg, fleet_status)
VALUES (SEQ_BUSES.NEXTVAL, '3334',  'New Flyer XE40',       2020, 'ACTIVE');

INSERT INTO BUSES (bus_id, vehicle_no, bus_model, year_of_mfg, fleet_status)
VALUES (SEQ_BUSES.NEXTVAL, '1559',  'Nova Bus LFS',         2017, 'NEEDS_INSPECTION');

INSERT INTO BUSES (bus_id, vehicle_no, bus_model, year_of_mfg, fleet_status)
VALUES (SEQ_BUSES.NEXTVAL, '9220',  'Orion VII NG',         2015, 'UNDER_MAINTENANCE');

INSERT INTO BUSES (bus_id, vehicle_no, bus_model, year_of_mfg, fleet_status)
VALUES (SEQ_BUSES.NEXTVAL, '0000',  'Generic / Unknown',    2010, 'ACTIVE');

-- =============================================================================
-- 4. DRIVERS  (sample drivers)
-- =============================================================================
INSERT INTO DRIVERS (driver_id, employee_no, full_name, license_no, hire_date, driver_status)
VALUES (SEQ_DRIVERS.NEXTVAL, 'EMP-001', 'James Okafor',      'DL-ON-44871', DATE '2015-03-10', 'ACTIVE');

INSERT INTO DRIVERS (driver_id, employee_no, full_name, license_no, hire_date, driver_status)
VALUES (SEQ_DRIVERS.NEXTVAL, 'EMP-002', 'Sandra Mensah',     'DL-ON-29932', DATE '2018-07-22', 'ACTIVE');

INSERT INTO DRIVERS (driver_id, employee_no, full_name, license_no, hire_date, driver_status)
VALUES (SEQ_DRIVERS.NEXTVAL, 'EMP-003', 'Patrick Lemiuex',   'DL-ON-61234', DATE '2020-01-05', 'ACTIVE');

INSERT INTO DRIVERS (driver_id, employee_no, full_name, license_no, hire_date, driver_status)
VALUES (SEQ_DRIVERS.NEXTVAL, 'EMP-004', 'Amina Toure',       'DL-ON-78900', DATE '2012-09-14', 'ACTIVE');

INSERT INTO DRIVERS (driver_id, employee_no, full_name, license_no, hire_date, driver_status)
VALUES (SEQ_DRIVERS.NEXTVAL, 'EMP-005', 'Ricardo Ferreira',  'DL-ON-55010', DATE '2016-04-30', 'SUSPENDED');

-- =============================================================================
-- 5. BUS_ROUTES  (top routes by frequency in the 2023 dataset)
-- =============================================================================
INSERT INTO BUS_ROUTES (route_id, route_no, route_name, start_terminal, end_terminal, is_active)
VALUES (SEQ_BUS_ROUTES.NEXTVAL, '35',  'Jane',          'Jane Station',      'Steeles Ave West',    'YES');

INSERT INTO BUS_ROUTES (route_id, route_no, route_name, start_terminal, end_terminal, is_active)
VALUES (SEQ_BUS_ROUTES.NEXTVAL, '39',  'Finch East',    'Finch Station',     'Morningside Ave',     'YES');

INSERT INTO BUS_ROUTES (route_id, route_no, route_name, start_terminal, end_terminal, is_active)
VALUES (SEQ_BUS_ROUTES.NEXTVAL, '52',  'Lawrence West', 'Lawrence West Stn', 'Humber College',      'YES');

INSERT INTO BUS_ROUTES (route_id, route_no, route_name, start_terminal, end_terminal, is_active)
VALUES (SEQ_BUS_ROUTES.NEXTVAL, '60',  'Steeles West',  'Kipling Station',   'Steeles & Hwy 427',   'YES');

INSERT INTO BUS_ROUTES (route_id, route_no, route_name, start_terminal, end_terminal, is_active)
VALUES (SEQ_BUS_ROUTES.NEXTVAL, '69',  'Warden',        'Warden Station',    'Steeles Ave East',    'YES');

INSERT INTO BUS_ROUTES (route_id, route_no, route_name, start_terminal, end_terminal, is_active)
VALUES (SEQ_BUS_ROUTES.NEXTVAL, '85',  'Sheppard East', 'Sheppard-Yonge Stn','Meadowvale Loop',     'YES');

INSERT INTO BUS_ROUTES (route_id, route_no, route_name, start_terminal, end_terminal, is_active)
VALUES (SEQ_BUS_ROUTES.NEXTVAL, '91',  'Woodbine',      'Woodbine Station',  'Steeles Ave East',    'YES');

INSERT INTO BUS_ROUTES (route_id, route_no, route_name, start_terminal, end_terminal, is_active)
VALUES (SEQ_BUS_ROUTES.NEXTVAL, '100', 'Flemingdon Park','Pape Station',     'Flemingdon Park Loop','YES');

INSERT INTO BUS_ROUTES (route_id, route_no, route_name, start_terminal, end_terminal, is_active)
VALUES (SEQ_BUS_ROUTES.NEXTVAL, '900', 'Airport Express','Kipling Station',  'Toronto Pearson',     'YES');

INSERT INTO BUS_ROUTES (route_id, route_no, route_name, start_terminal, end_terminal, is_active)
VALUES (SEQ_BUS_ROUTES.NEXTVAL, '336', 'Finch West Night','Finch West Stn',  'Alness Street',       'YES');

COMMIT;

-- =============================================================================
-- CONFIRMATION
-- =============================================================================
PROMPT
PROMPT === Seed Data Summary ===
SELECT 'INCIDENT_TYPES'  AS table_name, COUNT(*) AS rows_inserted FROM INCIDENT_TYPES  UNION ALL
SELECT 'SYSTEM_USERS',                  COUNT(*)                   FROM SYSTEM_USERS   UNION ALL
SELECT 'BUSES',                         COUNT(*)                   FROM BUSES           UNION ALL
SELECT 'DRIVERS',                       COUNT(*)                   FROM DRIVERS         UNION ALL
SELECT 'BUS_ROUTES',                    COUNT(*)                   FROM BUS_ROUTES;

PROMPT
PROMPT ============================================================
PROMPT  02_seed_reference_data.sql completed successfully.
PROMPT  Run 03_load_staging.sql next.
PROMPT ============================================================
