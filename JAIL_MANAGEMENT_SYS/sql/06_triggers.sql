
-- =====================================================================
-- JailWatch | 06_triggers.sql (Run as JAILWATCH)
--
-- AUTOMATIC ACTIONS
--
-- A1. Automatically fill in calculated and tracking information:
--     - Calculate net_flow from admissions and releases.
--     - Record who entered a count and when it was entered.
--     - Record when alerts are acknowledged or closed.
--     - Record when a user account is deactivated.
--
-- A2. Create alerts when important limits are reached:
--     - OVER_CAPACITY
--     - NEAR_CAPACITY
--     - SURGE_7D
--
-- A3. Keep facility information updated:
--     - Update the latest population and reporting date.
--     - Increase the number of reported days.
--     - Update facility status when reporting becomes sufficient.
--
-- A4. Prevent actions that are not allowed:
--     - Daily counts cannot be deleted.
--     - Future dates and counts for closed facilities are not allowed.
--     - The facility and date of an existing count cannot be changed.
--     - Closed alerts cannot be reopened.
--     - Closing an alert requires a resolution note.
--     - The last active ADMIN account cannot be removed.
--     - Facility capacity must stay within the allowed limits.
--     - Users must have a valid session before making changes.
--
-- A5. Create a warning when a forecast predicts that capacity will
--     be exceeded.
--
-- AUDIT HISTORY
-- Important changes to daily counts, facilities, alerts, and users
-- are recorded in AUDIT_LOG.
-- Login, denied actions, and ETL runs are also recorded by other packages.
-- =====================================================================

SET DEFINE OFF


-- ---------------------------------------------------------------------
-- MONITOR_PKG: Contains the alert and monitoring procedures
-- ---------------------------------------------------------------------

CREATE OR REPLACE PACKAGE monitor_pkg AS

  -- Creates an alert if there is no existing open alert for the same rule.
  PROCEDURE create_alert (p_facility_id IN NUMBER, p_rule_code IN VARCHAR2,
                          p_alert_date IN DATE, p_observed IN NUMBER, p_threshold IN NUMBER,
                          p_message IN VARCHAR2, p_count_id IN NUMBER DEFAULT NULL,
                          p_forecast_id IN NUMBER DEFAULT NULL);

  -- Checks a count after it has been inserted or updated.
  PROCEDURE evaluate_count (p_count_id IN NUMBER, p_is_insert IN BOOLEAN);

END monitor_pkg;
/


CREATE OR REPLACE PACKAGE BODY monitor_pkg AS

  PROCEDURE create_alert (p_facility_id IN NUMBER, p_rule_code IN VARCHAR2,
                          p_alert_date IN DATE, p_observed IN NUMBER, p_threshold IN NUMBER,
                          p_message IN VARCHAR2, p_count_id IN NUMBER DEFAULT NULL,
                          p_forecast_id IN NUMBER DEFAULT NULL) IS

    l_open    PLS_INTEGER;
    l_enabled alert_rules.is_enabled%TYPE;

  BEGIN
    SELECT is_enabled INTO l_enabled FROM alert_rules WHERE rule_code = p_rule_code;

    IF l_enabled = 'N' THEN RETURN; END IF;

    SELECT COUNT(*) INTO l_open FROM alerts
     WHERE facility_id = p_facility_id AND rule_code = p_rule_code AND status <> 'CLOSED';

    IF l_open = 0 THEN
      INSERT INTO alerts (facility_id, rule_code, count_id, forecast_id, alert_date,
                          observed_value, threshold_value, message)
      VALUES (p_facility_id, p_rule_code, p_count_id, p_forecast_id, p_alert_date,
              p_observed, p_threshold, SUBSTR(p_message, 1, 400));
    END IF;

  END create_alert;


  PROCEDURE evaluate_count (p_count_id IN NUMBER, p_is_insert IN BOOLEAN) IS

    l_dc     daily_counts%ROWTYPE;
    l_f      facilities%ROWTYPE;
    l_cap    NUMBER;
    l_pct    NUMBER;
    l_prev   NUMBER;
    l_thr    NUMBER;
    l_label  VARCHAR2(120);

  BEGIN
    SELECT * INTO l_dc FROM daily_counts WHERE count_id = p_count_id;
    SELECT * INTO l_f  FROM facilities   WHERE facility_id = l_dc.facility_id;

    l_label := l_f.facility_name || ' (' || l_f.state_code || ')';


    -- Update the facility's latest population and reporting date.
    IF l_f.latest_count_date IS NULL OR l_dc.count_date >= l_f.latest_count_date THEN
      UPDATE facilities
         SET latest_count_date = l_dc.count_date,
             latest_population = l_dc.population
       WHERE facility_id = l_f.facility_id;
    END IF;

    -- Update the number of reported days and facility status for new counts.
    IF p_is_insert THEN
      UPDATE facilities
         SET days_reported = days_reported + 1,
             status = CASE WHEN status = 'STALE' THEN 'ACTIVE'
                           WHEN status = 'INSUFFICIENT_HISTORY'
                                AND days_reported + 1 >= etl_pkg.c_min_days THEN 'ACTIVE'
                           ELSE status END
       WHERE facility_id = l_f.facility_id;
    END IF;


    -- Only check alerts when the count is for the facility's latest date.
    IF l_f.latest_count_date IS NOT NULL AND l_dc.count_date < l_f.latest_count_date THEN
      RETURN;
    END IF;


    -- Check whether the facility has reached its capacity limit.
    l_cap := NVL(l_f.rated_capacity, l_f.baseline_capacity);

    IF l_cap > 0 THEN
      l_pct := 100 * l_dc.population / l_cap;

      SELECT threshold_pct INTO l_thr FROM alert_rules WHERE rule_code = 'OVER_CAPACITY';

      IF l_pct >= l_thr THEN
        create_alert(l_f.facility_id, 'OVER_CAPACITY', l_dc.count_date, l_dc.population, l_cap,
          l_label || ': ' || l_dc.population || ' people = ' || ROUND(l_pct, 1) ||
          '% of capacity ' || l_cap, p_count_id);

      ELSE
        SELECT threshold_pct INTO l_thr FROM alert_rules WHERE rule_code = 'NEAR_CAPACITY';

        IF l_pct >= l_thr THEN
          create_alert(l_f.facility_id, 'NEAR_CAPACITY', l_dc.count_date, l_dc.population, l_cap,
            l_label || ': ' || l_dc.population || ' people = ' || ROUND(l_pct, 1) ||
            '% of capacity ' || l_cap, p_count_id);
        END IF;
      END IF;
    END IF;


    -- Compare the current population with the population recorded seven days ago.
    SELECT MAX(population) INTO l_prev FROM daily_counts
     WHERE facility_id = l_dc.facility_id AND count_date = l_dc.count_date - 7;

    SELECT threshold_pct INTO l_thr FROM alert_rules WHERE rule_code = 'SURGE_7D';

    -- Create an alert if the population has increased significantly.
    IF l_prev > 0 AND l_dc.population >= l_prev * (1 + l_thr / 100) AND l_dc.population - l_prev >= 5 THEN
      create_alert(l_f.facility_id, 'SURGE_7D', l_dc.count_date, l_dc.population, l_prev,
        l_label || ': population rose from ' || l_prev || ' to ' || l_dc.population ||
        ' in 7 days (+' || ROUND(100 * (l_dc.population - l_prev) / l_prev, 1) || '%)', p_count_id);
    END IF;

  END evaluate_count;

END monitor_pkg;
/


-- =====================================================================
-- DAILY_COUNTS TRIGGERS
-- =====================================================================

CREATE OR REPLACE TRIGGER trg_dc_before_row

BEFORE INSERT OR UPDATE ON daily_counts

FOR EACH ROW

DECLARE
  l_status facilities.status%TYPE;

BEGIN
  -- Make sure the user has a valid session before changing daily counts.
  sec_pkg.assert_session('DAILY_COUNTS');


  -- Automatically calculate net flow using admissions and releases.
  :NEW.net_flow := CASE WHEN :NEW.admissions IS NOT NULL AND :NEW.releases IS NOT NULL
                        THEN :NEW.admissions - :NEW.releases END;


  IF INSERTING THEN

    -- Generate an ID automatically if one was not provided.
    IF :NEW.count_id IS NULL THEN
      :NEW.count_id := seq_count_id.NEXTVAL;
    END IF;

    -- Record the date and user who entered the count.
    :NEW.entered_at := NVL(:NEW.entered_at, SYSTIMESTAMP);
    :NEW.entered_by := NVL(:NEW.entered_by, sec_pkg.current_user_id);

  END IF;


  -- Do not allow the facility or date of an existing count to be changed.
  IF UPDATING AND (:NEW.facility_id <> :OLD.facility_id OR :NEW.count_date <> :OLD.count_date) THEN
    err_pkg.raise_error(-20012, 'The jail and the date of a count cannot be changed; only the values can be corrected.');
  END IF;


  IF NOT sec_pkg.g_bulk_mode THEN

    -- Remove the time part so that only the reporting date is stored.
    :NEW.count_date := TRUNC(:NEW.count_date);


    -- Do not allow counts to be entered for future dates.
    IF :NEW.count_date > TRUNC(SYSDATE) THEN
      err_pkg.raise_error(-20014, 'Count date ' || TO_CHAR(:NEW.count_date, 'YYYY-MM-DD') ||
                                  ' is in the future. You can only record today or past days.');
    END IF;


    -- Check whether the facility is still operating.
    SELECT status INTO l_status FROM facilities WHERE facility_id = :NEW.facility_id;

    -- Closed facilities cannot receive new population counts.
    IF l_status = 'CLOSED' THEN
      err_pkg.raise_error(-20011, 'Facility #' || :NEW.facility_id || ' is CLOSED; it cannot receive new counts.');
    END IF;

  END IF;

END;
/


-- This compound trigger collects changed count IDs and processes them
-- after the statement finishes. This prevents a mutating-table error
-- when the trigger needs to read DAILY_COUNTS.

CREATE OR REPLACE TRIGGER trg_dc_after_compound

FOR INSERT OR UPDATE OF population, admissions, releases ON daily_counts

COMPOUND TRIGGER

  TYPE t_ids IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

  g_ids     t_ids;
  g_insert  BOOLEAN;


  -- Clear the list and check whether the statement is inserting records.
  BEFORE STATEMENT IS
  BEGIN
    g_ids.DELETE;
    g_insert := INSERTING;
  END BEFORE STATEMENT;


  -- Collect the ID of each changed record.
  AFTER EACH ROW IS
  BEGIN
    IF NOT sec_pkg.g_bulk_mode THEN
      g_ids(g_ids.COUNT + 1) := :NEW.count_id;
    END IF;
  END AFTER EACH ROW;


  -- Process the collected records after all row changes are complete.
  AFTER STATEMENT IS
  BEGIN
    FOR i IN 1 .. g_ids.COUNT LOOP
      monitor_pkg.evaluate_count(g_ids(i), g_insert);
    END LOOP;

    g_ids.DELETE;
  END AFTER STATEMENT;

END trg_dc_after_compound;
/


-- Prevent users from deleting daily population records.
CREATE OR REPLACE TRIGGER trg_dc_no_delete

BEFORE DELETE ON daily_counts

FOR EACH ROW

BEGIN
  err_pkg.raise_error(-20017, 'Daily counts can never be deleted (count #' || :OLD.count_id ||
                              '). Use jw_app.correct_count with a reason instead.');
END;
/


-- Record changes made to population, admissions, and releases.
CREATE OR REPLACE TRIGGER trg_dc_audit

AFTER UPDATE ON daily_counts

FOR EACH ROW

DECLARE
  l_key VARCHAR2(100) := :NEW.facility_id || '/' || TO_CHAR(:NEW.count_date, 'YYYY-MM-DD');

BEGIN
  -- Bulk loading is recorded separately, so skip individual audit entries.
  IF sec_pkg.g_bulk_mode THEN RETURN; END IF;

  IF NVL(:OLD.population, -1) <> NVL(:NEW.population, -1) THEN
    sec_pkg.log_audit('DAILY_COUNTS', l_key, 'UPDATE', 'POPULATION', :OLD.population, :NEW.population, :NEW.note);
  END IF;

  IF NVL(:OLD.admissions, -1) <> NVL(:NEW.admissions, -1) THEN
    sec_pkg.log_audit('DAILY_COUNTS', l_key, 'UPDATE', 'ADMISSIONS', :OLD.admissions, :NEW.admissions, :NEW.note);
  END IF;

  IF NVL(:OLD.releases, -1) <> NVL(:NEW.releases, -1) THEN
    sec_pkg.log_audit('DAILY_COUNTS', l_key, 'UPDATE', 'RELEASES', :OLD.releases, :NEW.releases, :NEW.note);
  END IF;

END;
/


-- Record newly inserted daily population counts in the audit log.
CREATE OR REPLACE TRIGGER trg_dc_audit_ins

AFTER INSERT ON daily_counts

FOR EACH ROW

BEGIN
  IF sec_pkg.g_bulk_mode THEN RETURN; END IF;  -- Bulk loads are logged as one batch.

  sec_pkg.log_audit('DAILY_COUNTS', :NEW.facility_id || '/' || TO_CHAR(:NEW.count_date, 'YYYY-MM-DD'),
                    'INSERT', 'POPULATION', NULL, :NEW.population, :NEW.note);

END;
/


-- =====================================================================
-- FACILITIES TRIGGERS
-- =====================================================================

CREATE OR REPLACE TRIGGER trg_fac_before_row

BEFORE INSERT OR UPDATE ON facilities

FOR EACH ROW

BEGIN
  -- Check that the user has permission to make changes.
  sec_pkg.assert_session('FACILITIES');


  -- Make sure the rated capacity is within the allowed range.
  IF :NEW.rated_capacity IS NOT NULL AND (:NEW.rated_capacity < 1 OR :NEW.rated_capacity > 50000) THEN
    err_pkg.raise_error(-20020, 'Rated capacity must be between 1 and 50,000 (got ' || :NEW.rated_capacity || ').');
  END IF;


  IF UPDATING THEN

    -- Automatically update the date when a facility is modified.
    :NEW.updated_at := SYSTIMESTAMP;

    -- Do not allow the original JDI roster ID to be changed.
    IF :NEW.roster_id <> :OLD.roster_id THEN
      err_pkg.raise_error(-20012, 'The JDI roster id of a jail cannot be changed.');
    END IF;

  END IF;

END;
/


-- Record changes to facility capacity and status.
CREATE OR REPLACE TRIGGER trg_fac_audit

AFTER UPDATE OF rated_capacity, status, baseline_capacity ON facilities

FOR EACH ROW

BEGIN
  IF sec_pkg.g_bulk_mode THEN RETURN; END IF;

  IF NVL(:OLD.rated_capacity, -1) <> NVL(:NEW.rated_capacity, -1) THEN
    sec_pkg.log_audit('FACILITIES', :NEW.roster_id, 'UPDATE', 'RATED_CAPACITY', :OLD.rated_capacity, :NEW.rated_capacity);
  END IF;

  IF :OLD.status <> :NEW.status THEN
    sec_pkg.log_audit('FACILITIES', :NEW.roster_id, 'UPDATE', 'STATUS', :OLD.status, :NEW.status);
  END IF;

  IF NVL(:OLD.baseline_capacity, -1) <> NVL(:NEW.baseline_capacity, -1) THEN
    sec_pkg.log_audit('FACILITIES', :NEW.roster_id, 'UPDATE', 'BASELINE_CAPACITY', :OLD.baseline_capacity, :NEW.baseline_capacity);
  END IF;

END;
/


-- =====================================================================
-- ALERTS TRIGGERS
-- =====================================================================

CREATE OR REPLACE TRIGGER trg_alerts_before_update

BEFORE INSERT OR UPDATE ON alerts

FOR EACH ROW

BEGIN
  -- Make sure the user has a valid session before changing alerts.
  sec_pkg.assert_session('ALERTS');


  IF INSERTING THEN

    -- Every new alert starts with OPEN status.
    :NEW.status := 'OPEN';
    RETURN;

  END IF;


  -- Once an alert is closed, it cannot be changed or reopened.
  IF :OLD.status = 'CLOSED' THEN
    err_pkg.raise_error(-20031, 'Alert #' || :OLD.alert_id || ' is already CLOSED and cannot be changed or reopened.');
  END IF;


  -- An acknowledged alert cannot return to OPEN status.
  IF :OLD.status = 'ACKNOWLEDGED' AND :NEW.status = 'OPEN' THEN
    err_pkg.raise_error(-20031, 'Alert #' || :OLD.alert_id || ' was acknowledged; it cannot go back to OPEN.');
  END IF;


  -- Automatically record who acknowledged the alert and when.
  IF :NEW.status = 'ACKNOWLEDGED' AND :OLD.status = 'OPEN' THEN
    :NEW.acknowledged_at := SYSTIMESTAMP;
    :NEW.acknowledged_by := sec_pkg.current_user_id;
  END IF;


  -- Require a resolution note before an alert can be closed.
  IF :NEW.status = 'CLOSED' THEN

    IF TRIM(:NEW.resolution_note) IS NULL THEN
      err_pkg.raise_error(-20021, 'A resolution note is required to close alert #' || :OLD.alert_id || '.');
    END IF;

    -- Record who closed the alert and when.
    :NEW.closed_at := SYSTIMESTAMP;
    :NEW.closed_by := sec_pkg.current_user_id;

  END IF;

END;
/


-- Record when alerts are created or their status changes.
CREATE OR REPLACE TRIGGER trg_alerts_audit

AFTER INSERT OR UPDATE OF status ON alerts

FOR EACH ROW

BEGIN
  IF sec_pkg.g_bulk_mode THEN RETURN; END IF;

  IF INSERTING THEN
    sec_pkg.log_audit('ALERTS', TO_CHAR(:NEW.alert_id), 'INSERT', 'STATUS', NULL, 'OPEN',
                      :NEW.rule_code || ': ' || :NEW.message);
  ELSE
    sec_pkg.log_audit('ALERTS', TO_CHAR(:NEW.alert_id), 'UPDATE', 'STATUS', :OLD.status, :NEW.status,
                      NVL(:NEW.resolution_note, 'acknowledged'));
  END IF;

END;
/


-- =====================================================================
-- APP_USERS TRIGGERS
-- =====================================================================

CREATE OR REPLACE TRIGGER trg_users_before_row

BEFORE INSERT OR UPDATE ON app_users

FOR EACH ROW

BEGIN
  -- Check that the user has permission to change account information.
  sec_pkg.assert_session('APP_USERS');

  -- Store usernames in lowercase and remove unnecessary spaces.
  :NEW.username := LOWER(TRIM(:NEW.username));

  -- Record the date when an account is deactivated.
  IF INSERTING OR :NEW.is_active <> :OLD.is_active THEN
    :NEW.deactivated_at := CASE WHEN :NEW.is_active = 'N' THEN SYSTIMESTAMP END;
  END IF;

END;
/


-- Check that at least one active ADMIN account remains in the system.
-- This trigger runs after the statement so it can safely check APP_USERS.

CREATE OR REPLACE TRIGGER trg_users_last_admin

AFTER UPDATE OF role_code, is_active ON app_users

DECLARE
  l_admins PLS_INTEGER;

BEGIN
  SELECT COUNT(*) INTO l_admins FROM app_users WHERE role_code = 'ADMIN' AND is_active = 'Y';

  IF l_admins = 0 THEN
    err_pkg.raise_error(-20042, 'This change would leave the system without an active ADMIN. Not allowed.');
  END IF;

END;
/


-- Record new user accounts and important changes to existing accounts.
CREATE OR REPLACE TRIGGER trg_users_audit

AFTER INSERT OR UPDATE ON app_users

FOR EACH ROW

BEGIN
  IF INSERTING THEN

    sec_pkg.log_audit('APP_USERS', :NEW.username, 'INSERT', 'ROLE_CODE', NULL, :NEW.role_code);

  ELSE

    IF :OLD.role_code <> :NEW.role_code THEN
      sec_pkg.log_audit('APP_USERS', :NEW.username, 'UPDATE', 'ROLE_CODE', :OLD.role_code, :NEW.role_code);
    END IF;

    IF :OLD.is_active <> :NEW.is_active THEN
      sec_pkg.log_audit('APP_USERS', :NEW.username, 'UPDATE', 'IS_ACTIVE', :OLD.is_active, :NEW.is_active);
    END IF;

    IF NVL(:OLD.state_code, '-') <> NVL(:NEW.state_code, '-') THEN
      sec_pkg.log_audit('APP_USERS', :NEW.username, 'UPDATE', 'STATE_CODE', :OLD.state_code, :NEW.state_code);
    END IF;

    IF NVL(:OLD.facility_id, -1) <> NVL(:NEW.facility_id, -1) THEN
      sec_pkg.log_audit('APP_USERS', :NEW.username, 'UPDATE', 'FACILITY_ID', :OLD.facility_id, :NEW.facility_id);
    END IF;

  END IF;

END;
/


-- =====================================================================
-- FORECASTS TRIGGER
-- Create an alert when the best forecast predicts that capacity
-- will be exceeded.
-- =====================================================================

CREATE OR REPLACE TRIGGER trg_forecasts_after_insert

AFTER INSERT ON forecasts

FOR EACH ROW

WHEN (NEW.is_best = 'Y')

DECLARE
  l_f   facilities%ROWTYPE;
  l_cap NUMBER;
  l_thr NUMBER;

BEGIN
  SELECT * INTO l_f FROM facilities WHERE facility_id = :NEW.facility_id;

  -- Get the facility's capacity and the alert threshold.
  l_cap := NVL(l_f.rated_capacity, l_f.baseline_capacity);

  SELECT threshold_pct INTO l_thr FROM alert_rules WHERE rule_code = 'FORECAST_OVER';

  -- Create an alert if the predicted population reaches the warning limit.
  IF l_cap > 0 AND :NEW.predicted_population >= l_cap * l_thr / 100 THEN

    monitor_pkg.create_alert(
      p_facility_id => :NEW.facility_id,
      p_rule_code   => 'FORECAST_OVER',
      p_alert_date  => :NEW.target_date,
      p_observed    => :NEW.predicted_population,
      p_threshold   => l_cap,
      p_message     => l_f.facility_name || ' (' || l_f.state_code || '): forecast (' || :NEW.method ||
                       ') expects ' || ROUND(:NEW.predicted_population) || ' people on ' ||
                       TO_CHAR(:NEW.target_date, 'YYYY-MM-DD') || ', capacity is ' || l_cap,
      p_forecast_id => :NEW.forecast_id);

  END IF;

END;
/

PROMPT Triggers created.
