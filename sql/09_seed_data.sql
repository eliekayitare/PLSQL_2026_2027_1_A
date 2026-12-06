/* =====================================================================
   09_seed_data.sql         RUN AS: remit_app
   Fixed starting data: roles, actions, permissions, rule settings,
   ISO currency list and the demo user accounts.
   Demo password for every account: Pass@2026
   ===================================================================== */
-- treat the ampersand sign as plain text, not as a variable to ask for
SET DEFINE OFF
SET SERVEROUTPUT ON

-- ---------------------------------------------------------------------
-- Roles (proposal section 2)
-- ---------------------------------------------------------------------
INSERT INTO roles VALUES ('SENDER',  'Sender (Registered Client)',
  'Compares provider fees, views RWF trends, creates transfer requests, sets target-rate alerts.');
INSERT INTO roles VALUES ('OFFICER', 'Compliance & FX Officer',
  'Reviews over-limit transfers, monitors provider spreads, overrides corridor rates, audits rejected rows.');
INSERT INTO roles VALUES ('ADMIN',   'System Administrator',
  'Manages users and providers, sets regulatory ceilings, runs data loads and forecasts.');

-- ---------------------------------------------------------------------
-- Actions
-- ---------------------------------------------------------------------
INSERT INTO actions VALUES ('VIEW_QUOTES',         'See corridors, provider prices and rules');
INSERT INTO actions VALUES ('VIEW_TRENDS',         'See cost history and forecasts');
INSERT INTO actions VALUES ('VIEW_NOTIFICATIONS',  'Read own notifications');
INSERT INTO actions VALUES ('CREATE_REQUEST',      'Log a remittance request');
INSERT INTO actions VALUES ('CANCEL_REQUEST',      'Cancel own request');
INSERT INTO actions VALUES ('VIEW_OWN_REQUESTS',   'See own requests');
INSERT INTO actions VALUES ('SET_RATE_ALERT',      'Create a target-rate alert');
INSERT INTO actions VALUES ('REVIEW_REQUEST',      'Approve or reject an over-limit request');
INSERT INTO actions VALUES ('VIEW_ANOMALIES',      'See providers breaking the FX-spread threshold');
INSERT INTO actions VALUES ('SET_CORRIDOR_STATUS', 'Suspend or re-open a corridor');
INSERT INTO actions VALUES ('UPDATE_FEE',          'Override a provider fee or FX margin');
INSERT INTO actions VALUES ('VIEW_LOAD_REPORT',    'See loaded / rejected / fixed data');
INSERT INTO actions VALUES ('VIEW_AUDIT',          'See the change history');
INSERT INTO actions VALUES ('MANAGE_USERS',        'Create users, activate / deactivate accounts');
INSERT INTO actions VALUES ('MANAGE_PROVIDERS',    'Activate / deactivate providers');
INSERT INTO actions VALUES ('SET_RULE',            'Change regulatory ceilings and thresholds');
INSERT INTO actions VALUES ('UPDATE_FX_RATE',      'Change a reference FX rate');
INSERT INTO actions VALUES ('RUN_ETL',             'Load and clean the World Bank data');
INSERT INTO actions VALUES ('RUN_FORECAST',        'Re-calculate the forecasts');

-- ---------------------------------------------------------------------
-- Who may do what. To change a rule live, add or delete a row here.
-- ---------------------------------------------------------------------
INSERT INTO role_permissions
SELECT 'SENDER', action_code FROM actions
 WHERE action_code IN ('VIEW_QUOTES','VIEW_TRENDS','VIEW_NOTIFICATIONS','CREATE_REQUEST',
                       'CANCEL_REQUEST','VIEW_OWN_REQUESTS','SET_RATE_ALERT');

-- Officers can also send money themselves (that is why Rule 4 exists)
INSERT INTO role_permissions
SELECT 'OFFICER', action_code FROM actions
 WHERE action_code IN ('VIEW_QUOTES','VIEW_TRENDS','VIEW_NOTIFICATIONS','CREATE_REQUEST',
                       'CANCEL_REQUEST','VIEW_OWN_REQUESTS','SET_RATE_ALERT',
                       'REVIEW_REQUEST','VIEW_ANOMALIES','SET_CORRIDOR_STATUS','UPDATE_FEE',
                       'VIEW_LOAD_REPORT','VIEW_AUDIT');

INSERT INTO role_permissions
SELECT 'ADMIN', action_code FROM actions
 WHERE action_code IN ('VIEW_QUOTES','VIEW_TRENDS','VIEW_NOTIFICATIONS','VIEW_ANOMALIES',
                       'SET_CORRIDOR_STATUS','UPDATE_FEE','VIEW_LOAD_REPORT','VIEW_AUDIT',
                       'MANAGE_USERS','MANAGE_PROVIDERS','SET_RULE','UPDATE_FX_RATE',
                       'RUN_ETL','RUN_FORECAST');

-- ---------------------------------------------------------------------
-- Rule settings (Rules 2, 3 and 5 read their numbers from here)
-- ---------------------------------------------------------------------
INSERT INTO rule_settings (setting_key, num_value, description) VALUES
  ('DAILY_LIMIT_RWF',      2000000,  'Rule 2: max RWF a sender may send per day without officer approval');
INSERT INTO rule_settings (setting_key, num_value, description) VALUES
  ('MONTHLY_LIMIT_RWF',    10000000, 'Rule 2: max RWF a sender may send per calendar month without officer approval');
INSERT INTO rule_settings (setting_key, num_value, description) VALUES
  ('HIGH_COST_MARGIN_PCT', 8,        'Rule 3: FX margin (% above interbank rate) above which a quote is HIGH_COST');
INSERT INTO rule_settings (setting_key, num_value, description) VALUES
  ('MIN_TRANSFER_RWF',     10000,    'Rule 5: smallest amount (RWF equivalent) a request may have');

-- ---------------------------------------------------------------------
-- ISO 4217 currencies that appear in the World Bank file.
-- "CFA" is NOT here on purpose: it is not an ISO code (see etl_pkg).
-- ---------------------------------------------------------------------
INSERT INTO currencies VALUES ('AED', 'UAE Dirham');
INSERT INTO currencies VALUES ('AOA', 'Angolan Kwanza');
INSERT INTO currencies VALUES ('AUD', 'Australian Dollar');
INSERT INTO currencies VALUES ('BHD', 'Bahraini Dinar');
INSERT INTO currencies VALUES ('BRL', 'Brazilian Real');
INSERT INTO currencies VALUES ('CAD', 'Canadian Dollar');
INSERT INTO currencies VALUES ('CHF', 'Swiss Franc');
INSERT INTO currencies VALUES ('CLF', 'Chilean Unidad de Fomento');
INSERT INTO currencies VALUES ('CLP', 'Chilean Peso');
INSERT INTO currencies VALUES ('CRC', 'Costa Rican Colon');
INSERT INTO currencies VALUES ('CZK', 'Czech Koruna');
INSERT INTO currencies VALUES ('DOP', 'Dominican Peso');
INSERT INTO currencies VALUES ('EUR', 'Euro');
INSERT INTO currencies VALUES ('GBP', 'Pound Sterling');
INSERT INTO currencies VALUES ('GHS', 'Ghana Cedi');
INSERT INTO currencies VALUES ('ILS', 'Israeli New Shekel');
INSERT INTO currencies VALUES ('INR', 'Indian Rupee');
INSERT INTO currencies VALUES ('JOD', 'Jordanian Dinar');
INSERT INTO currencies VALUES ('JPY', 'Japanese Yen');
INSERT INTO currencies VALUES ('KES', 'Kenyan Shilling');
INSERT INTO currencies VALUES ('KRW', 'South Korean Won');
INSERT INTO currencies VALUES ('KWD', 'Kuwaiti Dinar');
INSERT INTO currencies VALUES ('MYR', 'Malaysian Ringgit');
INSERT INTO currencies VALUES ('NGN', 'Nigerian Naira');
INSERT INTO currencies VALUES ('NOK', 'Norwegian Krone');
INSERT INTO currencies VALUES ('NZD', 'New Zealand Dollar');
INSERT INTO currencies VALUES ('OMR', 'Omani Rial');
INSERT INTO currencies VALUES ('PKR', 'Pakistani Rupee');
INSERT INTO currencies VALUES ('PLN', 'Polish Zloty');
INSERT INTO currencies VALUES ('QAR', 'Qatari Riyal');
INSERT INTO currencies VALUES ('RUB', 'Russian Ruble');
INSERT INTO currencies VALUES ('RWF', 'Rwandan Franc');
INSERT INTO currencies VALUES ('SAR', 'Saudi Riyal');
INSERT INTO currencies VALUES ('SEK', 'Swedish Krona');
INSERT INTO currencies VALUES ('SGD', 'Singapore Dollar');
INSERT INTO currencies VALUES ('THB', 'Thai Baht');
INSERT INTO currencies VALUES ('TRY', 'Turkish Lira');
INSERT INTO currencies VALUES ('TZS', 'Tanzanian Shilling');
INSERT INTO currencies VALUES ('USD', 'US Dollar');
INSERT INTO currencies VALUES ('XAF', 'Central African CFA Franc');
INSERT INTO currencies VALUES ('XOF', 'West African CFA Franc');
INSERT INTO currencies VALUES ('ZAR', 'South African Rand');

-- ---------------------------------------------------------------------
-- Demo accounts (first admin is created directly; after that every
-- account is created through admin_pkg.create_user)
-- ---------------------------------------------------------------------
INSERT INTO app_users (username, full_name, email, role_code, password_hash)
VALUES ('admin', 'Belinda Mutamu (Administrator)', 'admin@remit.rw', 'ADMIN',
        sec_pkg.hash_password('admin', 'Pass@2026'));
COMMIT;

DECLARE
  v_admin NUMBER;
  v_id    NUMBER;
BEGIN
  SELECT user_id INTO v_admin FROM app_users WHERE username = 'admin';
  admin_pkg.create_user(v_admin, 'officer.jean',  'Jean Habimana',     'jean@remit.rw',  'OFFICER', 'Pass@2026', v_id);
  admin_pkg.create_user(v_admin, 'officer.aline', 'Aline Uwase',       'aline@remit.rw', 'OFFICER', 'Pass@2026', v_id);
  admin_pkg.create_user(v_admin, 'eric',          'Eric Niyonzima',    'eric@mail.rw',   'SENDER',  'Pass@2026', v_id);
  admin_pkg.create_user(v_admin, 'grace',         'Grace Mukamana',    'grace@mail.rw',  'SENDER',  'Pass@2026', v_id);
  admin_pkg.create_user(v_admin, 'paul',          'Paul Mugisha'     , 'paul@mail.rw',   'SENDER',  'Pass@2026', v_id);
  admin_pkg.create_user(v_admin, 'diane',         'Diane Ingabire',    'diane@mail.rw',  'SENDER',  'Pass@2026', v_id);
  -- accounts used to show Rule 1
  admin_pkg.set_user_status(v_admin, 'paul',  'SUSPENDED');
  admin_pkg.set_user_status(v_admin, 'diane', 'INACTIVE');
  sec_pkg.clear_user;
  DBMS_OUTPUT.PUT_LINE('Demo users created. Password for all: Pass@2026');
END;
/

SELECT user_id, username, role_code, status FROM app_users ORDER BY user_id;

PROMPT 09_seed_data.sql finished.
