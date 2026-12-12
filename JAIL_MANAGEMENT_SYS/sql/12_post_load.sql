-- =====================================================================
-- JailWatch | 12_post_load.sql (run as JAILWATCH, after script 11)
--
-- This script performs the tasks that require jail data to be loaded:
--   1. Creates jail manager accounts and assigns each manager to a
--      specific jail.
--   2. Generates the first population forecast for all active jails.
--      It also creates FORECAST_OVER alerts where necessary.
--
-- =====================================================================

-- Enable output messages and display execution time.
SET SERVEROUTPUT ON SIZE UNLIMITED
SET TIMING ON

-- Log in using the administrator account.
EXEC jw_app.login('jw_admin');

-- Create jail manager accounts and assign each one to their jail.
EXEC jw_app.create_user('mgr_travis', 'Travis County Jail Administrator', 'JAIL_MANAGER', 'travis@jailwatch.example', 'TX', 'TX-Travis');
EXEC jw_app.create_user('mgr_cobb',   'Cobb County Jail Administrator',   'JAIL_MANAGER', 'cobb@jailwatch.example',   'GA', 'GA-Cobb');
EXEC jw_app.create_user('mgr_harris', 'Harris County Jail Administrator', 'JAIL_MANAGER', 'harris@jailwatch.example', 'TX', 'TX-Harris');

-- Generate forecasts for all active local jails.
-- There are about 1,100 jails, so this may take a few minutes.
EXEC jw_app.run_forecast_all;

-- Stop displaying execution time.
SET TIMING OFF