/* =====================================================================
   04_triggers.sql          RUN AS: remit_app
   AUTOMATIC ACTIONS (each reacts to a real event):
     A1 trg_quotes_cost_flag   fill calculated values: total cost % and
                               HIGH_COST / PROMO flag (Rule 3)
     A2 trg_quotes_protect     block senders changing fees (Rule 4)
        trg_fx_protect, trg_rules_protect  (same for FX rates / limits)
     A3 trg_quotes_rate_alerts new cheaper price -> fire user rate alerts
     A4 trg_requests_guard     block requests that break Rules 2 and 5
     A5 trg_requests_notify    over-limit request -> alert all officers
     A6 trg_reviews            block self-approval (Rule 4) and update
                               the request status + notify the sender
     A7 trg_corridors_status   corridor suspended -> warn its users
     A8 trg_forecasts_warning  forecast says cost will rise -> warn users
     A9 trg_users_status       stamp the time an account status changes
   HISTORY (Rule 6): trg_*_audit triggers + trg_audit_immutable
   ===================================================================== */
-- treat the ampersand sign as plain text, not as a variable to ask for
SET DEFINE OFF

-- =====================================================================
-- PRICE QUOTES
-- =====================================================================

-- A1: calculated values + Rule 3 (Excessive FX Spread flag)
CREATE OR REPLACE TRIGGER trg_quotes_cost_flag
BEFORE INSERT OR UPDATE OF fee1_lcu, fx_margin1_pct, amount1_lcu, fee2_lcu, fx_margin2_pct
ON price_quotes
FOR EACH ROW
DECLARE
  v_limit NUMBER := rules_pkg.get_value('HIGH_COST_MARGIN_PCT');
BEGIN
  IF UPDATING THEN
    -- someone changed a fee or margin: recalculate total cost
    -- total cost % = fee as % of amount sent + FX margin %
    :NEW.total_cost1_pct := ROUND(:NEW.fee1_lcu / :NEW.amount1_lcu * 100 + :NEW.fx_margin1_pct, 2);
    IF :NEW.amount2_lcu IS NOT NULL AND :NEW.fee2_lcu IS NOT NULL AND :NEW.fx_margin2_pct IS NOT NULL THEN
      :NEW.total_cost2_pct := ROUND(:NEW.fee2_lcu / :NEW.amount2_lcu * 100 + :NEW.fx_margin2_pct, 2);
    END IF;
    :NEW.last_modified_by := sec_pkg.curr_user_id;
    :NEW.last_modified_at := SYSTIMESTAMP;
  END IF;

  IF :NEW.fx_margin1_pct > v_limit THEN
    :NEW.cost_flag := 'HIGH_COST';     -- never recommended as primary option
  ELSIF :NEW.fx_margin1_pct < 0 THEN
    :NEW.cost_flag := 'PROMO';         -- negative margin = promotion / special rate
  ELSE
    :NEW.cost_flag := 'NORMAL';
  END IF;
END;
/

-- A2: Rule 4 - senders may never change provider fee schedules
CREATE OR REPLACE TRIGGER trg_quotes_protect
BEFORE UPDATE OR DELETE ON price_quotes
FOR EACH ROW
BEGIN
  IF sec_pkg.curr_role = 'SENDER' THEN
    err_pkg.raise_err(-20013, 'Rule 4: senders are not allowed to modify provider fee schedules (quote ' ||
                      :OLD.quote_id || ').');
  END IF;
END;
/

-- History of fee / margin changes (Rule 6)
CREATE OR REPLACE TRIGGER trg_quotes_audit
AFTER UPDATE OR DELETE ON price_quotes
FOR EACH ROW
BEGIN
  IF DELETING THEN
    audit_pkg.log_change('PRICE_QUOTES', :OLD.quote_id, 'DELETE', NULL,
                         'fee1=' || :OLD.fee1_lcu || ' margin1=' || :OLD.fx_margin1_pct, NULL, FALSE);
  ELSE
    audit_pkg.log_change('PRICE_QUOTES', :OLD.quote_id, 'UPDATE', 'FEE1_LCU',        :OLD.fee1_lcu,        :NEW.fee1_lcu);
    audit_pkg.log_change('PRICE_QUOTES', :OLD.quote_id, 'UPDATE', 'FX_MARGIN1_PCT',  :OLD.fx_margin1_pct,  :NEW.fx_margin1_pct);
    audit_pkg.log_change('PRICE_QUOTES', :OLD.quote_id, 'UPDATE', 'FEE2_LCU',        :OLD.fee2_lcu,        :NEW.fee2_lcu);
    audit_pkg.log_change('PRICE_QUOTES', :OLD.quote_id, 'UPDATE', 'FX_MARGIN2_PCT',  :OLD.fx_margin2_pct,  :NEW.fx_margin2_pct);
    audit_pkg.log_change('PRICE_QUOTES', :OLD.quote_id, 'UPDATE', 'COST_FLAG',       :OLD.cost_flag,       :NEW.cost_flag);
  END IF;
END;
/

-- A3: a new or changed price that is at or below a user's target
--     cost fires that user's rate alert. Compound trigger: rows are
--     collected first and alerts are checked once at the end, which
--     avoids the "mutating table" error and is fast during bulk loads.
CREATE OR REPLACE TRIGGER trg_quotes_rate_alerts
FOR INSERT OR UPDATE OF fee1_lcu, fx_margin1_pct ON price_quotes
COMPOUND TRIGGER
  TYPE t_hit IS RECORD (corridor_id NUMBER, quote_id NUMBER, cost NUMBER);
  TYPE t_hits IS TABLE OF t_hit;
  g_hits          t_hits := t_hits();
  g_active_alerts NUMBER := 0;

  BEFORE STATEMENT IS
  BEGIN
    SELECT COUNT(*) INTO g_active_alerts FROM rate_alerts WHERE status = 'ACTIVE';
  END BEFORE STATEMENT;

  AFTER EACH ROW IS
  BEGIN
    IF g_active_alerts > 0 THEN
      g_hits.EXTEND;
      g_hits(g_hits.LAST).corridor_id := :NEW.corridor_id;
      g_hits(g_hits.LAST).quote_id    := :NEW.quote_id;
      g_hits(g_hits.LAST).cost        := :NEW.total_cost1_pct;
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    FOR i IN 1 .. g_hits.COUNT LOOP
      FOR a IN (SELECT r.alert_id, r.user_id, r.target_cost_pct, c.corridor_code
                  FROM rate_alerts r JOIN corridors c ON c.corridor_id = r.corridor_id
                 WHERE r.corridor_id = g_hits(i).corridor_id
                   AND r.status = 'ACTIVE'
                   AND g_hits(i).cost <= r.target_cost_pct) LOOP
        UPDATE rate_alerts
           SET status = 'TRIGGERED', triggered_at = SYSTIMESTAMP,
               triggered_quote_id = g_hits(i).quote_id
         WHERE alert_id = a.alert_id AND status = 'ACTIVE';
        INSERT INTO notifications (user_id, category, message)
        VALUES (a.user_id, 'RATE_ALERT',
                'Good news: a price of ' || TO_CHAR(g_hits(i).cost, 'FM990.00') || '% is now available on ' ||
                a.corridor_code || ' (your target was ' || TO_CHAR(a.target_cost_pct, 'FM990.00') ||
                '%). Quote id ' || g_hits(i).quote_id || '.');
      END LOOP;
    END LOOP;
    g_hits.DELETE;
  END AFTER STATEMENT;
END trg_quotes_rate_alerts;
/

-- =====================================================================
-- FX REFERENCE RATES and RULE SETTINGS
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_fx_protect
BEFORE INSERT OR UPDATE OR DELETE ON fx_reference_rates
FOR EACH ROW
BEGIN
  IF sec_pkg.curr_role = 'SENDER' THEN
    err_pkg.raise_err(-20013, 'Rule 4: senders are not allowed to modify reference FX rates.');
  END IF;
  IF UPDATING THEN
    :NEW.updated_by := sec_pkg.curr_user_id;
    :NEW.updated_at := SYSTIMESTAMP;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_fx_audit
AFTER UPDATE OR DELETE ON fx_reference_rates
FOR EACH ROW
BEGIN
  IF DELETING THEN
    audit_pkg.log_change('FX_REFERENCE_RATES', :OLD.currency_code || '/' || :OLD.period_code, 'DELETE',
                         'RWF_PER_UNIT', :OLD.rwf_per_unit, NULL, FALSE);
  ELSE
    audit_pkg.log_change('FX_REFERENCE_RATES', :OLD.currency_code || '/' || :OLD.period_code, 'UPDATE',
                         'RWF_PER_UNIT', :OLD.rwf_per_unit, :NEW.rwf_per_unit);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_rules_protect
BEFORE UPDATE OR DELETE ON rule_settings
FOR EACH ROW
BEGIN
  IF sec_pkg.curr_role IN ('SENDER', 'OFFICER') THEN
    err_pkg.raise_err(-20002, 'Only an administrator may change regulatory limits and thresholds.');
  END IF;
  IF UPDATING THEN
    :NEW.updated_by := sec_pkg.curr_user_id;
    :NEW.updated_at := SYSTIMESTAMP;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_rules_audit
AFTER UPDATE ON rule_settings
FOR EACH ROW
BEGIN
  audit_pkg.log_change('RULE_SETTINGS', :OLD.setting_key, 'UPDATE', 'NUM_VALUE',
                       :OLD.num_value, :NEW.num_value);
END;
/

-- =====================================================================
-- REMITTANCE REQUESTS
-- =====================================================================

-- A4: blocks requests that break Rule 2 (no approval record) and
--     Rule 5 (minimum amount), even when someone writes the INSERT
--     or UPDATE by hand in SQL Developer.
CREATE OR REPLACE TRIGGER trg_requests_guard
BEFORE INSERT OR UPDATE ON remittance_requests
FOR EACH ROW
DECLARE
  v_min       NUMBER := rules_pkg.get_value('MIN_TRANSFER_RWF');
  v_daily     NUMBER := rules_pkg.get_value('DAILY_LIMIT_RWF');
  v_reviews   NUMBER;
BEGIN
  IF INSERTING THEN
    -- Rule 5: minimum transfer floor
    IF :NEW.amount_rwf < v_min THEN
      err_pkg.raise_err(-20010, 'Rule 5: ' || TO_CHAR(:NEW.amount_rwf, 'FM999,999,990') ||
                        ' RWF is below the minimum of ' || TO_CHAR(v_min, 'FM999,999,990') ||
                        ' RWF. Smaller amounts are not viable on a remittance corridor.');
    END IF;
    -- Rule 2: one single request above the daily ceiling can never
    --         skip the approval step
    IF :NEW.amount_rwf > v_daily AND :NEW.needs_approval = 'N' THEN
      err_pkg.raise_err(-20011, 'Rule 2: a request above ' || TO_CHAR(v_daily, 'FM999,999,990') ||
                        ' RWF must go to a Compliance Officer for approval.');
    END IF;
  ELSE
    :NEW.updated_at := SYSTIMESTAMP;
  END IF;

  -- Rule 2: an over-limit request can never be SUBMITTED directly
  IF :NEW.needs_approval = 'Y' AND :NEW.status = 'SUBMITTED' THEN
    err_pkg.raise_err(-20011, 'Rule 2: this request is above the daily/monthly ceiling and needs a ' ||
                      'Compliance Officer approval record before it can go through.');
  END IF;

  -- Rule 2 / 6: APPROVED or REJECTED only with a real review record
  IF :NEW.status IN ('APPROVED', 'REJECTED')
     AND (INSERTING OR :OLD.status <> :NEW.status) THEN
    IF INSERTING THEN
      v_reviews := 0;
    ELSE
      SELECT COUNT(*) INTO v_reviews
        FROM compliance_reviews
       WHERE request_id = :NEW.request_id
         AND decision   = :NEW.status;
    END IF;
    IF v_reviews = 0 THEN
      err_pkg.raise_err(-20011, 'Rule 2: request ' || NVL(TO_CHAR(:NEW.request_id), '(new)') ||
                        ' cannot be set to ' || :NEW.status ||
                        ' without a Compliance Officer review record.');
    END IF;
  END IF;
END;
/

-- A5: over-limit request -> notify every active compliance officer
CREATE OR REPLACE TRIGGER trg_requests_notify
AFTER INSERT ON remittance_requests
FOR EACH ROW
BEGIN
  IF :NEW.status = 'PENDING_APPROVAL' THEN
    INSERT INTO notifications (user_id, category, message)
    SELECT user_id, 'APPROVAL',
           'Request ' || :NEW.request_id || ' for ' || TO_CHAR(:NEW.amount_rwf, 'FM999,999,990') ||
           ' RWF is above the regulatory ceiling and waits for your review.'
      FROM app_users
     WHERE role_code = 'OFFICER'
       AND status = 'ACTIVE'
       AND user_id <> :NEW.sender_id;

    INSERT INTO notifications (user_id, category, message)
    VALUES (:NEW.sender_id, 'INFO',
            'Your request ' || :NEW.request_id || ' is above the daily/monthly ceiling and was sent to a ' ||
            'Compliance Officer for approval.');
  ELSE
    INSERT INTO notifications (user_id, category, message)
    VALUES (:NEW.sender_id, 'INFO',
            'Your request ' || :NEW.request_id || ' for ' || TO_CHAR(:NEW.amount_rwf, 'FM999,999,990') ||
            ' RWF was logged with status ' || :NEW.status || '.');
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_requests_audit
AFTER INSERT OR UPDATE OF status ON remittance_requests
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    audit_pkg.log_change('REMITTANCE_REQUESTS', :NEW.request_id, 'INSERT', 'STATUS',
                         NULL, :NEW.status || ' (' || :NEW.amount_rwf || ' RWF)', FALSE);
  ELSE
    audit_pkg.log_change('REMITTANCE_REQUESTS', :OLD.request_id, 'UPDATE', 'STATUS',
                         :OLD.status, :NEW.status);
  END IF;
END;
/

-- =====================================================================
-- COMPLIANCE REVIEWS
-- A6: before - Rule 4 (no self-approval, only officers decide)
--     after  - record the decision in the history, update the request
--              status automatically and tell the sender.
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_reviews
FOR INSERT ON compliance_reviews
COMPOUND TRIGGER
  TYPE t_rev IS RECORD (request_id NUMBER, decision VARCHAR2(10), sender_id NUMBER, comments VARCHAR2(400));
  TYPE t_revs IS TABLE OF t_rev;
  g_revs t_revs := t_revs();

  BEFORE EACH ROW IS
    v_sender  NUMBER;
    v_status  VARCHAR2(20);
    v_role    VARCHAR2(20);
    v_ostatus VARCHAR2(10);
  BEGIN
    BEGIN
      SELECT sender_id, status INTO v_sender, v_status
        FROM remittance_requests WHERE request_id = :NEW.request_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        err_pkg.raise_err(-20020, 'Request ' || :NEW.request_id || ' does not exist.');
    END;

    SELECT role_code, status INTO v_role, v_ostatus
      FROM app_users WHERE user_id = :NEW.officer_id;

    IF v_role <> 'OFFICER' OR v_ostatus <> 'ACTIVE' THEN
      err_pkg.raise_err(-20002, 'Only an ACTIVE Compliance Officer can approve or reject requests.');
    END IF;

    -- Rule 4: segregation of duties
    IF v_sender = :NEW.officer_id THEN
      err_pkg.raise_err(-20012, 'Rule 4: a Compliance Officer cannot approve or reject their own request (' ||
                        :NEW.request_id || ').');
    END IF;

    IF v_status <> 'PENDING_APPROVAL' THEN
      err_pkg.raise_err(-20023, 'Request ' || :NEW.request_id || ' is ' || v_status ||
                        ', not waiting for approval.');
    END IF;

    g_revs.EXTEND;
    g_revs(g_revs.LAST).request_id := :NEW.request_id;
    g_revs(g_revs.LAST).decision   := :NEW.decision;
    g_revs(g_revs.LAST).sender_id  := v_sender;
    g_revs(g_revs.LAST).comments   := :NEW.comments;
  END BEFORE EACH ROW;

  AFTER EACH ROW IS
  BEGIN
    -- Rule 6: every approval decision goes to the history
    audit_pkg.log_change('COMPLIANCE_REVIEWS', :NEW.request_id, 'INSERT', 'DECISION',
                         'PENDING_APPROVAL', :NEW.decision || ': ' || :NEW.comments, FALSE);
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    FOR i IN 1 .. g_revs.COUNT LOOP
      UPDATE remittance_requests
         SET status = g_revs(i).decision
       WHERE request_id = g_revs(i).request_id;

      INSERT INTO notifications (user_id, category, message)
      VALUES (g_revs(i).sender_id, 'DECISION',
              'Your request ' || g_revs(i).request_id || ' was ' || g_revs(i).decision ||
              ' by Compliance. ' || g_revs(i).comments);
    END LOOP;
    g_revs.DELETE;
  END AFTER STATEMENT;
END trg_reviews;
/

-- =====================================================================
-- CORRIDORS
-- A7: when a corridor is suspended/re-opened, record it and warn the
--     users who follow it (alerts or recent requests).
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_corridors_status
AFTER UPDATE OF status ON corridors
FOR EACH ROW
BEGIN
  audit_pkg.log_change('CORRIDORS', :OLD.corridor_code, 'UPDATE', 'STATUS', :OLD.status, :NEW.status);

  IF :OLD.status <> :NEW.status THEN
    INSERT INTO notifications (user_id, category, message)
    SELECT DISTINCT u.user_id, 'INFO',
           'Corridor ' || :NEW.corridor_code || ' is now ' || :NEW.status ||
           CASE WHEN :NEW.status = 'SUSPENDED' THEN '. New requests on it are blocked.' ELSE '.' END
      FROM app_users u
     WHERE u.status = 'ACTIVE'
       AND (u.user_id IN (SELECT user_id FROM rate_alerts WHERE corridor_id = :NEW.corridor_id AND status = 'ACTIVE')
         OR u.user_id IN (SELECT sender_id FROM remittance_requests WHERE corridor_id = :NEW.corridor_id));
  END IF;
END;
/

-- =====================================================================
-- FORECASTS
-- A8: when the best forecast says cost will go UP next quarter,
--     warn the users who follow that corridor.
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_forecasts_warning
AFTER INSERT ON forecasts
FOR EACH ROW
WHEN (NEW.is_best = 'Y' AND NEW.predicted_cost_pct > NEW.last_actual_pct)
DECLARE
  v_code corridors.corridor_code%TYPE;
BEGIN
  SELECT corridor_code INTO v_code FROM corridors WHERE corridor_id = :NEW.corridor_id;

  INSERT INTO notifications (user_id, category, message)
  SELECT DISTINCT u.user_id, 'FORECAST',
         'Forecast: the average cost on ' || v_code || ' may rise from ' ||
         TO_CHAR(:NEW.last_actual_pct, 'FM990.00') || '% to ' || TO_CHAR(:NEW.predicted_cost_pct, 'FM990.00') ||
         '% in ' || :NEW.target_period || '. Consider sending earlier.'
    FROM app_users u
   WHERE u.status = 'ACTIVE'
     AND (u.user_id IN (SELECT user_id FROM rate_alerts WHERE corridor_id = :NEW.corridor_id AND status = 'ACTIVE')
       OR u.user_id IN (SELECT sender_id FROM remittance_requests WHERE corridor_id = :NEW.corridor_id));
END;
/

-- =====================================================================
-- USERS
-- =====================================================================
-- A9: stamp when an account status changes; an admin cannot lock
--     themselves out.
CREATE OR REPLACE TRIGGER trg_users_status
BEFORE UPDATE OF status, role_code ON app_users
FOR EACH ROW
BEGIN
  IF :OLD.status <> :NEW.status THEN
    :NEW.status_changed_at := SYSTIMESTAMP;
    IF :OLD.user_id = sec_pkg.curr_user_id AND :NEW.status <> 'ACTIVE' THEN
      err_pkg.raise_err(-20023, 'You cannot deactivate your own account.');
    END IF;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_users_audit
AFTER INSERT OR UPDATE OF status, role_code ON app_users
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    audit_pkg.log_change('APP_USERS', :NEW.username, 'INSERT', 'ROLE_CODE', NULL,
                         :NEW.role_code || '/' || :NEW.status, FALSE);
  ELSE
    audit_pkg.log_change('APP_USERS', :OLD.username, 'UPDATE', 'STATUS',    :OLD.status,    :NEW.status);
    audit_pkg.log_change('APP_USERS', :OLD.username, 'UPDATE', 'ROLE_CODE', :OLD.role_code, :NEW.role_code);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_providers_audit
AFTER UPDATE OF status ON providers
FOR EACH ROW
BEGIN
  audit_pkg.log_change('PROVIDERS', :OLD.provider_name, 'UPDATE', 'STATUS', :OLD.status, :NEW.status);
END;
/

-- =====================================================================
-- Rule 6: the history itself can never be changed or deleted
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_audit_immutable
BEFORE UPDATE OR DELETE ON audit_log
BEGIN
  err_pkg.raise_err(-20015, 'Rule 6: the audit history is immutable. Rows can be added, never changed or deleted.');
END;
/

PROMPT 04_triggers.sql finished.
