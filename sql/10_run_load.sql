/* =====================================================================
   10_run_load.sql          RUN AS: remit_app
   The administrator loads + cleans the World Bank data and builds the
   forecasts, through the packages (so the role is checked).
   Takes about 1-3 minutes. Watch the Script Output for the report.
   ===================================================================== */
-- treat the ampersand sign as plain text, not as a variable to ask for
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED
SET TIMING ON

DECLARE
  v_admin NUMBER;
BEGIN
  SELECT user_id INTO v_admin FROM app_users WHERE username = 'admin';
  admin_pkg.run_etl(v_admin);         -- staging -> clean tables + load report
  admin_pkg.run_forecast(v_admin);    -- LINEAR vs MOVING_AVG for every corridor
  sec_pkg.clear_user;
END;
/

-- Quick checks
SELECT COUNT(*) AS quotes_loaded FROM price_quotes;
SELECT cost_flag, COUNT(*) AS quotes FROM price_quotes GROUP BY cost_flag;
SELECT * FROM v_q5_rejection_reasons ORDER BY rows_rejected DESC;
SELECT currency_code, COUNT(*) AS quarters, ROUND(AVG(rwf_per_unit), 2) AS avg_rwf
  FROM fx_reference_rates GROUP BY currency_code;
SELECT * FROM v_q4_method_comparison;

PROMPT 10_run_load.sql finished.
