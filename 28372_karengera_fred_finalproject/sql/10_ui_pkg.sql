-- 10_ui_pkg.sql
-- option B: one procedure per action, run in sql developer with serveroutput on.
-- admin: create_user, deactivate_user, activate_user, change_role, list_users,
--        stage_data, load_data, reset_data, show_load_report, show_rejected, show_history
-- planner: show_city_summary, show_sector_growth, show_type_mix, show_footprint,
--          show_multistorey, run_forecast, show_forecast, show_alerts
-- inspector: show_my_sector, show_building, add_building, update_building, record_inspection

CREATE OR REPLACE PACKAGE kb_ui_pkg IS
  -- everyone
  PROCEDURE whoami(p_user IN VARCHAR2);

  -- admin
  PROCEDURE create_user(p_admin IN VARCHAR2, p_username IN VARCHAR2, p_full_name IN VARCHAR2,
                        p_role IN VARCHAR2, p_sector IN VARCHAR2 DEFAULT NULL);
  PROCEDURE deactivate_user(p_admin IN VARCHAR2, p_username IN VARCHAR2);
  PROCEDURE activate_user(p_admin IN VARCHAR2, p_username IN VARCHAR2);
  PROCEDURE change_role(p_admin IN VARCHAR2, p_username IN VARCHAR2, p_role IN VARCHAR2,
                        p_sector IN VARCHAR2 DEFAULT NULL);
  PROCEDURE list_users(p_admin IN VARCHAR2);
  PROCEDURE stage_data(p_admin IN VARCHAR2);
  PROCEDURE load_data(p_admin IN VARCHAR2);
  PROCEDURE reset_data(p_admin IN VARCHAR2);
  PROCEDURE show_load_report(p_admin IN VARCHAR2, p_run_id IN NUMBER DEFAULT NULL);
  PROCEDURE show_rejected(p_admin IN VARCHAR2, p_reason IN VARCHAR2 DEFAULT NULL, p_rows IN NUMBER DEFAULT 10);
  PROCEDURE show_history(p_admin IN VARCHAR2, p_rows IN NUMBER DEFAULT 20);

  -- planner
  PROCEDURE show_city_summary(p_user IN VARCHAR2);
  PROCEDURE show_sector_growth(p_user IN VARCHAR2, p_top IN NUMBER DEFAULT 10);
  PROCEDURE show_type_mix(p_user IN VARCHAR2, p_sector IN VARCHAR2 DEFAULT NULL);
  PROCEDURE show_footprint(p_user IN VARCHAR2, p_top IN NUMBER DEFAULT 10);
  PROCEDURE show_multistorey(p_user IN VARCHAR2, p_top IN NUMBER DEFAULT 10);
  PROCEDURE run_forecast(p_user IN VARCHAR2, p_year IN NUMBER);
  PROCEDURE show_forecast(p_user IN VARCHAR2, p_year IN NUMBER, p_top IN NUMBER DEFAULT 10);
  PROCEDURE show_alerts(p_user IN VARCHAR2, p_rows IN NUMBER DEFAULT 15);

  -- inspector
  PROCEDURE show_my_sector(p_user IN VARCHAR2);
  PROCEDURE show_building(p_user IN VARCHAR2, p_building_id IN NUMBER);
  PROCEDURE add_building(p_user IN VARCHAR2, p_building_id IN NUMBER, p_sector IN VARCHAR2,
                         p_type_code IN NUMBER, p_area_m2 IN NUMBER, p_height_m IN NUMBER);
  PROCEDURE update_building(p_user IN VARCHAR2, p_building_id IN NUMBER,
                            p_type_code IN NUMBER, p_height_m IN NUMBER);
  PROCEDURE record_inspection(p_user IN VARCHAR2, p_building_id IN NUMBER,
                              p_result IN VARCHAR2, p_notes IN VARCHAR2 DEFAULT NULL);
END kb_ui_pkg;
/

CREATE OR REPLACE PACKAGE BODY kb_ui_pkg IS

  c_width CONSTANT PLS_INTEGER := 72;

  -- helpers
  PROCEDURE say(p_text IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_text);
  END say;

  PROCEDURE print_rule(p_char IN VARCHAR2 DEFAULT '-') IS
  BEGIN
    say(RPAD(p_char, c_width, p_char));
  END print_rule;

  PROCEDURE title(p_text IN VARCHAR2) IS
  BEGIN
    print_rule('=');
    say(' ' || UPPER(p_text));
    print_rule('=');
  END title;

  FUNCTION fmt(p_num IN NUMBER, p_width IN PLS_INTEGER DEFAULT 12) RETURN VARCHAR2 IS
  BEGIN
    IF p_num IS NULL THEN
      RETURN LPAD('-', p_width);
    END IF;
    RETURN LPAD(TRIM(TO_CHAR(p_num, '999,999,999,990')), p_width);
  END fmt;

  FUNCTION fmt_pct(p_num IN NUMBER, p_width IN PLS_INTEGER DEFAULT 9) RETURN VARCHAR2 IS
  BEGIN
    IF p_num IS NULL THEN
      RETURN LPAD('-', p_width);
    END IF;
    RETURN LPAD(TRIM(TO_CHAR(p_num, '99,990.0')) || '%', p_width);
  END fmt_pct;

  -- prints errors (codes from kb_err_pkg)
  PROCEDURE report_error(p_code IN NUMBER, p_message IN VARCHAR2) IS
    v_kind VARCHAR2(20);
  BEGIN
    v_kind := CASE
                WHEN p_code BETWEEN -20004 AND -20001 THEN 'ACCESS DENIED'
                WHEN p_code BETWEEN -20017 AND -20010 THEN 'RULE BROKEN'
                ELSE 'ERROR'
              END;
    print_rule('!');
    say(' ' || v_kind || ': ' || kb_err_pkg.clean_message(p_message));
    print_rule('!');
  END report_error;

  PROCEDURE ok(p_text IN VARCHAR2) IS
  BEGIN
    say('OK: ' || p_text);
  END ok;

  -- everyone
  PROCEDURE whoami(p_user IN VARCHAR2) IS
    CURSOR c_me IS
      SELECT u.username, u.full_name, r.role_name, u.is_active, se.sector_name
        FROM app_users u
        JOIN roles r ON r.role_id = u.role_id
        LEFT JOIN sectors se ON se.sector_id = u.sector_id
       WHERE u.username = LOWER(TRIM(p_user));
    v_me c_me%ROWTYPE;
  BEGIN
    kb_sec_pkg.check_access(p_user, 'VIEW_REPORTS');
    OPEN c_me; FETCH c_me INTO v_me; CLOSE c_me;
    title('My account');
    say(RPAD(' Username', 16) || v_me.username);
    say(RPAD(' Full name', 16) || v_me.full_name);
    say(RPAD(' Role', 16) || v_me.role_name);
    say(RPAD(' Sector', 16) || NVL(v_me.sector_name, '(all - not limited)'));
    say(RPAD(' Active', 16) || v_me.is_active);
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END whoami;

  -- admin
  PROCEDURE create_user(p_admin IN VARCHAR2, p_username IN VARCHAR2, p_full_name IN VARCHAR2,
                        p_role IN VARCHAR2, p_sector IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    kb_admin_pkg.create_user(p_admin, p_username, p_full_name, p_role, p_sector);
    ok('User ' || LOWER(p_username) || ' created as ' || UPPER(p_role) ||
       CASE WHEN p_sector IS NOT NULL THEN ' for sector ' || p_sector END || '.');
  EXCEPTION
    WHEN kb_err_pkg.e_duplicate THEN
      report_error(SQLCODE, SQLERRM);
      say('Hint: choose another username, or use activate_user if the account exists.');
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END create_user;

  PROCEDURE deactivate_user(p_admin IN VARCHAR2, p_username IN VARCHAR2) IS
  BEGIN
    kb_admin_pkg.set_active(p_admin, p_username, 'N');
    ok('User ' || LOWER(p_username) || ' is now INACTIVE and cannot perform any action.');
  EXCEPTION
    WHEN kb_err_pkg.e_last_admin THEN
      report_error(SQLCODE, SQLERRM);
      say('Hint: create or activate another admin first.');
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END deactivate_user;

  PROCEDURE activate_user(p_admin IN VARCHAR2, p_username IN VARCHAR2) IS
  BEGIN
    kb_admin_pkg.set_active(p_admin, p_username, 'Y');
    ok('User ' || LOWER(p_username) || ' is now ACTIVE.');
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END activate_user;

  PROCEDURE change_role(p_admin IN VARCHAR2, p_username IN VARCHAR2, p_role IN VARCHAR2,
                        p_sector IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    kb_admin_pkg.change_role(p_admin, p_username, p_role, p_sector);
    ok('User ' || LOWER(p_username) || ' is now ' || UPPER(p_role) || '.');
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END change_role;

  PROCEDURE list_users(p_admin IN VARCHAR2) IS
    CURSOR c_users IS
      SELECT u.username, u.full_name, r.role_name, se.sector_name, u.is_active
        FROM app_users u
        JOIN roles r ON r.role_id = u.role_id
        LEFT JOIN sectors se ON se.sector_id = u.sector_id
       ORDER BY r.role_id, u.username;
  BEGIN
    kb_sec_pkg.check_access(p_admin, 'MANAGE_USERS');
    title('Users');
    say(RPAD(' Username', 18) || RPAD('Full name', 24) || RPAD('Role', 11) ||
         RPAD('Sector', 14) || 'Active');
    print_rule;
    FOR u IN c_users LOOP
      say(' ' || RPAD(u.username, 17) || RPAD(SUBSTR(u.full_name,1,23), 24) ||
           RPAD(u.role_name, 11) || RPAD(NVL(u.sector_name,'-'), 14) || u.is_active);
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END list_users;

  PROCEDURE stage_data(p_admin IN VARCHAR2) IS
  BEGIN
    kb_load_pkg.stage_raw_data(p_admin);
  EXCEPTION
    WHEN OTHERS THEN
      report_error(SQLCODE, SQLERRM);
      say('Hint: check that kigali_buildings.csv is in the KB_DATA_DIR folder.');
  END stage_data;

  PROCEDURE load_data(p_admin IN VARCHAR2) IS
    v_run_id NUMBER;
  BEGIN
    kb_load_pkg.clean_and_load(p_admin, v_run_id);
    ok('Load run ' || v_run_id || ' finished.');
  EXCEPTION
    WHEN kb_err_pkg.e_duplicate THEN
      report_error(SQLCODE, SQLERRM);
      say('Hint: run kb_ui_pkg.reset_data first.');
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END load_data;

  PROCEDURE reset_data(p_admin IN VARCHAR2) IS
  BEGIN
    kb_load_pkg.reset_project_data(p_admin);
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END reset_data;

  PROCEDURE show_load_report(p_admin IN VARCHAR2, p_run_id IN NUMBER DEFAULT NULL) IS
    v_run NUMBER := p_run_id;
  BEGIN
    kb_sec_pkg.check_access(p_admin, 'LOAD_DATA');
    IF v_run IS NULL THEN
      SELECT MAX(run_id) INTO v_run FROM load_runs;
    END IF;
    kb_load_pkg.print_load_report(v_run);
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_load_report;

  PROCEDURE show_rejected(p_admin IN VARCHAR2, p_reason IN VARCHAR2 DEFAULT NULL, p_rows IN NUMBER DEFAULT 10) IS
    CURSOR c_rej(cp_reason VARCHAR2, cp_rows NUMBER) IS
      SELECT reason, uid_raw, raw_line
        FROM rejected_rows
       WHERE run_id = (SELECT MAX(run_id) FROM load_runs)
         AND (cp_reason IS NULL OR UPPER(reason) LIKE '%' || UPPER(cp_reason) || '%')
       ORDER BY reject_id
       FETCH FIRST cp_rows ROWS ONLY;
  BEGIN
    kb_sec_pkg.check_access(p_admin, 'LOAD_DATA');
    title('Rejected rows (latest load)');
    FOR r IN c_rej(p_reason, p_rows) LOOP
      say(' [' || r.reason || '] UID=' || NVL(r.uid_raw, '?'));
      say('    raw: ' || SUBSTR(r.raw_line, 1, 62));
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_rejected;

  PROCEDURE show_history(p_admin IN VARCHAR2, p_rows IN NUMBER DEFAULT 20) IS
    CURSOR c_hist(cp_rows NUMBER) IS
      SELECT changed_at, changed_by, table_name, action, record_id, old_value, new_value
        FROM audit_log
       ORDER BY audit_id DESC
       FETCH FIRST cp_rows ROWS ONLY;
  BEGIN
    kb_sec_pkg.check_access(p_admin, 'VIEW_AUDIT');
    title('History (latest changes first)');
    FOR h IN c_hist(p_rows) LOOP
      say(' ' || TO_CHAR(h.changed_at, 'YYYY-MM-DD HH24:MI') || '  ' ||
           RPAD(h.changed_by, 15) || RPAD(h.action, 10) || h.table_name ||
           ' #' || NVL(h.record_id, '-'));
      IF h.old_value IS NOT NULL THEN say('      before: ' || SUBSTR(h.old_value, 1, 56)); END IF;
      IF h.new_value IS NOT NULL THEN say('      after : ' || SUBSTR(h.new_value, 1, 56)); END IF;
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_history;

  -- planner
  PROCEDURE show_city_summary(p_user IN VARCHAR2) IS
    v09 NUMBER; v15 NUMBER; vsec NUMBER; vfoot NUMBER;
  BEGIN
    kb_sec_pkg.check_access(p_user, 'VIEW_REPORTS');
    SELECT SUM(buildings_2009), SUM(buildings_2015), COUNT(*)
      INTO v09, v15, vsec
      FROM v_sector_growth;
    SELECT SUM(total_footprint_m2) INTO vfoot FROM v_sector_footprint;

    title('Kigali building stock - city summary');
    say(RPAD(' Sectors covered', 30)          || fmt(vsec));
    say(RPAD(' Buildings 2008-2009', 30)      || fmt(v09));
    say(RPAD(' Buildings 2015', 30)           || fmt(v15));
    say(RPAD(' Net change', 30)               || fmt(v15 - v09));
    say(RPAD(' Growth', 30)                   || fmt_pct(ROUND(100 * (v15 - v09) / NULLIF(v09,0), 1), 12));
    say(RPAD(' Total footprint 2015 (m2)', 30) || fmt(vfoot));
    say(RPAD(' Total footprint 2015 (km2)', 30) || LPAD(TO_CHAR(ROUND(vfoot / 1e6, 2), '990.00'), 12));
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_city_summary;

  PROCEDURE show_sector_growth(p_user IN VARCHAR2, p_top IN NUMBER DEFAULT 10) IS
    CURSOR c_growth(cp_top NUMBER) IS
      SELECT sector_name, district_name, buildings_2009, buildings_2015, net_change, growth_pct
        FROM v_sector_growth
       ORDER BY net_change DESC NULLS LAST
       FETCH FIRST cp_top ROWS ONLY;
  BEGIN
    kb_sec_pkg.check_access(p_user, 'VIEW_REPORTS');
    title('Sectors with the biggest growth (2008-09 to 2015)');
    say(RPAD(' Sector', 16) || RPAD('District', 13) || LPAD('2008-09', 10) ||
         LPAD('2015', 10) || LPAD('Change', 10) || LPAD('Growth', 10));
    print_rule;
    FOR r IN c_growth(p_top) LOOP
      say(' ' || RPAD(r.sector_name, 15) || RPAD(r.district_name, 13) ||
           fmt(r.buildings_2009, 10) || fmt(r.buildings_2015, 10) ||
           fmt(r.net_change, 10) || fmt_pct(r.growth_pct, 10));
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_sector_growth;

  PROCEDURE show_type_mix(p_user IN VARCHAR2, p_sector IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_mix(cp_sector VARCHAR2) IS
      SELECT type_name,
             SUM(CASE WHEN ref_year = 2009 THEN buildings ELSE 0 END) AS b2009,
             SUM(CASE WHEN ref_year = 2015 THEN buildings ELSE 0 END) AS b2015
        FROM v_type_mix
       WHERE cp_sector IS NULL OR UPPER(sector_name) = UPPER(cp_sector)
       GROUP BY type_code, type_name
       ORDER BY type_code;
    v_any BOOLEAN := FALSE;
  BEGIN
    kb_sec_pkg.check_access(p_user, 'VIEW_REPORTS');
    title('Building types - ' || NVL(p_sector, 'all of Kigali'));
    say(RPAD(' Type', 18) || LPAD('2008-09', 12) || LPAD('2015', 12) || LPAD('Change', 12));
    print_rule;
    FOR r IN c_mix(p_sector) LOOP
      v_any := TRUE;
      say(' ' || RPAD(r.type_name, 17) || fmt(r.b2009) || fmt(r.b2015) || fmt(r.b2015 - r.b2009));
    END LOOP;
    IF NOT v_any THEN
      say(' No buildings found for sector "' || p_sector || '".');
    END IF;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_type_mix;

  PROCEDURE show_footprint(p_user IN VARCHAR2, p_top IN NUMBER DEFAULT 10) IS
    CURSOR c_foot(cp_top NUMBER) IS
      SELECT sector_name, buildings_2015, total_footprint_m2, avg_footprint_m2
        FROM v_sector_footprint
       ORDER BY total_footprint_m2 DESC
       FETCH FIRST cp_top ROWS ONLY;
  BEGIN
    kb_sec_pkg.check_access(p_user, 'VIEW_REPORTS');
    title('Built footprint per sector (2015)');
    say(RPAD(' Sector', 18) || LPAD('Buildings', 12) || LPAD('Total m2', 16) || LPAD('Avg m2', 12));
    print_rule;
    FOR r IN c_foot(p_top) LOOP
      say(' ' || RPAD(r.sector_name, 17) || fmt(r.buildings_2015) ||
           fmt(r.total_footprint_m2, 16) || fmt(r.avg_footprint_m2));
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_footprint;

  PROCEDURE show_multistorey(p_user IN VARCHAR2, p_top IN NUMBER DEFAULT 10) IS
    CURSOR c_ms(cp_top NUMBER) IS
      SELECT sector_name, buildings_2015, multistorey_2015, multistorey_pct
        FROM v_sector_multistorey
       ORDER BY multistorey_2015 DESC
       FETCH FIRST cp_top ROWS ONLY;
  BEGIN
    kb_sec_pkg.check_access(p_user, 'VIEW_REPORTS');
    title('Multi-storey buildings per sector (2015)');
    say(' (Mid-rise/High-rise type, or about 3+ floors from height)');
    say(RPAD(' Sector', 18) || LPAD('Buildings', 12) || LPAD('Multi-storey', 14) || LPAD('Share', 10));
    print_rule;
    FOR r IN c_ms(p_top) LOOP
      say(' ' || RPAD(r.sector_name, 17) || fmt(r.buildings_2015) ||
           fmt(r.multistorey_2015, 14) || fmt_pct(r.multistorey_pct, 10));
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_multistorey;

  PROCEDURE run_forecast(p_user IN VARCHAR2, p_year IN NUMBER) IS
    v_lin NUMBER; v_cmp NUMBER; v_base NUMBER; v_warn NUMBER;
  BEGIN
    kb_predict_pkg.run_forecast(p_user, p_year);
    SELECT SUM(buildings_2015), SUM(linear_forecast), SUM(compound_forecast)
      INTO v_base, v_lin, v_cmp
      FROM v_forecast WHERE target_year = p_year;
    SELECT COUNT(*) INTO v_warn
      FROM alerts WHERE alert_type = 'GROWTH_WARNING' AND created_at >= SYSDATE - 1/1440;

    title('Forecast for ' || p_year || ' - method comparison');
    say(RPAD(' Buildings in 2015', 34)          || fmt(v_base));
    say(RPAD(' LINEAR forecast (used for alerts)', 34) || fmt(v_lin));
    say(RPAD(' COMPOUND forecast', 34)          || fmt(v_cmp));
    say(RPAD(' Difference between methods', 34) || fmt(v_cmp - v_lin));
    say(RPAD(' Sectors with growth warning', 34) || fmt(v_warn));
    say(' See details: kb_ui_pkg.show_forecast and kb_ui_pkg.show_alerts');
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END run_forecast;

  PROCEDURE show_forecast(p_user IN VARCHAR2, p_year IN NUMBER, p_top IN NUMBER DEFAULT 10) IS
    CURSOR c_fc(cp_year NUMBER, cp_top NUMBER) IS
      SELECT sector_name, buildings_2015, linear_forecast, compound_forecast,
             ROUND(100 * (linear_forecast - buildings_2015) / NULLIF(buildings_2015,0), 1) AS lin_growth
        FROM v_forecast
       WHERE target_year = cp_year
       ORDER BY linear_forecast - buildings_2015 DESC
       FETCH FIRST cp_top ROWS ONLY;
  BEGIN
    kb_sec_pkg.check_access(p_user, 'VIEW_REPORTS');
    title('Forecast ' || p_year || ' - sectors adding the most buildings');
    say(RPAD(' Sector', 18) || LPAD('2015', 10) || LPAD('Linear', 10) ||
         LPAD('Compound', 10) || LPAD('Growth*', 10));
    print_rule;
    FOR r IN c_fc(p_year, p_top) LOOP
      say(' ' || RPAD(r.sector_name, 17) || fmt(r.buildings_2015, 10) ||
           fmt(r.linear_forecast, 10) || fmt(r.compound_forecast, 10) || fmt_pct(r.lin_growth, 10));
    END LOOP;
    say(' * growth from 2015 using the LINEAR method');
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_forecast;

  PROCEDURE show_alerts(p_user IN VARCHAR2, p_rows IN NUMBER DEFAULT 15) IS
    CURSOR c_al(cp_rows NUMBER) IS
      SELECT created_at, alert_type, message
        FROM alerts
       ORDER BY alert_id DESC
       FETCH FIRST cp_rows ROWS ONLY;
  BEGIN
    kb_sec_pkg.check_access(p_user, 'VIEW_REPORTS');
    title('Latest alerts');
    FOR a IN c_al(p_rows) LOOP
      say(' ' || TO_CHAR(a.created_at, 'YYYY-MM-DD HH24:MI') || '  [' || a.alert_type || ']');
      say('    ' || SUBSTR(a.message, 1, 66));
      IF LENGTH(a.message) > 66 THEN say('    ' || SUBSTR(a.message, 67, 66)); END IF;
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_alerts;

  -- inspector
  PROCEDURE show_my_sector(p_user IN VARCHAR2) IS
    v_sector_id NUMBER; v_name sectors.sector_name%TYPE;
    v_total NUMBER; v_active NUMBER; v_demol NUMBER; v_constr NUMBER; v_insp NUMBER;
  BEGIN
    kb_sec_pkg.check_access(p_user, 'EDIT_BUILDING');
    SELECT u.sector_id, se.sector_name INTO v_sector_id, v_name
      FROM app_users u JOIN sectors se ON se.sector_id = u.sector_id
     WHERE u.username = LOWER(TRIM(p_user));

    SELECT COUNT(*),
           SUM(CASE WHEN status = 'ACTIVE' THEN 1 ELSE 0 END),
           SUM(CASE WHEN status = 'DEMOLISHED' THEN 1 ELSE 0 END),
           SUM(CASE WHEN status = 'UNDER_CONSTRUCTION' THEN 1 ELSE 0 END),
           SUM(CASE WHEN last_inspected IS NOT NULL THEN 1 ELSE 0 END)
      INTO v_total, v_active, v_demol, v_constr, v_insp
      FROM buildings WHERE sector_id = v_sector_id;

    title('My sector: ' || v_name);
    say(RPAD(' Building records', 30)   || fmt(v_total));
    say(RPAD(' Active', 30)             || fmt(v_active));
    say(RPAD(' Demolished', 30)         || fmt(v_demol));
    say(RPAD(' Under construction', 30) || fmt(v_constr));
    say(RPAD(' Inspected at least once', 30) || fmt(v_insp));
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_my_sector;

  PROCEDURE show_building(p_user IN VARCHAR2, p_building_id IN NUMBER) IS
    CURSOR c_b IS
      SELECT b.building_id, se.sector_name, b.area_m2, b.status, b.last_inspected,
             c.description AS change_desc
        FROM buildings b
        JOIN sectors se ON se.sector_id = b.sector_id
        JOIN change_types c ON c.change_code = b.change_code
       WHERE b.building_id = p_building_id;
    CURSOR c_obs IS
      SELECT p.period_label, t.type_name, o.height_m, o.est_floors, o.source
        FROM building_observations o
        JOIN survey_periods p ON p.period_id = o.period_id
        JOIN building_types t ON t.type_code = o.type_code
       WHERE o.building_id = p_building_id
       ORDER BY o.period_id;
    v_b c_b%ROWTYPE;
  BEGIN
    kb_sec_pkg.check_access(p_user, 'VIEW_REPORTS');
    OPEN c_b; FETCH c_b INTO v_b;
    IF c_b%NOTFOUND THEN
      CLOSE c_b;
      kb_err_pkg.raise_err(kb_err_pkg.c_not_found, 'Building ' || p_building_id || ' does not exist.');
    END IF;
    CLOSE c_b;

    title('Building ' || v_b.building_id);
    say(RPAD(' Sector', 18)         || v_b.sector_name);
    say(RPAD(' Footprint', 18)      || v_b.area_m2 || ' m2');
    say(RPAD(' Status', 18)         || v_b.status);
    say(RPAD(' Change 2009-15', 18) || v_b.change_desc);
    say(RPAD(' Last inspected', 18) || NVL(TO_CHAR(v_b.last_inspected, 'YYYY-MM-DD'), 'never'));
    print_rule;
    FOR o IN c_obs LOOP
      say(' ' || RPAD(o.period_label, 11) || RPAD(o.type_name, 14) ||
           'height ' || NVL(TO_CHAR(o.height_m), '-') || ' m, floors ' ||
           NVL(TO_CHAR(o.est_floors), '-') || ' (' || o.source || ')');
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END show_building;

  PROCEDURE add_building(p_user IN VARCHAR2, p_building_id IN NUMBER, p_sector IN VARCHAR2,
                         p_type_code IN NUMBER, p_area_m2 IN NUMBER, p_height_m IN NUMBER) IS
  BEGIN
    kb_building_pkg.add_building(p_user, p_building_id, p_sector, p_type_code, p_area_m2, p_height_m);
    ok('Building ' || p_building_id || ' added to ' || p_sector || '.');
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END add_building;

  PROCEDURE update_building(p_user IN VARCHAR2, p_building_id IN NUMBER,
                            p_type_code IN NUMBER, p_height_m IN NUMBER) IS
  BEGIN
    kb_building_pkg.update_building(p_user, p_building_id, p_type_code, p_height_m);
    ok('Building ' || p_building_id || ' updated (type ' || p_type_code ||
       ', height ' || p_height_m || ' m).');
  EXCEPTION
    WHEN kb_err_pkg.e_wrong_sector THEN
      report_error(SQLCODE, SQLERRM);
      say('Hint: ask an admin to assign you to that sector.');
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END update_building;

  PROCEDURE record_inspection(p_user IN VARCHAR2, p_building_id IN NUMBER,
                              p_result IN VARCHAR2, p_notes IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    kb_building_pkg.record_inspection(p_user, p_building_id, p_result, p_notes);
    ok('Inspection saved for building ' || p_building_id || ' (result ' || UPPER(p_result) || ').');
  EXCEPTION
    WHEN OTHERS THEN report_error(SQLCODE, SQLERRM);
  END record_inspection;

END kb_ui_pkg;
/
