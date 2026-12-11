/* =====================================================================
   Kliniki360 - 02_seed_reference.sql
   Fills the small lookup tables that do NOT come from the facility file:
   roles, standard ownership categories (+ the mapping of all 20 raw
   spellings found in the file), coordinate sources, services, settings
   and the USSD menu.

   Countries, regions and facility types are NOT seeded here: they are
   built from the real data by the PL/SQL load (04_kl_load.sql).
   ===================================================================== */

SET DEFINE OFF

/* ---------- Roles (citizens do not log in, so they have no role) ---------- */
INSERT INTO app_role (role_code, role_name) VALUES ('FACILITY_MANAGER', 'Facility manager');
INSERT INTO app_role (role_code, role_name) VALUES ('HEALTH_OFFICER',   'Health officer (ministry / NGO planner)');
INSERT INTO app_role (role_code, role_name) VALUES ('ADMIN',            'System administrator');

/* ---------- Standard ownership categories ---------- */
INSERT INTO ownership_type (ownership_code, ownership_name) VALUES ('GOVERNMENT',  'Government / Ministry of Health');
INSERT INTO ownership_type (ownership_code, ownership_name) VALUES ('LOCAL_AUTH',  'Local authority');
INSERT INTO ownership_type (ownership_code, ownership_name) VALUES ('FBO',         'Faith-based organisation');
INSERT INTO ownership_type (ownership_code, ownership_name) VALUES ('NGO',         'NGO / private not-for-profit');
INSERT INTO ownership_type (ownership_code, ownership_name) VALUES ('FBO_NGO',     'Faith-based organisation and NGO');
INSERT INTO ownership_type (ownership_code, ownership_name) VALUES ('GOV_NGO',     'Government and NGO');
INSERT INTO ownership_type (ownership_code, ownership_name) VALUES ('CBO',         'Community-based organisation');
INSERT INTO ownership_type (ownership_code, ownership_name) VALUES ('PARASTATAL',  'Parastatal (state-owned company)');
INSERT INTO ownership_type (ownership_code, ownership_name) VALUES ('UNKNOWN',     'Unknown (not recorded in source)');

/* ---------- All 20 raw ownership values in the file -> standard category ----------
   Decision: ministries of health under different names (MoH, MoHSS, MoHL, MoHQL,
   MoHCDGEC), Public / Publique and Govt. are all GOVERNMENT. French terms are mapped
   to their English category (Confessionnel = FBO, ONG/non-lucratif = NGO).
   Blank ownership (30,448 rows) is loaded as UNKNOWN by the load procedure. */
INSERT INTO ownership_alias (raw_value, ownership_id)
  SELECT v.raw_value, o.ownership_id
  FROM (
    SELECT 'MoH' raw_value,                        'GOVERNMENT' code FROM dual UNION ALL
    SELECT 'Publique',                             'GOVERNMENT'      FROM dual UNION ALL
    SELECT 'Public',                               'GOVERNMENT'      FROM dual UNION ALL
    SELECT 'Govt.',                                'GOVERNMENT'      FROM dual UNION ALL
    SELECT 'MoHSS',                                'GOVERNMENT'      FROM dual UNION ALL
    SELECT 'MoHL',                                 'GOVERNMENT'      FROM dual UNION ALL
    SELECT 'MoHQL',                                'GOVERNMENT'      FROM dual UNION ALL
    SELECT 'MoHCDGEC',                             'GOVERNMENT'      FROM dual UNION ALL
    SELECT 'Local authority',                      'LOCAL_AUTH'      FROM dual UNION ALL
    SELECT 'FBO',                                  'FBO'             FROM dual UNION ALL
    SELECT 'Confessionnel',                        'FBO'             FROM dual UNION ALL
    SELECT 'NGO',                                  'NGO'             FROM dual UNION ALL
    SELECT 'Private not for profit',               'NGO'             FROM dual UNION ALL
    SELECT 'ONG/non-lucratif',                     'NGO'             FROM dual UNION ALL
    SELECT 'Privé à but non lucratif',             'NGO'             FROM dual UNION ALL
    SELECT 'FBO/NGO',                              'FBO_NGO'         FROM dual UNION ALL
    SELECT 'NGO/FBO',                              'FBO_NGO'         FROM dual UNION ALL
    SELECT 'MoHL/NGO',                             'GOV_NGO'         FROM dual UNION ALL
    SELECT 'CBO',                                  'CBO'             FROM dual UNION ALL
    SELECT 'Parastatal',                           'PARASTATAL'      FROM dual
  ) v
  JOIN ownership_type o ON o.ownership_code = v.code;

/* ---------- Coordinate sources (16 raw spellings in the file -> 9 sources) ----------
   Matching is done on UPPER(TRIM(value)), so 'google earth', 'Google earth ',
   'Geonames' and 'combination' all find their row. accuracy_rank: 1 = best. */
INSERT INTO coordinate_source (source_name, accuracy_rank) VALUES ('GPS', 1);
INSERT INTO coordinate_source (source_name, accuracy_rank) VALUES ('Google Earth', 2);
INSERT INTO coordinate_source (source_name, accuracy_rank) VALUES ('OpenStreetMap', 2);
INSERT INTO coordinate_source (source_name, accuracy_rank) VALUES ('Digitized from online map', 3);
INSERT INTO coordinate_source (source_name, accuracy_rank) VALUES ('GeoNames', 3);
INSERT INTO coordinate_source (source_name, accuracy_rank) VALUES ('Combination', 3);
INSERT INTO coordinate_source (source_name, accuracy_rank) VALUES ('Encarta', 4);
INSERT INTO coordinate_source (source_name, accuracy_rank) VALUES ('Fallingrain', 4);
INSERT INTO coordinate_source (source_name, accuracy_rank) VALUES ('Other', 5);

/* ---------- Services ----------
   The source file has no service data: services are added by facility managers
   through the website. This is the list they choose from. */
INSERT INTO service (service_name) VALUES ('Outpatient consultation');
INSERT INTO service (service_name) VALUES ('Maternity and delivery');
INSERT INTO service (service_name) VALUES ('Antenatal care');
INSERT INTO service (service_name) VALUES ('Immunisation');
INSERT INTO service (service_name) VALUES ('Family planning');
INSERT INTO service (service_name) VALUES ('HIV testing and treatment');
INSERT INTO service (service_name) VALUES ('Tuberculosis care');
INSERT INTO service (service_name) VALUES ('Malaria testing and treatment');
INSERT INTO service (service_name) VALUES ('Child health and nutrition');
INSERT INTO service (service_name) VALUES ('Laboratory');
INSERT INTO service (service_name) VALUES ('Pharmacy');
INSERT INTO service (service_name) VALUES ('Emergency care');
INSERT INTO service (service_name) VALUES ('Inpatient admission');
INSERT INTO service (service_name) VALUES ('Surgery');
INSERT INTO service (service_name) VALUES ('Dental care');
INSERT INTO service (service_name) VALUES ('Mental health');

/* ---------- Settings used by business rules and triggers ---------- */
INSERT INTO app_setting VALUES ('REPORT_ALERT_COUNT',      3,   'Open citizen reports on one facility that trigger an alert and UNDER_REVIEW status');
INSERT INTO app_setting VALUES ('REPORT_ALERT_DAYS',       30,  'Window in days for counting reports for the alert above');
INSERT INTO app_setting VALUES ('REPORT_RESOLVE_DAYS',     14,  'Days an officer has to resolve a citizen report before it is escalated');
INSERT INTO app_setting VALUES ('SERVICE_EXPIRY_DAYS',     90,  'Days after which a facility service must be re-confirmed');
INSERT INTO app_setting VALUES ('DUPLICATE_DISTANCE_M',    100, 'Same name and type within this many metres in one country = duplicate');
INSERT INTO app_setting VALUES ('MAX_LOGIN_ATTEMPTS',      3,   'Wrong passwords in a row before the account is locked');
INSERT INTO app_setting VALUES ('LOCK_MINUTES',            15,  'Minutes an account stays locked after too many wrong passwords');
INSERT INTO app_setting VALUES ('SESSION_HOURS',           8,   'Hours a website login session stays valid');
INSERT INTO app_setting VALUES ('USSD_TIMEOUT_SECONDS',    180, 'A USSD session ends after this many seconds without input');
INSERT INTO app_setting VALUES ('MAX_REPORTS_PER_PHONE_DAY', 5, 'Citizen reports allowed per phone number per day (anti-spam)');
INSERT INTO app_setting VALUES ('NEAREST_RESULTS',         3,   'How many facilities the nearest-facility search returns');
INSERT INTO app_setting VALUES ('DENSITY_ALERT_PER_10K',   1,   'Alert when forecast public facilities per 10,000 people fall below this (reviewed after analysis)');

/* ---------- USSD menu tree ----------
   Main menu
     1 Find nearest facility -> 1 Clinic/health post 2 Health centre 3 Hospital 4 Any -> enter place
     2 Facility services     -> enter facility name -> pick facility
     3 Report a problem      -> enter facility name -> pick facility -> 1..4 problem type
     0 Exit */
DECLARE
  v_main   NUMBER; v_find NUMBER; v_svc NUMBER; v_rep NUMBER; v_tmp NUMBER;
BEGIN
  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (NULL, NULL, 'Kliniki360', 'MAIN_MENU', 'Kliniki360 - find health care')
  RETURNING menu_id INTO v_main;

  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_main, 1, 'Find nearest facility', 'PICK_LEVEL', 'What do you need?')
  RETURNING menu_id INTO v_find;
  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_find, 1, 'Clinic or health post', 'ENTER_PLACE', 'Enter your town, sector or a nearby facility:');
  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_find, 2, 'Health centre', 'ENTER_PLACE', 'Enter your town, sector or a nearby facility:');
  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_find, 3, 'Hospital', 'ENTER_PLACE', 'Enter your town, sector or a nearby facility:');
  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_find, 4, 'Any facility', 'ENTER_PLACE', 'Enter your town, sector or a nearby facility:');

  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_main, 2, 'Facility services', 'ENTER_PLACE', 'Enter the facility name:')
  RETURNING menu_id INTO v_svc;
  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_svc, NULL, 'Choose facility', 'PICK_FACILITY', 'Choose the facility:');

  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_main, 3, 'Report a problem', 'ENTER_PLACE', 'Enter the facility name:')
  RETURNING menu_id INTO v_rep;
  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_rep, NULL, 'Choose facility', 'PICK_FACILITY', 'Choose the facility:')
  RETURNING menu_id INTO v_tmp;
  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_tmp, 1, 'Facility is closed', 'REPORT_PROBLEM', NULL);
  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_tmp, 2, 'Wrong location', 'REPORT_PROBLEM', NULL);
  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_tmp, 3, 'Service not available', 'REPORT_PROBLEM', NULL);
  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_tmp, 4, 'Other problem', 'REPORT_PROBLEM', NULL);

  INSERT INTO ussd_menu (parent_menu_id, option_no, label, action_code, prompt_text)
  VALUES (v_main, 0, 'Exit', 'EXIT', 'Thank you for using Kliniki360.');
END;
/

COMMIT;

PROMPT Kliniki360: reference data loaded.
SELECT 'APP_ROLE' tbl, COUNT(*) n FROM app_role UNION ALL
SELECT 'OWNERSHIP_TYPE', COUNT(*) FROM ownership_type UNION ALL
SELECT 'OWNERSHIP_ALIAS', COUNT(*) FROM ownership_alias UNION ALL
SELECT 'COORDINATE_SOURCE', COUNT(*) FROM coordinate_source UNION ALL
SELECT 'SERVICE', COUNT(*) FROM service UNION ALL
SELECT 'APP_SETTING', COUNT(*) FROM app_setting UNION ALL
SELECT 'USSD_MENU', COUNT(*) FROM ussd_menu;
