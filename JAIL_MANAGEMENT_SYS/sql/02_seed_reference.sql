
-- ================================================================
-- JailWatch - Insert Initial Reference Data
-- File: 02_seed_reference.sql
--
-- Run this script using the JAILWATCH database account.
--
-- This script inserts the initial information required by the
-- JailWatch system before the main dataset is imported.
--
-- It includes:
--   1. US states and their regions.
--   2. System roles and their descriptions.
--   3. Actions that users can perform.
--   4. Permissions assigned to each role.
--   5. Rules used to identify and handle data quality issues.
--   6. Rules used to generate system alerts.
--   7. Initial system users.
--
-- Jail managers will be added later, after the jail records
-- have been imported into the database.
-- ================================================================

SET DEFINE OFF


-- ================================================================
-- 1. INSERT US STATES AND REGIONS
-- ================================================================

-- Add the 50 US states and Washington, DC, together with
-- their respective geographical regions.

INSERT INTO states VALUES ('AL','Alabama','South');
INSERT INTO states VALUES ('AK','Alaska','West');
INSERT INTO states VALUES ('AZ','Arizona','West');
INSERT INTO states VALUES ('AR','Arkansas','South');
INSERT INTO states VALUES ('CA','California','West');
INSERT INTO states VALUES ('CO','Colorado','West');
INSERT INTO states VALUES ('CT','Connecticut','Northeast');
INSERT INTO states VALUES ('DE','Delaware','South');
INSERT INTO states VALUES ('DC','District of Columbia','South');
INSERT INTO states VALUES ('FL','Florida','South');
INSERT INTO states VALUES ('GA','Georgia','South');
INSERT INTO states VALUES ('HI','Hawaii','West');
INSERT INTO states VALUES ('ID','Idaho','West');
INSERT INTO states VALUES ('IL','Illinois','Midwest');
INSERT INTO states VALUES ('IN','Indiana','Midwest');
INSERT INTO states VALUES ('IA','Iowa','Midwest');
INSERT INTO states VALUES ('KS','Kansas','Midwest');
INSERT INTO states VALUES ('KY','Kentucky','South');
INSERT INTO states VALUES ('LA','Louisiana','South');
INSERT INTO states VALUES ('ME','Maine','Northeast');
INSERT INTO states VALUES ('MD','Maryland','South');
INSERT INTO states VALUES ('MA','Massachusetts','Northeast');
INSERT INTO states VALUES ('MI','Michigan','Midwest');
INSERT INTO states VALUES ('MN','Minnesota','Midwest');
INSERT INTO states VALUES ('MS','Mississippi','South');
INSERT INTO states VALUES ('MO','Missouri','Midwest');
INSERT INTO states VALUES ('MT','Montana','West');
INSERT INTO states VALUES ('NE','Nebraska','Midwest');
INSERT INTO states VALUES ('NV','Nevada','West');
INSERT INTO states VALUES ('NH','New Hampshire','Northeast');
INSERT INTO states VALUES ('NJ','New Jersey','Northeast');
INSERT INTO states VALUES ('NM','New Mexico','West');
INSERT INTO states VALUES ('NY','New York','Northeast');
INSERT INTO states VALUES ('NC','North Carolina','South');
INSERT INTO states VALUES ('ND','North Dakota','Midwest');
INSERT INTO states VALUES ('OH','Ohio','Midwest');
INSERT INTO states VALUES ('OK','Oklahoma','South');
INSERT INTO states VALUES ('OR','Oregon','West');
INSERT INTO states VALUES ('PA','Pennsylvania','Northeast');
INSERT INTO states VALUES ('RI','Rhode Island','Northeast');
INSERT INTO states VALUES ('SC','South Carolina','South');
INSERT INTO states VALUES ('SD','South Dakota','Midwest');
INSERT INTO states VALUES ('TN','Tennessee','South');
INSERT INTO states VALUES ('TX','Texas','South');
INSERT INTO states VALUES ('UT','Utah','West');
INSERT INTO states VALUES ('VT','Vermont','Northeast');
INSERT INTO states VALUES ('VA','Virginia','South');
INSERT INTO states VALUES ('WA','Washington','West');
INSERT INTO states VALUES ('WV','West Virginia','South');
INSERT INTO states VALUES ('WI','Wisconsin','Midwest');
INSERT INTO states VALUES ('WY','Wyoming','West');


-- ================================================================
-- 2. INSERT SYSTEM ROLES
-- ================================================================

-- Define the different types of users who can access JailWatch.
-- Each role has its own responsibilities and access level.

INSERT INTO app_roles VALUES ('ADMIN',
  'System administrator: loads data, manages users, sees everything');

INSERT INTO app_roles VALUES ('ANALYST',
  'State oversight analyst: reads all data, runs forecasts, handles alerts (in own state if one is set)');

INSERT INTO app_roles VALUES ('JAIL_MANAGER',
  'Jail administrator: records and corrects daily counts and capacity for ONE jail');

INSERT INTO app_roles VALUES ('VIEWER',
  'Public / researcher: read-only access to reports and the AI assistant');


-- ================================================================
-- 3. INSERT AVAILABLE SYSTEM ACTIONS
-- ================================================================

-- List the actions that users may perform when using JailWatch.
-- These actions are later assigned to the different system roles.

INSERT INTO app_actions VALUES ('VIEW_DATA',
  'Read dashboards, reports and forecasts', 'N');

INSERT INTO app_actions VALUES ('ASK_AI',
  'Ask the AI assistant a question', 'N');

INSERT INTO app_actions VALUES ('VIEW_LOAD_REPORT',
  'See the data loading / rejection report', 'N');

INSERT INTO app_actions VALUES ('VIEW_AUDIT',
  'Read the history (audit log)', 'N');

INSERT INTO app_actions VALUES ('RECORD_COUNT',
  'Record a new daily population count', 'Y');

INSERT INTO app_actions VALUES ('CORRECT_COUNT',
  'Correct an existing daily count', 'Y');

INSERT INTO app_actions VALUES ('SET_CAPACITY',
  'Set the official rated capacity of a jail', 'Y');

INSERT INTO app_actions VALUES ('ACK_ALERT',
  'Acknowledge an alert', 'Y');

INSERT INTO app_actions VALUES ('CLOSE_ALERT',
  'Close an alert with a resolution', 'Y');

INSERT INTO app_actions VALUES ('RUN_FORECAST',
  'Run the population forecast', 'Y');

INSERT INTO app_actions VALUES ('RUN_ETL',
  'Load / reload the JDI data file', 'Y');

INSERT INTO app_actions VALUES ('MANAGE_USERS',
  'Create users, change roles, activate / deactivate', 'Y');

INSERT INTO app_actions VALUES ('SET_FACILITY_STATUS',
  'Close or reopen a jail', 'Y');


-- ================================================================
-- 4. ASSIGN PERMISSIONS TO SYSTEM ROLES
-- ================================================================

-- Give the administrator access to every available action.
INSERT INTO role_permissions
SELECT 'ADMIN', action_code FROM app_actions;

-- Analysts can view information, use AI, manage alerts
-- and generate population forecasts.
INSERT INTO role_permissions VALUES ('ANALYST','VIEW_DATA');
INSERT INTO role_permissions VALUES ('ANALYST','ASK_AI');
INSERT INTO role_permissions VALUES ('ANALYST','VIEW_LOAD_REPORT');
INSERT INTO role_permissions VALUES ('ANALYST','ACK_ALERT');
INSERT INTO role_permissions VALUES ('ANALYST','CLOSE_ALERT');
INSERT INTO role_permissions VALUES ('ANALYST','RUN_FORECAST');

-- Jail managers can manage daily records and their facility.
INSERT INTO role_permissions VALUES ('JAIL_MANAGER','VIEW_DATA');
INSERT INTO role_permissions VALUES ('JAIL_MANAGER','ASK_AI');
INSERT INTO role_permissions VALUES ('JAIL_MANAGER','RECORD_COUNT');
INSERT INTO role_permissions VALUES ('JAIL_MANAGER','CORRECT_COUNT');
INSERT INTO role_permissions VALUES ('JAIL_MANAGER','SET_CAPACITY');
INSERT INTO role_permissions VALUES ('JAIL_MANAGER','ACK_ALERT');

-- Viewers have permission to read information and use the AI assistant.
INSERT INTO role_permissions VALUES ('VIEWER','VIEW_DATA');
INSERT INTO role_permissions VALUES ('VIEWER','ASK_AI');


-- ================================================================
-- 5. DEFINE DATA QUALITY RULES
-- ================================================================

-- These rules explain how the system handles incorrect,
-- missing, duplicated or unusual data during data importing.

INSERT INTO dq_rules VALUES ('UNKNOWN_FACILITY','REJECT',
  'Roster id is empty, badly formed or its state code is not a US state.',
  'Reject: the count cannot be linked to a jail.');

INSERT INTO dq_rules VALUES ('BAD_DATE','REJECT',
  'Date is empty or not in YYYY-MM-DD format.',
  'Reject: a count without a valid day is useless for daily monitoring.');

INSERT INTO dq_rules VALUES ('MISSING_POPULATION','REJECT',
  'Population value is empty.',
  'Reject: population is the main measure; we never invent it.');

INSERT INTO dq_rules VALUES ('BAD_NUMBER','REJECT',
  'Population, admissions or releases is not a number.',
  'Reject: wrong format.');

INSERT INTO dq_rules VALUES ('NEGATIVE_VALUE','REJECT',
  'Population, admissions or releases is below zero.',
  'Reject: impossible value.');

INSERT INTO dq_rules VALUES ('DUPLICATE','REJECT',
  'Same jail and same date appears more than once (in the file or already in the database).',
  'Keep the first row, reject the others.');

INSERT INTO dq_rules VALUES ('AFTER_LAST_SCRAPE','REJECT',
  'Date is later than the last day the roster was really scraped.',
  'Reject: these are extrapolated values, not observations (35 rows, OR-Columbia and CA-Amador).');

INSERT INTO dq_rules VALUES ('ZERO_POPULATION','REJECT',
  'Population is 0 in a jail whose median population is 20 or more.',
  'Reject: a busy jail does not empty in one day; this is a scraper failure. Zeros in very small jails are kept (they can be real).');

INSERT INTO dq_rules VALUES ('EXTREME_OUTLIER','REJECT',
  'Population is more than 5 times, or less than one fifth of, the jail''s own median (median >= 20).',
  'Reject: partial or doubled roster scrape; would distort totals and forecasts.');

INSERT INTO dq_rules VALUES ('DB_ERROR','REJECT',
  'Oracle refused the row while inserting (constraint error).',
  'Reject and store the Oracle error message.');

INSERT INTO dq_rules VALUES ('OUTLIER_MODERATE','FLAG',
  'Population is 3 to 5 times above, or 1/3 to 1/5 of, the jail''s median.',
  'Load but flag; excluded from baseline capacity and forecasts, kept for totals.');

INSERT INTO dq_rules VALUES ('MISSING_FLOW','FLAG',
  'Admissions or releases is empty (mostly the first day of a roster).',
  'Load with NULL; never replaced by 0 because 0 would be a false fact.');

INSERT INTO dq_rules VALUES ('FLOW_SPIKE','FLAG',
  'Admissions larger than the whole population and above 50.',
  'Load but flag: usually a catch-up after a scraping gap.');

INSERT INTO dq_rules VALUES ('ROUND_POPULATION','FIX',
  'Population has decimals because JDI interpolates missing days.',
  'Round to the nearest whole person; admissions / releases kept with 2 decimals.');

INSERT INTO dq_rules VALUES ('INTERPOLATED_DAY','FIX',
  'Missing_Indicator = 1 means the day was not scraped and JDI filled it.',
  'Keep the row and store is_interpolated = Y so reports can show data reliability.');

INSERT INTO dq_rules VALUES ('STATEWIDE_UNIT','FIX',
  'CT-All and WV-All are whole state systems, not single jails (different unit).',
  'Load as facility_type = STATEWIDE; excluded from jail-level comparisons and forecasts.');


-- ================================================================
-- 6. INSERT ALERT RULES
-- ================================================================

-- Define the conditions that the system uses to identify
-- important changes in jail population and capacity.

INSERT INTO alert_rules VALUES ('OVER_CAPACITY',
  'Population reached or passed the jail capacity', 100, 'CRITICAL','Y');

INSERT INTO alert_rules VALUES ('NEAR_CAPACITY',
  'Population at 90% of capacity or more', 90, 'WARNING', 'Y');

INSERT INTO alert_rules VALUES ('SURGE_7D',
  'Population grew more than 15% compared with 7 days earlier', 15, 'WARNING', 'Y');

INSERT INTO alert_rules VALUES ('FORECAST_OVER',
  'Forecast says the jail will pass its capacity within 30 days', 100, 'WARNING', 'Y');


-- ================================================================
-- 7. CREATE THE INITIAL SYSTEM USERS
-- ================================================================

-- Add the first users who will access the JailWatch system.
-- Jail managers will be registered later after facilities
-- have been imported into the database.

INSERT INTO app_users (username, full_name, email, role_code) VALUES
  ('jw_admin', 'JailWatch Administrator', 'admin@jailwatch.example', 'ADMIN');

INSERT INTO app_users (username, full_name, email, role_code) VALUES
  ('analyst_national', 'National Oversight Analyst', 'analyst@jailwatch.example', 'ANALYST');

INSERT INTO app_users (username, full_name, email, role_code, state_code) VALUES
  ('analyst_tx', 'Texas State Analyst', 'tx.analyst@jailwatch.example', 'ANALYST', 'TX');

INSERT INTO app_users (username, full_name, email, role_code) VALUES
  ('public_viewer', 'Public Researcher', 'viewer@jailwatch.example', 'VIEWER');

-- Create an inactive account for a former analyst.
INSERT INTO app_users (username, full_name, email, role_code, is_active, deactivated_at) VALUES
  ('old_analyst', 'Former Analyst (inactive)', 'old@jailwatch.example', 'ANALYST', 'N', SYSTIMESTAMP);


-- ================================================================
-- 8. SAVE THE INSERTED DATA
-- ================================================================

-- Commit all changes so that the inserted reference data
-- is permanently saved in the database.

COMMIT;

PROMPT JailWatch reference data loaded successfully!
