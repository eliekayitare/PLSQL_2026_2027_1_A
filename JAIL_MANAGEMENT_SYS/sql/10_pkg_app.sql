-- =====================================================================
-- JailWatch  |  10_pkg_app.sql     (run as JAILWATCH)
-- OPTION B - "An easy way to use the system":
-- one procedure per user action, run in SQL Developer, printing clear
-- tables with DBMS_OUTPUT. Turn output on first:  SET SERVEROUTPUT ON SIZE UNLIMITED
--
-- Every procedure:
--   1. calls sec_pkg.require(<ACTION>, <jail>)  -> role / active / scope check
--   2. checks the business rules and raises a custom exception if broken
--   3. on error: rolls back, prints "ERROR JW2xxxx: <message>" and re-raises
--
-- BUSINESS RULES enforced here (+ triggers)
--   BR1  Only logged-in, ACTIVE users can do anything.
--   BR2  Each role can only do the actions in ROLE_PERMISSIONS.
--   BR3  A jail manager acts only on their own jail; a state analyst only
--        on their own state (write actions).
--   BR4  Population 0..50 000, admissions / releases >= 0, never in the future.
--   BR5  One count per jail per day (use correct_count to change it).
--   BR6  A change of more than 30% (and 25+ people) vs the last count
--        within 7 days needs an explanation note.
--   BR7  Corrections, capacity changes, jail closing need a written reason.
--   BR8  Rated capacity 1..50 000 and not below half of the current population.
--   BR9  Alerts: OPEN -> ACKNOWLEDGED -> CLOSED, never reopened; closing
--        needs a resolution note; only ANALYST/ADMIN may close.
--   BR10 Counts are never deleted; CLOSED jails receive no counts.
--   BR11 The system always keeps at least one active ADMIN.
-- =====================================================================
SET DEFINE OFF

CREATE OR REPLACE PACKAGE jw_app AS
  -- session
  PROCEDURE login  (p_username IN VARCHAR2);
  PROCEDURE logout;
  PROCEDURE whoami;
  PROCEDURE help;

  -- reports (read)
  PROCEDURE dashboard;
  PROCEDURE state_report    (p_state_code IN VARCHAR2);
  PROCEDURE facility_report (p_roster_id IN VARCHAR2);
  PROCEDURE top_crowded     (p_limit IN PLS_INTEGER DEFAULT 15, p_state_code IN VARCHAR2 DEFAULT NULL);
  PROCEDURE trend_report;
  PROCEDURE weekday_report;
  PROCEDURE list_alerts     (p_state_code IN VARCHAR2 DEFAULT NULL, p_limit IN PLS_INTEGER DEFAULT 20);
  PROCEDURE forecast_report (p_roster_id IN VARCHAR2);
  PROCEDURE forecast_summary(p_limit IN PLS_INTEGER DEFAULT 15);
  PROCEDURE load_report     (p_batch_id IN NUMBER DEFAULT NULL);
  PROCEDURE show_rejects    (p_rule_code IN VARCHAR2 DEFAULT NULL, p_limit IN PLS_INTEGER DEFAULT 10);
  PROCEDURE show_audit      (p_limit IN PLS_INTEGER DEFAULT 20, p_table IN VARCHAR2 DEFAULT NULL);

  -- jail manager actions
  PROCEDURE record_count  (p_roster_id IN VARCHAR2, p_date IN DATE, p_population IN NUMBER,
                           p_admissions IN NUMBER DEFAULT NULL, p_releases IN NUMBER DEFAULT NULL,
                           p_note IN VARCHAR2 DEFAULT NULL);
  PROCEDURE correct_count (p_roster_id IN VARCHAR2, p_date IN DATE, p_population IN NUMBER,
                           p_admissions IN NUMBER DEFAULT NULL, p_releases IN NUMBER DEFAULT NULL,
                           p_reason IN VARCHAR2 DEFAULT NULL);
  PROCEDURE set_capacity  (p_roster_id IN VARCHAR2, p_capacity IN NUMBER, p_reason IN VARCHAR2 DEFAULT NULL);

  -- alert handling
  PROCEDURE acknowledge_alert (p_alert_id IN NUMBER, p_note IN VARCHAR2 DEFAULT NULL);
  PROCEDURE close_alert       (p_alert_id IN NUMBER, p_resolution IN VARCHAR2 DEFAULT NULL);

  -- analyst / admin
  PROCEDURE run_forecast     (p_roster_id IN VARCHAR2, p_horizon IN PLS_INTEGER DEFAULT 30);
  PROCEDURE run_forecast_all (p_state_code IN VARCHAR2 DEFAULT NULL);
  PROCEDURE run_jdi_load     (p_stage IN BOOLEAN DEFAULT TRUE);
  PROCEDURE create_user      (p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_role IN VARCHAR2,
                              p_email IN VARCHAR2 DEFAULT NULL, p_state_code IN VARCHAR2 DEFAULT NULL,
                              p_roster_id IN VARCHAR2 DEFAULT NULL);
  PROCEDURE set_user_active  (p_username IN VARCHAR2, p_active IN VARCHAR2);
  PROCEDURE change_role      (p_username IN VARCHAR2, p_role IN VARCHAR2,
                              p_state_code IN VARCHAR2 DEFAULT NULL, p_roster_id IN VARCHAR2 DEFAULT NULL);
  PROCEDURE set_facility_status (p_roster_id IN VARCHAR2, p_status IN VARCHAR2, p_reason IN VARCHAR2 DEFAULT NULL);

  -- AI
  PROCEDURE ask (p_question IN VARCHAR2);
END jw_app;
/

CREATE OR REPLACE PACKAGE BODY jw_app AS

  -- ================================================================ helpers
  PROCEDURE fail (p_code IN NUMBER, p_msg IN VARCHAR2) IS
  BEGIN
    ROLLBACK;
    out_pkg.p('ERROR ' || err_pkg.friendly(p_code, p_msg));
  END fail;

  PROCEDURE ok (p_msg IN VARCHAR2) IS
  BEGIN
    out_pkg.p('OK: ' || p_msg);
  END ok;

  FUNCTION get_facility (p_roster_id IN VARCHAR2) RETURN facilities%ROWTYPE IS
    l_f facilities%ROWTYPE;
  BEGIN
    SELECT * INTO l_f FROM facilities WHERE UPPER(roster_id) = UPPER(TRIM(p_roster_id));
    RETURN l_f;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    err_pkg.raise_error(-20010, 'Jail "' || p_roster_id ||
      '" not found. Use the JDI roster id, e.g. TX-Harris (see jw_app.top_crowded).');
  END get_facility;

  PROCEDURE check_values (p_population IN NUMBER, p_admissions IN NUMBER, p_releases IN NUMBER, p_date IN DATE) IS
  BEGIN
    IF p_date IS NULL THEN
      err_pkg.raise_error(-20012, 'The date of the count is required.');
    END IF;
    IF TRUNC(p_date) > TRUNC(SYSDATE) THEN
      err_pkg.raise_error(-20014, 'Count date ' || TO_CHAR(p_date, 'YYYY-MM-DD') || ' is in the future.');
    END IF;
    IF p_population IS NULL OR p_population < 0 OR p_population > 50000 OR p_population <> TRUNC(p_population) THEN
      err_pkg.raise_error(-20012, 'Population must be a whole number between 0 and 50,000 (got ' ||
                                  NVL(TO_CHAR(p_population), 'nothing') || ').');
    END IF;
    IF p_admissions < 0 OR p_releases < 0 THEN
      err_pkg.raise_error(-20012, 'Admissions and releases cannot be negative.');
    END IF;
  END check_values;

  -- ================================================================ session
  PROCEDURE login (p_username IN VARCHAR2) IS
  BEGIN
    sec_pkg.login(p_username);
    ok('logged in as ' || sec_pkg.current_username || ' (' || sec_pkg.current_role || ')');
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END login;

  PROCEDURE logout IS
  BEGIN
    sec_pkg.logout;
    ok('logged out');
  END logout;

  PROCEDURE whoami IS
  BEGIN
    sec_pkg.require('VIEW_DATA');
    FOR u IN (SELECT u.*, f.roster_id FROM app_users u LEFT JOIN facilities f ON f.facility_id = u.facility_id
               WHERE u.user_id = sec_pkg.current_user_id) LOOP
      out_pkg.title('Current user');
      out_pkg.kv('Username', u.username);
      out_pkg.kv('Name', u.full_name);
      out_pkg.kv('Role', u.role_code);
      out_pkg.kv('State scope', NVL(u.state_code, 'all states'));
      out_pkg.kv('Jail', NVL(u.roster_id, '-'));
      out_pkg.kv('Active', u.is_active);
    END LOOP;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END whoami;

  PROCEDURE help IS
  BEGIN
    sec_pkg.require('VIEW_DATA');
    out_pkg.title('What you can do as ' || sec_pkg.current_role);
    FOR r IN (SELECT a.action_code, a.description FROM role_permissions p
                JOIN app_actions a ON a.action_code = p.action_code
               WHERE p.role_code = sec_pkg.current_role ORDER BY a.is_write, a.action_code) LOOP
      out_pkg.p('  ' || out_pkg.col(r.action_code, 20) || r.description);
    END LOOP;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END help;

  -- ================================================================ reports
  PROCEDURE dashboard IS
  BEGIN
    sec_pkg.require('VIEW_DATA');
    out_pkg.title('JailWatch national dashboard');
    FOR r IN (SELECT * FROM v_ai_national_summary) LOOP
      out_pkg.kv('Data as of', TO_CHAR(r.data_as_of, 'YYYY-MM-DD'));
      out_pkg.kv('Jails in dataset', out_pkg.n(r.jails_in_dataset));
      out_pkg.kv('Active local jails', out_pkg.n(r.active_local_jails));
      out_pkg.kv('People in active jails', out_pkg.n(r.people_in_active_jails));
      out_pkg.kv('Jails >= 100% capacity', out_pkg.n(r.jails_at_or_over_capacity));
      out_pkg.kv('Jails >= 90% capacity', out_pkg.n(r.jails_at_90pct_or_more));
      out_pkg.kv('Open alerts', out_pkg.n(r.open_alerts));
      out_pkg.kv('Panel change since 01/2021', r.panel_change_since_jan2021_pct || '% (' || r.panel_jails || ' jails)');
    END LOOP;
    out_pkg.p;
    out_pkg.p('Open alerts by type');
    out_pkg.hr;
    FOR r IN (SELECT rule_code, severity, COUNT(*) c FROM v_open_alerts GROUP BY rule_code, severity ORDER BY 3 DESC) LOOP
      out_pkg.p('  ' || out_pkg.col(r.rule_code, 18) || out_pkg.col(r.severity, 10) || out_pkg.rcol(out_pkg.n(r.c), 8));
    END LOOP;
    out_pkg.p;
    out_pkg.p('Top 5 states by number of jails at 90%+ of capacity');
    out_pkg.hr;
    FOR r IN (SELECT * FROM v_state_summary ORDER BY jails_over_90 DESC, avg_occupancy_pct DESC FETCH FIRST 5 ROWS ONLY) LOOP
      out_pkg.p('  ' || out_pkg.col(r.state_code || ' ' || r.state_name, 22) ||
                out_pkg.rcol(r.jails_over_90, 4) || ' of ' || out_pkg.rcol(r.active_jails, 4) ||
                ' jails   avg occupancy ' || r.avg_occupancy_pct || '%');
    END LOOP;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END dashboard;

  PROCEDURE state_report (p_state_code IN VARCHAR2) IS
    l_found BOOLEAN := FALSE;
  BEGIN
    sec_pkg.require('VIEW_DATA');
    FOR s IN (SELECT * FROM v_ai_state_summary WHERE state_code = UPPER(p_state_code)) LOOP
      l_found := TRUE;
      out_pkg.title('State report - ' || s.state_name || ' (' || s.state_code || ', ' || s.region || ')');
      out_pkg.kv('Active local jails', s.active_jails);
      out_pkg.kv('People held (latest day)', out_pkg.n(s.total_population));
      out_pkg.kv('Average occupancy', s.avg_occupancy_pct || '%');
      out_pkg.kv('Jails >= 100% / >= 90%', s.jails_over_100 || ' / ' || s.jails_over_90);
      out_pkg.kv('Open alerts', s.open_alerts);
      out_pkg.kv('Change since Jan 2021', NVL(TO_CHAR(s.panel_change_since_jan2021_pct) || '% (' ||
                 s.panel_jails || ' panel jails)', 'n/a'));
      out_pkg.kv('Interpolated days', s.interpolated_pct || '%');
    END LOOP;
    IF NOT l_found THEN
      err_pkg.raise_error(-20010, 'No active jails for state "' || p_state_code || '".');
    END IF;
    out_pkg.p;
    top_crowded(20, p_state_code);
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END state_report;

  PROCEDURE top_crowded (p_limit IN PLS_INTEGER DEFAULT 15, p_state_code IN VARCHAR2 DEFAULT NULL) IS
    i PLS_INTEGER := 0;
  BEGIN
    sec_pkg.require('VIEW_DATA');
    out_pkg.p('Most crowded active jails' || CASE WHEN p_state_code IS NOT NULL THEN ' in ' || UPPER(p_state_code) END ||
              ' (capacity = rated, or 95th percentile of last year)');
    out_pkg.hr;
    out_pkg.p(out_pkg.col('#', 4) || out_pkg.col('ROSTER', 24) || out_pkg.rcol('LATEST', 8) || out_pkg.rcol('CAPACITY', 10) ||
              out_pkg.rcol('OCC %', 8) || out_pkg.rcol('1Y CHG%', 9) || out_pkg.rcol('ALERTS', 8) || '  DATE');
    out_pkg.hr;
    FOR r IN (SELECT * FROM v_facility_status
               WHERE status = 'ACTIVE' AND facility_type = 'LOCAL'
                 AND (p_state_code IS NULL OR state_code = UPPER(p_state_code))
               ORDER BY occupancy_pct DESC NULLS LAST, latest_population DESC
               FETCH FIRST p_limit ROWS ONLY) LOOP
      i := i + 1;
      out_pkg.p(out_pkg.col(i, 4) || out_pkg.col(r.roster_id, 24) || out_pkg.rcol(out_pkg.n(r.latest_population), 8) ||
                out_pkg.rcol(out_pkg.n(r.capacity), 10) || out_pkg.rcol(out_pkg.n(r.occupancy_pct, 1), 8) ||
                out_pkg.rcol(NVL(TO_CHAR(r.change_1y_pct), '-'), 9) || out_pkg.rcol(r.open_alerts, 8) ||
                '  ' || TO_CHAR(r.latest_count_date, 'YYYY-MM-DD'));
    END LOOP;
    IF i = 0 THEN out_pkg.p('  (no active jails found)'); END IF;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END top_crowded;

  PROCEDURE facility_report (p_roster_id IN VARCHAR2) IS
    l_f facilities%ROWTYPE;
  BEGIN
    sec_pkg.require('VIEW_DATA');
    l_f := get_facility(p_roster_id);
    FOR v IN (SELECT * FROM v_facility_status WHERE facility_id = l_f.facility_id) LOOP
      out_pkg.title('Jail report - ' || v.facility_name || ' (' || v.roster_id || ')');
      out_pkg.kv('State', v.state_name);
      out_pkg.kv('Type / status', v.facility_type || ' / ' || v.status);
      out_pkg.kv('Scraped', TO_CHAR(v.first_scraped, 'YYYY-MM-DD') || ' to ' || TO_CHAR(v.last_scraped, 'YYYY-MM-DD'));
      out_pkg.kv('Days reported', out_pkg.n(v.days_reported));
      out_pkg.kv('Latest count', out_pkg.n(v.latest_population) || ' people on ' || TO_CHAR(v.latest_count_date, 'YYYY-MM-DD'));
      out_pkg.kv('Capacity', out_pkg.n(v.capacity) || ' (' || v.capacity_source || ')');
      out_pkg.kv('Occupancy', NVL(TO_CHAR(v.occupancy_pct), '-') || '%');
      out_pkg.kv('30-day average', out_pkg.n(v.avg_pop_30d, 1));
      out_pkg.kv('Avg admissions / releases', out_pkg.n(v.avg_adm_30d, 2) || ' / ' || out_pkg.n(v.avg_rel_30d, 2) || ' per day (30d)');
      out_pkg.kv('Change vs 1 year ago', NVL(TO_CHAR(v.change_1y_pct), '-') || '%');
    END LOOP;
    out_pkg.p;
    out_pkg.p('Last 14 days');
    out_pkg.hr;
    out_pkg.p(out_pkg.col('DATE', 12) || out_pkg.rcol('POP', 8) || out_pkg.rcol('ADM', 9) || out_pkg.rcol('REL', 9) ||
              out_pkg.rcol('NET', 9) || '  SOURCE    FLAGS');
    FOR r IN (SELECT * FROM (
                SELECT dc.*, (SELECT LISTAGG(q.rule_code, ',') WITHIN GROUP (ORDER BY q.rule_code)
                                FROM data_quality_flags q WHERE q.count_id = dc.count_id) flags
                  FROM daily_counts dc WHERE dc.facility_id = l_f.facility_id
                 ORDER BY dc.count_date DESC FETCH FIRST 14 ROWS ONLY) ORDER BY count_date) LOOP
      out_pkg.p(out_pkg.col(TO_CHAR(r.count_date, 'YYYY-MM-DD'), 12) || out_pkg.rcol(out_pkg.n(r.population), 8) ||
                out_pkg.rcol(out_pkg.n(r.admissions, 1), 9) || out_pkg.rcol(out_pkg.n(r.releases, 1), 9) ||
                out_pkg.rcol(out_pkg.n(r.net_flow, 1), 9) || '  ' || out_pkg.col(r.source, 9) || ' ' ||
                CASE WHEN r.is_interpolated = 'Y' THEN 'INTERPOLATED ' END || r.flags);
    END LOOP;
    out_pkg.p;
    out_pkg.p('Open alerts');
    out_pkg.hr;
    FOR a IN (SELECT * FROM v_open_alerts WHERE roster_id = l_f.roster_id ORDER BY alert_id) LOOP
      out_pkg.p('  #' || a.alert_id || ' ' || a.status || ' ' || a.severity || ' ' || a.rule_code || ': ' || a.message);
    END LOOP;
    FOR fl IN (SELECT * FROM v_forecast_latest WHERE facility_id = l_f.facility_id) LOOP
      out_pkg.p;
      out_pkg.p('Forecast: ' || out_pkg.n(fl.predicted_population) || ' people expected on ' ||
                TO_CHAR(fl.horizon_date, 'YYYY-MM-DD') || ' (' || fl.best_method || ', ' ||
                fl.predicted_occupancy_pct || '% of capacity)');
    END LOOP;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END facility_report;

  PROCEDURE trend_report IS
    l_prev NUMBER;
  BEGIN
    sec_pkg.require('VIEW_DATA');
    out_pkg.title('Population trend - fixed panel of jails (reporting Jan 2021 and today)');
    out_pkg.p(out_pkg.col('YEAR', 8) || out_pkg.rcol('AVG PEOPLE / DAY', 18) || out_pkg.rcol('CHANGE', 10));
    out_pkg.hr;
    FOR r IN (SELECT * FROM v_ai_yearly_trend ORDER BY year) LOOP
      out_pkg.p(out_pkg.col(r.year, 8) || out_pkg.rcol(out_pkg.n(r.avg_daily_population_panel), 18) ||
                out_pkg.rcol(CASE WHEN l_prev IS NOT NULL THEN
                  TO_CHAR(ROUND(100 * (r.avg_daily_population_panel - l_prev) / l_prev, 1), 'FMS990.0') || '%' END, 10));
      l_prev := r.avg_daily_population_panel;
    END LOOP;
    out_pkg.p;
    out_pkg.p('Change Jan 2021 -> latest full month, by state (states with 3+ panel jails)');
    out_pkg.hr;
    FOR r IN (SELECT c.*, s.state_name FROM v_panel_state_change c JOIN states s ON s.state_code = c.state_code
               WHERE c.jails >= 3 ORDER BY c.change_pct DESC) LOOP
      out_pkg.p('  ' || out_pkg.col(r.state_code || ' ' || r.state_name, 20) || out_pkg.rcol(r.jails, 4) || ' jails ' ||
                out_pkg.rcol(out_pkg.n(r.pop_jan_2021), 8) || ' -> ' || out_pkg.rcol(out_pkg.n(r.pop_latest_month), 8) ||
                out_pkg.rcol(TO_CHAR(r.change_pct, 'FMS990.0') || '%', 9) || ' ' ||
                RPAD('#', GREATEST(LEAST(ROUND(ABS(r.change_pct) / 2), 30), 1), '#'));
    END LOOP;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END trend_report;

  PROCEDURE weekday_report IS
  BEGIN
    sec_pkg.require('VIEW_DATA');
    out_pkg.title('Average admissions and releases per jail, by weekday (observed days only)');
    FOR r IN (SELECT * FROM v_weekday_admissions ORDER BY day_order) LOOP
      out_pkg.p('  ' || out_pkg.col(r.day_name, 11) || ' adm ' || out_pkg.rcol(out_pkg.n(r.avg_admissions, 2), 6) ||
                '  rel ' || out_pkg.rcol(out_pkg.n(r.avg_releases, 2), 6) || '  ' || RPAD('*', ROUND(r.avg_admissions * 4), '*'));
    END LOOP;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END weekday_report;

  PROCEDURE list_alerts (p_state_code IN VARCHAR2 DEFAULT NULL, p_limit IN PLS_INTEGER DEFAULT 20) IS
    i PLS_INTEGER := 0;
  BEGIN
    sec_pkg.require('VIEW_DATA');
    out_pkg.title('Open alerts' || CASE WHEN p_state_code IS NOT NULL THEN ' - ' || UPPER(p_state_code) END);
    out_pkg.p(out_pkg.col('ID', 7) || out_pkg.col('STATUS', 13) || out_pkg.col('SEVERITY', 9) ||
              out_pkg.col('RULE', 15) || 'MESSAGE');
    out_pkg.hr;
    FOR a IN (SELECT * FROM v_open_alerts
               WHERE p_state_code IS NULL OR state_code = UPPER(p_state_code)
               ORDER BY DECODE(severity, 'CRITICAL', 1, 'WARNING', 2, 3), observed_value / NULLIF(threshold_value, 0) DESC
               FETCH FIRST p_limit ROWS ONLY) LOOP
      i := i + 1;
      out_pkg.p(out_pkg.col(a.alert_id, 7) || out_pkg.col(a.status, 13) || out_pkg.col(a.severity, 9) ||
                out_pkg.col(a.rule_code, 15) || SUBSTR(a.message, 1, 90));
    END LOOP;
    IF i = 0 THEN out_pkg.p('  (no open alerts)'); END IF;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END list_alerts;

  PROCEDURE forecast_report (p_roster_id IN VARCHAR2) IS
    l_f facilities%ROWTYPE;
    l_found BOOLEAN := FALSE;
  BEGIN
    sec_pkg.require('VIEW_DATA');
    l_f := get_facility(p_roster_id);
    FOR r IN (SELECT * FROM forecast_runs WHERE facility_id = l_f.facility_id
               ORDER BY run_id DESC FETCH FIRST 1 ROWS ONLY) LOOP
      l_found := TRUE;
      out_pkg.title('Forecast - ' || l_f.facility_name || ' (' || l_f.roster_id || ')');
      out_pkg.kv('Run', '#' || r.run_id || ' on ' || TO_CHAR(r.run_at, 'YYYY-MM-DD HH24:MI'));
      out_pkg.kv('Last data day', TO_CHAR(r.last_data_date, 'YYYY-MM-DD'));
      out_pkg.kv('Capacity', NVL(l_f.rated_capacity, l_f.baseline_capacity));
      out_pkg.p;
      out_pkg.p('Back-test on the last ' || r.test_days || ' days (lower is better)');
      out_pkg.p('  ' || out_pkg.col('METHOD', 15) || out_pkg.rcol('MAE (people)', 14) || out_pkg.rcol('MAPE %', 10));
      out_pkg.p('  ' || out_pkg.col('MOVING_AVG', 15) || out_pkg.rcol(out_pkg.n(r.ma_mae, 2), 14) || out_pkg.rcol(out_pkg.n(r.ma_mape, 2), 10) ||
                CASE WHEN r.best_method = 'MOVING_AVG' THEN '   <- chosen' END);
      out_pkg.p('  ' || out_pkg.col('LINEAR_TREND', 15) || out_pkg.rcol(out_pkg.n(r.lr_mae, 2), 14) || out_pkg.rcol(out_pkg.n(r.lr_mape, 2), 10) ||
                CASE WHEN r.best_method = 'LINEAR_TREND' THEN '   <- chosen' END);
      out_pkg.p;
      out_pkg.p('  ' || out_pkg.col('DATE', 12) || out_pkg.rcol('MOVING_AVG', 12) || out_pkg.rcol('LINEAR', 10) || out_pkg.rcol('OCC % (best)', 14));
      FOR d IN (SELECT target_date,
                       MAX(CASE WHEN method = 'MOVING_AVG'   THEN predicted_population END) ma,
                       MAX(CASE WHEN method = 'LINEAR_TREND' THEN predicted_population END) lr,
                       MAX(CASE WHEN is_best = 'Y' THEN predicted_population END) best
                  FROM forecasts WHERE run_id = r.run_id
                 GROUP BY target_date
                HAVING MOD(target_date - r.last_data_date, 7) = 0 OR target_date - r.last_data_date IN (1, r.horizon_days)
                 ORDER BY target_date) LOOP
        out_pkg.p('  ' || out_pkg.col(TO_CHAR(d.target_date, 'YYYY-MM-DD'), 12) || out_pkg.rcol(out_pkg.n(d.ma, 1), 12) ||
                  out_pkg.rcol(out_pkg.n(d.lr, 1), 10) ||
                  out_pkg.rcol(out_pkg.n(100 * d.best / NULLIF(NVL(l_f.rated_capacity, l_f.baseline_capacity), 0), 1), 14));
      END LOOP;
    END LOOP;
    IF NOT l_found THEN
      out_pkg.p('No forecast yet for ' || l_f.roster_id || '. An analyst can run: EXEC jw_app.run_forecast(''' || l_f.roster_id || ''');');
    END IF;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END forecast_report;

  PROCEDURE forecast_summary (p_limit IN PLS_INTEGER DEFAULT 15) IS
  BEGIN
    sec_pkg.require('VIEW_DATA');
    out_pkg.title('Forecast method comparison (latest run of every jail)');
    FOR a IN (SELECT * FROM v_forecast_accuracy) LOOP
      out_pkg.kv('Jails forecast', out_pkg.n(a.jails));
      out_pkg.kv('Average MAE  MA / LR', a.avg_ma_mae || ' / ' || a.avg_lr_mae || ' people');
      out_pkg.kv('Median MAPE  MA / LR', a.median_ma_mape || '% / ' || a.median_lr_mape || '%');
      out_pkg.kv('Wins         MA / LR', a.ma_wins || ' / ' || a.lr_wins);
    END LOOP;
    out_pkg.p;
    out_pkg.p('Jails expected to be fullest in 30 days');
    out_pkg.hr;
    out_pkg.p(out_pkg.col('ROSTER', 24) || out_pkg.rcol('NOW', 8) || out_pkg.rcol('FORECAST', 10) ||
              out_pkg.rcol('CAPACITY', 10) || out_pkg.rcol('OCC %', 8) || '  METHOD');
    FOR r IN (SELECT * FROM v_forecast_latest ORDER BY predicted_occupancy_pct DESC NULLS LAST FETCH FIRST p_limit ROWS ONLY) LOOP
      out_pkg.p(out_pkg.col(r.roster_id, 24) || out_pkg.rcol(out_pkg.n(r.latest_population), 8) ||
                out_pkg.rcol(out_pkg.n(r.predicted_population), 10) || out_pkg.rcol(out_pkg.n(r.capacity), 10) ||
                out_pkg.rcol(out_pkg.n(r.predicted_occupancy_pct, 1), 8) || '  ' || r.best_method);
    END LOOP;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END forecast_summary;

  PROCEDURE load_report (p_batch_id IN NUMBER DEFAULT NULL) IS
  BEGIN
    sec_pkg.require('VIEW_LOAD_REPORT');
    etl_pkg.print_load_report(p_batch_id);
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END load_report;

  PROCEDURE show_rejects (p_rule_code IN VARCHAR2 DEFAULT NULL, p_limit IN PLS_INTEGER DEFAULT 10) IS
  BEGIN
    sec_pkg.require('VIEW_LOAD_REPORT');
    out_pkg.title('Sample of rejected rows' || CASE WHEN p_rule_code IS NOT NULL THEN ' - ' || UPPER(p_rule_code) END);
    out_pkg.p(out_pkg.col('ROW', 9) || out_pkg.col('RULE', 19) || out_pkg.col('ROSTER', 20) ||
              out_pkg.col('DATE', 11) || out_pkg.rcol('POP', 8) || '  DETAIL');
    out_pkg.hr;
    FOR r IN (SELECT * FROM rejected_rows
               WHERE p_rule_code IS NULL OR rule_code = UPPER(p_rule_code)
               ORDER BY reject_id FETCH FIRST p_limit ROWS ONLY) LOOP
      out_pkg.p(out_pkg.col(r.stg_row_id, 9) || out_pkg.col(r.rule_code, 19) || out_pkg.col(r.raw_roster_id, 20) ||
                out_pkg.col(r.raw_date, 11) || out_pkg.rcol(r.raw_population, 8) || '  ' || SUBSTR(r.reject_detail, 1, 60));
    END LOOP;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END show_rejects;

  PROCEDURE show_audit (p_limit IN PLS_INTEGER DEFAULT 20, p_table IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    sec_pkg.require('VIEW_AUDIT');
    out_pkg.title('History (latest first)');
    out_pkg.p(out_pkg.col('WHEN', 20) || out_pkg.col('WHO', 18) || out_pkg.col('ACTION', 9) ||
              out_pkg.col('TABLE.COLUMN', 28) || 'OLD -> NEW / NOTE');
    out_pkg.hr;
    FOR r IN (SELECT * FROM audit_log WHERE p_table IS NULL OR table_name = UPPER(p_table)
               ORDER BY audit_id DESC FETCH FIRST p_limit ROWS ONLY) LOOP
      out_pkg.p(out_pkg.col(TO_CHAR(r.changed_at, 'YYYY-MM-DD HH24:MI:SS'), 20) || out_pkg.col(r.changed_by, 18) ||
                out_pkg.col(r.action, 9) || out_pkg.col(r.table_name || NVL2(r.column_name, '.' || r.column_name, ''), 28) ||
                CASE WHEN r.old_value IS NOT NULL OR r.new_value IS NOT NULL
                     THEN NVL(r.old_value, '-') || ' -> ' || NVL(r.new_value, '-') || ' ' END ||
                '[' || r.record_key || '] ' || SUBSTR(r.note, 1, 60));
    END LOOP;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END show_audit;

  -- ================================================================ jail manager actions
  PROCEDURE record_count (p_roster_id IN VARCHAR2, p_date IN DATE, p_population IN NUMBER,
                          p_admissions IN NUMBER DEFAULT NULL, p_releases IN NUMBER DEFAULT NULL,
                          p_note IN VARCHAR2 DEFAULT NULL) IS
    l_f      facilities%ROWTYPE;
    l_exists PLS_INTEGER;
    l_prev   daily_counts%ROWTYPE;
    l_alerts PLS_INTEGER;
  BEGIN
    l_f := get_facility(p_roster_id);
    sec_pkg.require('RECORD_COUNT', l_f.facility_id);                       -- BR1-BR3
    check_values(p_population, p_admissions, p_releases, p_date);          -- BR4
    IF l_f.status = 'CLOSED' THEN                                           -- BR10
      err_pkg.raise_error(-20011, l_f.roster_id || ' is CLOSED; it cannot receive new counts.');
    END IF;
    SELECT COUNT(*) INTO l_exists FROM daily_counts
     WHERE facility_id = l_f.facility_id AND count_date = TRUNC(p_date);
    IF l_exists > 0 THEN                                                     -- BR5
      err_pkg.raise_error(-20013, l_f.roster_id || ' already has a count for ' || TO_CHAR(p_date, 'YYYY-MM-DD') ||
                                  '. Use jw_app.correct_count to change it.');
    END IF;
    BEGIN                                                                    -- BR6
      SELECT * INTO l_prev FROM daily_counts
       WHERE facility_id = l_f.facility_id AND count_date < TRUNC(p_date) AND count_date >= TRUNC(p_date) - 7
       ORDER BY count_date DESC FETCH FIRST 1 ROWS ONLY;
      IF l_prev.population > 0
         AND ABS(p_population - l_prev.population) / l_prev.population > 0.30
         AND ABS(p_population - l_prev.population) >= 25
         AND TRIM(p_note) IS NULL THEN
        err_pkg.raise_error(-20016, 'Population changes from ' || l_prev.population || ' (' ||
          TO_CHAR(l_prev.count_date, 'YYYY-MM-DD') || ') to ' || p_population ||
          ' (more than 30%). Please add a note explaining the change.');
      END IF;
    EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
    END;

    SELECT COUNT(*) INTO l_alerts FROM alerts WHERE facility_id = l_f.facility_id;
    INSERT INTO daily_counts (facility_id, count_date, population, admissions, releases, source, note)
    VALUES (l_f.facility_id, TRUNC(p_date), p_population, p_admissions, p_releases, 'MANUAL', p_note);
    ok('count recorded: ' || l_f.roster_id || ' ' || TO_CHAR(p_date, 'YYYY-MM-DD') || ' = ' || p_population || ' people');

    FOR a IN (SELECT * FROM alerts WHERE facility_id = l_f.facility_id ORDER BY alert_id
              OFFSET l_alerts ROWS) LOOP
      out_pkg.p('   -> NEW ALERT #' || a.alert_id || ' ' || a.rule_code || ': ' || a.message);
    END LOOP;
    COMMIT;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END record_count;

  PROCEDURE correct_count (p_roster_id IN VARCHAR2, p_date IN DATE, p_population IN NUMBER,
                           p_admissions IN NUMBER DEFAULT NULL, p_releases IN NUMBER DEFAULT NULL,
                           p_reason IN VARCHAR2 DEFAULT NULL) IS
    l_f  facilities%ROWTYPE;
    l_dc daily_counts%ROWTYPE;
  BEGIN
    l_f := get_facility(p_roster_id);
    sec_pkg.require('CORRECT_COUNT', l_f.facility_id);
    check_values(p_population, p_admissions, p_releases, p_date);
    IF TRIM(p_reason) IS NULL OR LENGTH(TRIM(p_reason)) < 5 THEN             -- BR7
      err_pkg.raise_error(-20021, 'A reason (at least 5 characters) is required to correct a count.');
    END IF;
    BEGIN
      SELECT * INTO l_dc FROM daily_counts WHERE facility_id = l_f.facility_id AND count_date = TRUNC(p_date);
    EXCEPTION WHEN NO_DATA_FOUND THEN
      err_pkg.raise_error(-20015, 'No count exists for ' || l_f.roster_id || ' on ' ||
                                  TO_CHAR(p_date, 'YYYY-MM-DD') || '. Use jw_app.record_count.');
    END;
    UPDATE daily_counts
       SET population = p_population,
           admissions = NVL(p_admissions, admissions),
           releases   = NVL(p_releases, releases),
           note       = SUBSTR('Correction: ' || p_reason, 1, 300)
     WHERE count_id = l_dc.count_id;
    ok('count corrected: ' || l_f.roster_id || ' ' || TO_CHAR(p_date, 'YYYY-MM-DD') || ' ' ||
       l_dc.population || ' -> ' || p_population || ' (history saved)');
    COMMIT;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END correct_count;

  PROCEDURE set_capacity (p_roster_id IN VARCHAR2, p_capacity IN NUMBER, p_reason IN VARCHAR2 DEFAULT NULL) IS
    l_f   facilities%ROWTYPE;
    l_cid NUMBER;
  BEGIN
    l_f := get_facility(p_roster_id);
    sec_pkg.require('SET_CAPACITY', l_f.facility_id);
    IF p_capacity IS NULL OR p_capacity < 1 OR p_capacity > 50000 OR p_capacity <> TRUNC(p_capacity) THEN   -- BR8
      err_pkg.raise_error(-20020, 'Rated capacity must be a whole number between 1 and 50,000.');
    END IF;
    IF l_f.latest_population IS NOT NULL AND p_capacity < l_f.latest_population / 2 THEN
      err_pkg.raise_error(-20020, 'Capacity ' || p_capacity || ' is less than half of the current population (' ||
                                  l_f.latest_population || '). This looks like a typing error.');
    END IF;
    IF TRIM(p_reason) IS NULL OR LENGTH(TRIM(p_reason)) < 5 THEN             -- BR7
      err_pkg.raise_error(-20021, 'A reason (at least 5 characters) is required to change the capacity.');
    END IF;
    UPDATE facilities SET rated_capacity = p_capacity WHERE facility_id = l_f.facility_id;
    sec_pkg.log_audit('FACILITIES', l_f.roster_id, 'DECISION', 'RATED_CAPACITY',
                      l_f.rated_capacity, p_capacity, p_reason);
    ok(l_f.roster_id || ' rated capacity set to ' || p_capacity || ' (was ' ||
       NVL(TO_CHAR(l_f.rated_capacity), 'not set, baseline ' || l_f.baseline_capacity) || ')');
    -- re-check today's situation against the new capacity
    SELECT MAX(count_id) KEEP (DENSE_RANK LAST ORDER BY count_date) INTO l_cid
      FROM daily_counts WHERE facility_id = l_f.facility_id;
    IF l_cid IS NOT NULL THEN
      monitor_pkg.evaluate_count(l_cid, FALSE);
    END IF;
    COMMIT;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END set_capacity;

  -- ================================================================ alerts
  PROCEDURE acknowledge_alert (p_alert_id IN NUMBER, p_note IN VARCHAR2 DEFAULT NULL) IS
    l_a alerts%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO l_a FROM alerts WHERE alert_id = p_alert_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      err_pkg.raise_error(-20030, 'Alert #' || p_alert_id || ' does not exist.');
    END;
    sec_pkg.require('ACK_ALERT', l_a.facility_id);
    IF l_a.status <> 'OPEN' THEN
      err_pkg.raise_error(-20031, 'Alert #' || p_alert_id || ' is ' || l_a.status || '; only OPEN alerts can be acknowledged.');
    END IF;
    UPDATE alerts SET status = 'ACKNOWLEDGED',
                      resolution_note = NVL(p_note, resolution_note)
     WHERE alert_id = p_alert_id;
    ok('alert #' || p_alert_id || ' acknowledged');
    COMMIT;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END acknowledge_alert;

  PROCEDURE close_alert (p_alert_id IN NUMBER, p_resolution IN VARCHAR2 DEFAULT NULL) IS
    l_a alerts%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO l_a FROM alerts WHERE alert_id = p_alert_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      err_pkg.raise_error(-20030, 'Alert #' || p_alert_id || ' does not exist.');
    END;
    sec_pkg.require('CLOSE_ALERT', l_a.facility_id);                         -- BR9
    IF TRIM(p_resolution) IS NULL OR LENGTH(TRIM(p_resolution)) < 5 THEN
      err_pkg.raise_error(-20021, 'A resolution note (at least 5 characters) is required to close an alert.');
    END IF;
    UPDATE alerts SET status = 'CLOSED', resolution_note = p_resolution WHERE alert_id = p_alert_id;
    ok('alert #' || p_alert_id || ' closed');
    COMMIT;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END close_alert;

  -- ================================================================ analyst / admin
  PROCEDURE run_forecast (p_roster_id IN VARCHAR2, p_horizon IN PLS_INTEGER DEFAULT 30) IS
    l_f   facilities%ROWTYPE;
    l_run NUMBER;
    l_al  PLS_INTEGER;
  BEGIN
    l_f := get_facility(p_roster_id);
    SELECT COUNT(*) INTO l_al FROM alerts WHERE facility_id = l_f.facility_id AND rule_code = 'FORECAST_OVER';
    l_run := forecast_pkg.run_forecast(l_f.facility_id, p_horizon);   -- does the role check
    COMMIT;
    ok('forecast run #' || l_run || ' saved for ' || l_f.roster_id);
    FOR a IN (SELECT * FROM alerts WHERE facility_id = l_f.facility_id AND rule_code = 'FORECAST_OVER'
               ORDER BY alert_id OFFSET l_al ROWS) LOOP
      out_pkg.p('   -> NEW ALERT #' || a.alert_id || ': ' || a.message);
    END LOOP;
    forecast_report(l_f.roster_id);
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END run_forecast;

  PROCEDURE run_forecast_all (p_state_code IN VARCHAR2 DEFAULT NULL) IS
    l_runs PLS_INTEGER; l_skip PLS_INTEGER; l_al0 PLS_INTEGER; l_al1 PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_al0 FROM alerts WHERE rule_code = 'FORECAST_OVER';
    forecast_pkg.run_all(UPPER(p_state_code), l_runs, l_skip);
    SELECT COUNT(*) INTO l_al1 FROM alerts WHERE rule_code = 'FORECAST_OVER';
    ok(l_runs || ' jails forecast, ' || l_skip || ' skipped (not enough recent data), ' ||
       (l_al1 - l_al0) || ' new FORECAST_OVER alerts');
    forecast_summary(10);
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END run_forecast_all;

  PROCEDURE run_jdi_load (p_stage IN BOOLEAN DEFAULT TRUE) IS
    l_batch NUMBER;
  BEGIN
    sec_pkg.require('RUN_ETL');
    out_pkg.p('Loading... (2.6 million rows take a few minutes on Oracle XE)');
    l_batch := etl_pkg.run_load('jdi_full_data.csv', p_stage);
    etl_pkg.print_load_report(l_batch);
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END run_jdi_load;

  PROCEDURE create_user (p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_role IN VARCHAR2,
                         p_email IN VARCHAR2 DEFAULT NULL, p_state_code IN VARCHAR2 DEFAULT NULL,
                         p_roster_id IN VARCHAR2 DEFAULT NULL) IS
    l_cnt PLS_INTEGER;
    l_fid NUMBER;
  BEGIN
    sec_pkg.require('MANAGE_USERS');
    SELECT COUNT(*) INTO l_cnt FROM app_users WHERE username = LOWER(TRIM(p_username));
    IF l_cnt > 0 THEN
      err_pkg.raise_error(-20040, 'Username "' || p_username || '" is already taken.');
    END IF;
    SELECT COUNT(*) INTO l_cnt FROM app_roles WHERE role_code = UPPER(p_role);
    IF l_cnt = 0 THEN
      err_pkg.raise_error(-20041, 'Role "' || p_role || '" does not exist (ADMIN, ANALYST, JAIL_MANAGER, VIEWER).');
    END IF;
    IF UPPER(p_role) = 'JAIL_MANAGER' THEN
      IF p_roster_id IS NULL THEN
        err_pkg.raise_error(-20041, 'A JAIL_MANAGER must be linked to a jail (p_roster_id).');
      END IF;
      l_fid := get_facility(p_roster_id).facility_id;
    END IF;
    INSERT INTO app_users (username, full_name, email, role_code, state_code, facility_id)
    VALUES (p_username, p_full_name, p_email, UPPER(p_role), UPPER(p_state_code), l_fid);
    ok('user ' || LOWER(p_username) || ' created with role ' || UPPER(p_role));
    COMMIT;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END create_user;

  PROCEDURE set_user_active (p_username IN VARCHAR2, p_active IN VARCHAR2) IS
  BEGIN
    sec_pkg.require('MANAGE_USERS');
    IF UPPER(p_active) NOT IN ('Y', 'N') THEN
      err_pkg.raise_error(-20012, 'p_active must be Y or N.');
    END IF;
    UPDATE app_users SET is_active = UPPER(p_active) WHERE username = LOWER(TRIM(p_username));
    IF SQL%ROWCOUNT = 0 THEN
      err_pkg.raise_error(-20002, 'User "' || p_username || '" does not exist.');
    END IF;
    ok('user ' || LOWER(p_username) || ' is now ' || CASE UPPER(p_active) WHEN 'Y' THEN 'ACTIVE' ELSE 'INACTIVE' END);
    COMMIT;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END set_user_active;

  PROCEDURE change_role (p_username IN VARCHAR2, p_role IN VARCHAR2,
                         p_state_code IN VARCHAR2 DEFAULT NULL, p_roster_id IN VARCHAR2 DEFAULT NULL) IS
    l_cnt PLS_INTEGER;
    l_fid NUMBER;
  BEGIN
    sec_pkg.require('MANAGE_USERS');
    SELECT COUNT(*) INTO l_cnt FROM app_roles WHERE role_code = UPPER(p_role);
    IF l_cnt = 0 THEN
      err_pkg.raise_error(-20041, 'Role "' || p_role || '" does not exist.');
    END IF;
    IF p_roster_id IS NOT NULL THEN
      l_fid := get_facility(p_roster_id).facility_id;
    END IF;
    UPDATE app_users SET role_code = UPPER(p_role), state_code = UPPER(p_state_code), facility_id = l_fid
     WHERE username = LOWER(TRIM(p_username));
    IF SQL%ROWCOUNT = 0 THEN
      err_pkg.raise_error(-20002, 'User "' || p_username || '" does not exist.');
    END IF;
    ok('user ' || LOWER(p_username) || ' now has role ' || UPPER(p_role));
    COMMIT;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END change_role;

  PROCEDURE set_facility_status (p_roster_id IN VARCHAR2, p_status IN VARCHAR2, p_reason IN VARCHAR2 DEFAULT NULL) IS
    l_f facilities%ROWTYPE;
  BEGIN
    l_f := get_facility(p_roster_id);
    sec_pkg.require('SET_FACILITY_STATUS', l_f.facility_id);
    IF UPPER(p_status) NOT IN ('CLOSED', 'ACTIVE') THEN
      err_pkg.raise_error(-20012, 'Status can only be set to CLOSED or ACTIVE.');
    END IF;
    IF TRIM(p_reason) IS NULL OR LENGTH(TRIM(p_reason)) < 5 THEN
      err_pkg.raise_error(-20021, 'A reason (at least 5 characters) is required to change a jail status.');
    END IF;
    UPDATE facilities SET status = UPPER(p_status) WHERE facility_id = l_f.facility_id;
    sec_pkg.log_audit('FACILITIES', l_f.roster_id, 'DECISION', 'STATUS', l_f.status, UPPER(p_status), p_reason);
    ok(l_f.roster_id || ' status ' || l_f.status || ' -> ' || UPPER(p_status));
    COMMIT;
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END set_facility_status;

  -- ================================================================ AI
  PROCEDURE ask (p_question IN VARCHAR2) IS
    l_answer CLOB;
    l_pos    PLS_INTEGER := 1;
    l_line   VARCHAR2(32767);
    l_nl     PLS_INTEGER;
  BEGIN
    out_pkg.title('Ask JailWatch');
    out_pkg.p('Q: ' || p_question);
    out_pkg.hr;
    l_answer := ai_pkg.ask(p_question);          -- role check inside
    -- print line by line (DBMS_OUTPUT lines are limited to 32767 chars)
    LOOP
      l_nl := DBMS_LOB.INSTR(l_answer, CHR(10), l_pos);
      IF l_nl = 0 THEN
        l_line := DBMS_LOB.SUBSTR(l_answer, 4000, l_pos);
      ELSE
        l_line := DBMS_LOB.SUBSTR(l_answer, LEAST(l_nl - l_pos, 4000), l_pos);
      END IF;
      out_pkg.p(CASE WHEN l_pos = 1 THEN 'A: ' ELSE '   ' END || l_line);
      EXIT WHEN l_nl = 0;
      l_pos := l_nl + 1;
    END LOOP;
    out_pkg.hr;
    out_pkg.p('(model ' || ai_pkg.model_name || ', data read only from the v_ai_* views)');
  EXCEPTION WHEN OTHERS THEN fail(SQLCODE, SQLERRM); RAISE;
  END ask;

END jw_app;
/
