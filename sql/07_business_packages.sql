/* =====================================================================
   07_business_packages.sql      RUN AS: remit_app
   One package per kind of user. EVERY procedure starts with
   sec_pkg.check_access(user, action): this enforces Rule 1 (active
   account) and the role permissions, whether the call comes from the
   Streamlit website or from SQL Developer.

     sender_pkg   - compare providers, create/cancel requests,
                    rate alerts, notifications, trends
     officer_pkg  - review over-limit requests, monitor spreads,
                    suspend corridors, override fees, data quality
     admin_pkg    - users, providers, limits, FX rates, data load,
                    forecasts, audit history

   Query procedures return SYS_REFCURSOR result sets.
   In SQL Developer:   VARIABLE rc REFCURSOR
                       EXEC sender_pkg.my_requests(4, :rc)
                       PRINT rc
   ===================================================================== */
-- treat the ampersand sign as plain text, not as a variable to ask for
SET DEFINE OFF

-- =====================================================================
-- SENDER
-- =====================================================================
CREATE OR REPLACE PACKAGE sender_pkg AS
  PROCEDURE list_corridors(p_user_id IN NUMBER, p_rwanda_only IN CHAR DEFAULT 'Y', o_rc OUT SYS_REFCURSOR);

  -- Question 1: cheapest providers for a corridor and amount.
  -- HIGH_COST quotes (Rule 3) are never the PRIMARY recommendation.
  PROCEDURE compare_providers(p_user_id       IN  NUMBER,
                              p_corridor_code IN  VARCHAR2,
                              p_amount_lcu    IN  NUMBER,
                              o_rc            OUT SYS_REFCURSOR);

  -- Rules 2, 4 and 5 are checked here (and again in the triggers)
  PROCEDURE create_request(p_user_id       IN  NUMBER,
                           p_corridor_code IN  VARCHAR2,
                           p_quote_id      IN  NUMBER,
                           p_amount_lcu    IN  NUMBER,
                           o_request_id    OUT NUMBER,
                           o_status        OUT VARCHAR2,
                           o_message       OUT VARCHAR2);

  PROCEDURE cancel_request(p_user_id IN NUMBER, p_request_id IN NUMBER);
  PROCEDURE my_requests(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR);

  PROCEDURE set_rate_alert(p_user_id       IN  NUMBER,
                           p_corridor_code IN  VARCHAR2,
                           p_target_pct    IN  NUMBER,
                           o_alert_id      OUT NUMBER,
                           o_message       OUT VARCHAR2);
  PROCEDURE my_alerts(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR);

  PROCEDURE my_notifications(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR);
  PROCEDURE mark_notifications_read(p_user_id IN NUMBER);

  -- Question 2 / 4 for one corridor: history + forecast
  PROCEDURE corridor_trend(p_user_id IN NUMBER, p_corridor_code IN VARCHAR2, o_rc OUT SYS_REFCURSOR);

  -- helpers (also used by other packages)
  FUNCTION corridor_id_of(p_corridor_code IN VARCHAR2) RETURN NUMBER;
  FUNCTION latest_period(p_corridor_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION rwf_rate(p_currency IN VARCHAR2, p_period IN VARCHAR2) RETURN NUMBER;
END sender_pkg;
/

CREATE OR REPLACE PACKAGE BODY sender_pkg AS

  FUNCTION corridor_id_of(p_corridor_code IN VARCHAR2) RETURN NUMBER IS
    v_id corridors.corridor_id%TYPE;
  BEGIN
    SELECT corridor_id INTO v_id FROM corridors WHERE corridor_code = UPPER(TRIM(p_corridor_code));
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      err_pkg.raise_err(-20020, 'Corridor "' || p_corridor_code || '" does not exist. Use codes like GBRRWA or RWAKEN.');
  END corridor_id_of;

  FUNCTION latest_period(p_corridor_id IN NUMBER) RETURN VARCHAR2 IS
    v_period periods.period_code%TYPE;
  BEGIN
    SELECT MAX(p.period_code) KEEP (DENSE_RANK LAST ORDER BY p.period_index)
      INTO v_period
      FROM price_quotes q JOIN periods p ON p.period_code = q.period_code
     WHERE q.corridor_id = p_corridor_id;
    IF v_period IS NULL THEN
      err_pkg.raise_err(-20020, 'There are no prices for this corridor.');
    END IF;
    RETURN v_period;
  END latest_period;

  -- RWF value of 1 unit of a currency in a quarter (or the closest
  -- earlier quarter that has a rate)
  FUNCTION rwf_rate(p_currency IN VARCHAR2, p_period IN VARCHAR2) RETURN NUMBER IS
    v_rate NUMBER;
  BEGIN
    SELECT MAX(f.rwf_per_unit) KEEP (DENSE_RANK LAST ORDER BY p.period_index)
      INTO v_rate
      FROM fx_reference_rates f JOIN periods p ON p.period_code = f.period_code
     WHERE f.currency_code = p_currency
       AND p.period_index <= (SELECT period_index FROM periods WHERE period_code = p_period);
    IF v_rate IS NULL THEN
      err_pkg.raise_err(-20024, 'No reference rate to convert ' || p_currency || ' into RWF.');
    END IF;
    RETURN v_rate;
  END rwf_rate;

  PROCEDURE list_corridors(p_user_id IN NUMBER, p_rwanda_only IN CHAR DEFAULT 'Y', o_rc OUT SYS_REFCURSOR) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'VIEW_QUOTES');
    OPEN o_rc FOR
      SELECT c.corridor_code, s.country_name AS from_country, d.country_name AS to_country,
             c.source_currency, c.status, c.is_rwanda_corridor, c.is_east_africa
        FROM corridors c
        JOIN countries s ON s.country_code = c.source_country
        JOIN countries d ON d.country_code = c.dest_country
       WHERE (p_rwanda_only = 'N' OR c.is_rwanda_corridor = 'Y')
       ORDER BY c.is_rwanda_corridor DESC, c.corridor_code;
  END list_corridors;

  PROCEDURE compare_providers(p_user_id       IN  NUMBER,
                              p_corridor_code IN  VARCHAR2,
                              p_amount_lcu    IN  NUMBER,
                              o_rc            OUT SYS_REFCURSOR) IS
    v_corr   NUMBER;
    v_period VARCHAR2(7);
  BEGIN
    sec_pkg.check_access(p_user_id, 'VIEW_QUOTES');
    IF p_amount_lcu IS NULL OR p_amount_lcu <= 0 THEN
      err_pkg.raise_err(-20021, 'Please enter an amount greater than zero.');
    END IF;
    v_corr   := corridor_id_of(p_corridor_code);
    v_period := latest_period(v_corr);

    -- The World Bank priced 2 amounts per provider (tier 1 = USD 200,
    -- tier 2 = USD 500). We use the tier closest to the user's amount:
    -- its flat fee as a % of the user's amount + its FX margin.
    OPEN o_rc FOR
      WITH t AS (
        SELECT q.quote_id, pr.provider_name, pr.firm_type, q.channel, q.payment_instrument,
               q.pickup_method, q.speed, q.lcu_code, q.cost_flag, q.transparent,
               CASE WHEN q.amount2_lcu IS NOT NULL
                         AND p_amount_lcu > (q.amount1_lcu + q.amount2_lcu) / 2 THEN q.fee2_lcu
                    ELSE q.fee1_lcu END AS fee_lcu,
               CASE WHEN q.amount2_lcu IS NOT NULL
                         AND p_amount_lcu > (q.amount1_lcu + q.amount2_lcu) / 2 THEN q.fx_margin2_pct
                    ELSE q.fx_margin1_pct END AS fx_margin_pct
          FROM price_quotes q
          JOIN providers pr ON pr.provider_id = q.provider_id
         WHERE q.corridor_id = v_corr
           AND q.period_code = v_period
           AND pr.status = 'ACTIVE'
      ), c AS (
        SELECT t.*,
               ROUND(fee_lcu / p_amount_lcu * 100 + fx_margin_pct, 2) AS est_total_cost_pct
          FROM t
      )
      SELECT RANK() OVER (ORDER BY CASE WHEN cost_flag = 'HIGH_COST' THEN 1 ELSE 0 END,
                                   est_total_cost_pct) AS rank_no,
             quote_id, provider_name, channel, payment_instrument, pickup_method, speed,
             fee_lcu, lcu_code, fx_margin_pct, est_total_cost_pct,
             ROUND(p_amount_lcu * est_total_cost_pct / 100, 2) AS est_total_cost_lcu,
             cost_flag,
             CASE
               WHEN cost_flag = 'HIGH_COST' THEN 'NOT RECOMMENDED - FX margin above ' ||
                    rules_pkg.get_value('HIGH_COST_MARGIN_PCT') || '% (Rule 3)'
               WHEN RANK() OVER (ORDER BY CASE WHEN cost_flag = 'HIGH_COST' THEN 1 ELSE 0 END,
                                         est_total_cost_pct) = 1 THEN 'PRIMARY CHOICE'
               ELSE 'ALTERNATIVE'
             END AS recommendation,
             v_period AS price_period
        FROM c
       ORDER BY rank_no;
  END compare_providers;

  PROCEDURE create_request(p_user_id       IN  NUMBER,
                           p_corridor_code IN  VARCHAR2,
                           p_quote_id      IN  NUMBER,
                           p_amount_lcu    IN  NUMBER,
                           o_request_id    OUT NUMBER,
                           o_status        OUT VARCHAR2,
                           o_message       OUT VARCHAR2) IS
    v_corr      corridors%ROWTYPE;
    v_quote     price_quotes%ROWTYPE;
    v_prov_st   providers.status%TYPE;
    v_rate      NUMBER;
    v_rwf       NUMBER;
    v_min       NUMBER := rules_pkg.get_value('MIN_TRANSFER_RWF');
    v_daily     NUMBER := rules_pkg.get_value('DAILY_LIMIT_RWF');
    v_monthly   NUMBER := rules_pkg.get_value('MONTHLY_LIMIT_RWF');
    v_day_sum   NUMBER;
    v_month_sum NUMBER;
    v_fee       NUMBER;
    v_margin    NUMBER;
    v_cost      NUMBER;
    v_needs     CHAR(1) := 'N';
  BEGIN
    sec_pkg.check_access(p_user_id, 'CREATE_REQUEST');

    IF p_amount_lcu IS NULL OR p_amount_lcu <= 0 THEN
      err_pkg.raise_err(-20021, 'Please enter an amount greater than zero.');
    END IF;

    v_corr.corridor_id := corridor_id_of(p_corridor_code);
    SELECT * INTO v_corr FROM corridors WHERE corridor_id = v_corr.corridor_id;
    IF v_corr.is_rwanda_corridor = 'N' THEN
      err_pkg.raise_err(-20021, 'Transfer requests are only possible on Rwanda corridors ' ||
                        '(RWAKEN, GBRRWA, CANRWA, KENRWA, TZARWA). ' || v_corr.corridor_code || ' is for comparison only.');
    END IF;
    IF v_corr.status <> 'ACTIVE' THEN
      err_pkg.raise_err(-20022, 'Corridor ' || v_corr.corridor_code || ' is SUSPENDED. New requests are blocked.');
    END IF;

    BEGIN
      SELECT q.* INTO v_quote FROM price_quotes q WHERE q.quote_id = p_quote_id;
      SELECT status INTO v_prov_st FROM providers WHERE provider_id = v_quote.provider_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        err_pkg.raise_err(-20020, 'Quote ' || p_quote_id || ' does not exist.');
    END;
    IF v_quote.corridor_id <> v_corr.corridor_id THEN
      err_pkg.raise_err(-20021, 'Quote ' || p_quote_id || ' is not a price for corridor ' || v_corr.corridor_code || '.');
    END IF;
    IF v_quote.period_code <> latest_period(v_corr.corridor_id) THEN
      err_pkg.raise_err(-20021, 'Quote ' || p_quote_id || ' is an old price (' || v_quote.period_code ||
                        '). Use a quote from the latest quarter.');
    END IF;
    IF v_prov_st <> 'ACTIVE' THEN
      err_pkg.raise_err(-20022, 'This provider is deactivated by the administrator.');
    END IF;

    -- convert to RWF for the limits (Rule 2) and minimum (Rule 5)
    v_rate := rwf_rate(v_quote.lcu_code, v_quote.period_code);
    v_rwf  := ROUND(p_amount_lcu * v_rate, 2);

    -- Rule 5: Minimum Transfer Floor
    IF v_rwf < v_min THEN
      err_pkg.raise_err(-20010, 'Rule 5: ' || TO_CHAR(p_amount_lcu, 'FM999,999,990.00') || ' ' || v_quote.lcu_code ||
                        ' = ' || TO_CHAR(v_rwf, 'FM999,999,990') || ' RWF, below the minimum of ' ||
                        TO_CHAR(v_min, 'FM999,999,990') || ' RWF. Smaller transfers are not viable on this corridor.');
    END IF;

    -- Rule 2: Daily & Monthly Regulatory Ceiling (cancelled / rejected
    -- requests do not count)
    SELECT NVL(SUM(CASE WHEN created_at >= TRUNC(SYSDATE)        THEN amount_rwf END), 0),
           NVL(SUM(CASE WHEN created_at >= TRUNC(SYSDATE, 'MM')  THEN amount_rwf END), 0)
      INTO v_day_sum, v_month_sum
      FROM remittance_requests
     WHERE sender_id = p_user_id
       AND status NOT IN ('REJECTED', 'CANCELLED');

    IF v_day_sum + v_rwf > v_daily OR v_month_sum + v_rwf > v_monthly THEN
      v_needs := 'Y';
    END IF;

    -- estimated cost with the tier closest to the amount
    IF v_quote.amount2_lcu IS NOT NULL AND p_amount_lcu > (v_quote.amount1_lcu + v_quote.amount2_lcu) / 2 THEN
      v_fee := v_quote.fee2_lcu; v_margin := v_quote.fx_margin2_pct;
    ELSE
      v_fee := v_quote.fee1_lcu; v_margin := v_quote.fx_margin1_pct;
    END IF;
    v_cost := ROUND(v_fee / p_amount_lcu * 100 + v_margin, 2);

    INSERT INTO remittance_requests (sender_id, corridor_id, quote_id, amount_lcu, lcu_code, amount_rwf,
                                     est_fee_lcu, est_total_cost_pct, needs_approval, status)
    VALUES (p_user_id, v_corr.corridor_id, p_quote_id, p_amount_lcu, v_quote.lcu_code, v_rwf,
            v_fee, v_cost, v_needs,
            CASE v_needs WHEN 'Y' THEN 'PENDING_APPROVAL' ELSE 'SUBMITTED' END)
    RETURNING request_id, status INTO o_request_id, o_status;

    IF v_needs = 'Y' THEN
      o_message := 'Request ' || o_request_id || ' (' || TO_CHAR(v_rwf, 'FM999,999,990') || ' RWF) takes you over the ' ||
                   CASE WHEN v_day_sum + v_rwf > v_daily THEN 'daily ceiling of ' || TO_CHAR(v_daily, 'FM999,999,990')
                        ELSE 'monthly ceiling of ' || TO_CHAR(v_monthly, 'FM999,999,990') END ||
                   ' RWF. It is waiting for a Compliance Officer (Rule 2).';
    ELSE
      o_message := 'Request ' || o_request_id || ' submitted: ' || TO_CHAR(p_amount_lcu, 'FM999,999,990.00') || ' ' ||
                   v_quote.lcu_code || ' (' || TO_CHAR(v_rwf, 'FM999,999,990') || ' RWF), estimated cost ' ||
                   TO_CHAR(v_cost, 'FM990.00') || '%.';
    END IF;
    IF v_quote.cost_flag = 'HIGH_COST' THEN
      o_message := o_message || ' WARNING: this provider is flagged HIGH_COST (Rule 3).';
    END IF;
    COMMIT;
  END create_request;

  PROCEDURE cancel_request(p_user_id IN NUMBER, p_request_id IN NUMBER) IS
    v_owner  NUMBER;
    v_status VARCHAR2(20);
  BEGIN
    sec_pkg.check_access(p_user_id, 'CANCEL_REQUEST');
    BEGIN
      SELECT sender_id, status INTO v_owner, v_status
        FROM remittance_requests WHERE request_id = p_request_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        err_pkg.raise_err(-20020, 'Request ' || p_request_id || ' does not exist.');
    END;
    IF v_owner <> p_user_id THEN
      err_pkg.raise_err(-20002, 'You can only cancel your own requests.');
    END IF;
    IF v_status NOT IN ('SUBMITTED', 'PENDING_APPROVAL') THEN
      err_pkg.raise_err(-20023, 'Request ' || p_request_id || ' is ' || v_status || ' and cannot be cancelled.');
    END IF;
    UPDATE remittance_requests SET status = 'CANCELLED' WHERE request_id = p_request_id;
    COMMIT;
  END cancel_request;

  PROCEDURE my_requests(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'VIEW_OWN_REQUESTS');
    OPEN o_rc FOR
      SELECT r.request_id, c.corridor_code, pr.provider_name, r.amount_lcu, r.lcu_code, r.amount_rwf,
             r.est_total_cost_pct, r.status, r.needs_approval,
             TO_CHAR(r.created_at, 'YYYY-MM-DD HH24:MI') AS created,
             cr.comments AS officer_comment
        FROM remittance_requests r
        JOIN corridors c     ON c.corridor_id = r.corridor_id
        JOIN price_quotes q  ON q.quote_id = r.quote_id
        JOIN providers pr    ON pr.provider_id = q.provider_id
        LEFT JOIN compliance_reviews cr ON cr.request_id = r.request_id
       WHERE r.sender_id = p_user_id
       ORDER BY r.request_id DESC;
  END my_requests;

  PROCEDURE set_rate_alert(p_user_id       IN  NUMBER,
                           p_corridor_code IN  VARCHAR2,
                           p_target_pct    IN  NUMBER,
                           o_alert_id      OUT NUMBER,
                           o_message       OUT VARCHAR2) IS
    v_corr    NUMBER;
    v_best    NUMBER;
    v_best_q  NUMBER;
    v_period  VARCHAR2(7);
  BEGIN
    sec_pkg.check_access(p_user_id, 'SET_RATE_ALERT');
    IF p_target_pct IS NULL OR p_target_pct <= 0 OR p_target_pct >= 100 THEN
      err_pkg.raise_err(-20021, 'Target cost must be a percentage between 0 and 100.');
    END IF;
    v_corr := corridor_id_of(p_corridor_code);

    INSERT INTO rate_alerts (user_id, corridor_id, target_cost_pct)
    VALUES (p_user_id, v_corr, p_target_pct)
    RETURNING alert_id INTO o_alert_id;

    -- is the target already met by today's best (non high-cost) price?
    v_period := latest_period(v_corr);
    SELECT MIN(total_cost1_pct) KEEP (DENSE_RANK FIRST ORDER BY total_cost1_pct),
           MIN(quote_id)        KEEP (DENSE_RANK FIRST ORDER BY total_cost1_pct)
      INTO v_best, v_best_q
      FROM price_quotes
     WHERE corridor_id = v_corr
       AND period_code = v_period
       AND cost_flag <> 'HIGH_COST';

    IF v_best IS NOT NULL AND v_best <= p_target_pct THEN
      UPDATE rate_alerts SET status = 'TRIGGERED', triggered_at = SYSTIMESTAMP, triggered_quote_id = v_best_q
       WHERE alert_id = o_alert_id;
      INSERT INTO notifications (user_id, category, message)
      VALUES (p_user_id, 'RATE_ALERT', 'Your target of ' || p_target_pct || '% on ' || UPPER(p_corridor_code) ||
              ' is already met: best price today is ' || v_best || '% (quote ' || v_best_q || ').');
      o_message := 'Target already met: best price today is ' || v_best || '%.';
    ELSE
      o_message := 'Alert ' || o_alert_id || ' saved. Best price today is ' || NVL(TO_CHAR(v_best), 'n/a') ||
                   '%. You will be notified when a price at or below ' || p_target_pct || '% appears.';
    END IF;
    COMMIT;
  END set_rate_alert;

  PROCEDURE my_alerts(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'SET_RATE_ALERT');
    OPEN o_rc FOR
      SELECT a.alert_id, c.corridor_code, a.target_cost_pct, a.status,
             TO_CHAR(a.created_at, 'YYYY-MM-DD HH24:MI') AS created,
             TO_CHAR(a.triggered_at, 'YYYY-MM-DD HH24:MI') AS triggered, a.triggered_quote_id
        FROM rate_alerts a JOIN corridors c ON c.corridor_id = a.corridor_id
       WHERE a.user_id = p_user_id
       ORDER BY a.alert_id DESC;
  END my_alerts;

  PROCEDURE my_notifications(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'VIEW_NOTIFICATIONS');
    OPEN o_rc FOR
      SELECT notification_id, category, message, is_read,
             TO_CHAR(created_at, 'YYYY-MM-DD HH24:MI') AS created
        FROM notifications
       WHERE user_id = p_user_id
       ORDER BY notification_id DESC;
  END my_notifications;

  PROCEDURE mark_notifications_read(p_user_id IN NUMBER) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'VIEW_NOTIFICATIONS');
    UPDATE notifications SET is_read = 'Y' WHERE user_id = p_user_id AND is_read = 'N';
    COMMIT;
  END mark_notifications_read;

  PROCEDURE corridor_trend(p_user_id IN NUMBER, p_corridor_code IN VARCHAR2, o_rc OUT SYS_REFCURSOR) IS
    v_corr NUMBER;
  BEGIN
    sec_pkg.check_access(p_user_id, 'VIEW_TRENDS');
    v_corr := corridor_id_of(p_corridor_code);
    OPEN o_rc FOR
      SELECT p.period_code, p.period_index, 'ACTUAL' AS kind,
             ROUND(AVG(q.total_cost1_pct), 2) AS avg_total_cost_pct,
             ROUND(AVG(q.fee1_lcu / q.amount1_lcu * 100), 2) AS avg_fee_pct,
             ROUND(AVG(q.fx_margin1_pct), 2) AS avg_fx_margin_pct,
             ROUND(MIN(q.total_cost1_pct), 2) AS best_cost_pct,
             COUNT(*) AS quotes
        FROM price_quotes q JOIN periods p ON p.period_code = q.period_code
       WHERE q.corridor_id = v_corr
       GROUP BY p.period_code, p.period_index
      UNION ALL
      SELECT f.target_period, TO_NUMBER(SUBSTR(f.target_period, 1, 4)) * 4 + TO_NUMBER(SUBSTR(f.target_period, 6, 1)),
             'FORECAST_' || f.method, f.predicted_cost_pct, NULL, NULL, NULL, NULL
        FROM forecasts f
       WHERE f.corridor_id = v_corr
       ORDER BY 2, 3;
  END corridor_trend;

END sender_pkg;
/

-- =====================================================================
-- COMPLIANCE & FX OFFICER
-- =====================================================================
CREATE OR REPLACE PACKAGE officer_pkg AS
  PROCEDURE pending_requests(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR);

  -- decision = APPROVED or REJECTED. Rule 4 is checked here and by
  -- the trg_reviews trigger.
  PROCEDURE review_request(p_user_id    IN NUMBER,
                           p_request_id IN NUMBER,
                           p_decision   IN VARCHAR2,
                           p_comments   IN VARCHAR2);

  -- providers whose FX spread breaks Rule 3 in the latest quarter
  PROCEDURE spread_anomalies(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR);

  PROCEDURE set_corridor_status(p_user_id IN NUMBER, p_corridor_code IN VARCHAR2, p_status IN VARCHAR2);

  -- corridor rate override: correct a provider fee / margin
  PROCEDURE override_fee(p_user_id IN NUMBER, p_quote_id IN NUMBER,
                         p_new_fee IN NUMBER, p_new_margin IN NUMBER);

  PROCEDURE rejected_rows(p_user_id IN NUMBER, p_reason IN VARCHAR2 DEFAULT NULL, o_rc OUT SYS_REFCURSOR);
  PROCEDURE audit_trail(p_user_id IN NUMBER, p_table IN VARCHAR2 DEFAULT NULL, o_rc OUT SYS_REFCURSOR);
END officer_pkg;
/

CREATE OR REPLACE PACKAGE BODY officer_pkg AS

  PROCEDURE pending_requests(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'REVIEW_REQUEST');
    OPEN o_rc FOR
      SELECT r.request_id, u.username AS sender, c.corridor_code, pr.provider_name,
             r.amount_lcu, r.lcu_code, r.amount_rwf, r.est_total_cost_pct, q.cost_flag,
             TO_CHAR(r.created_at, 'YYYY-MM-DD HH24:MI') AS created,
             CASE WHEN r.sender_id = p_user_id THEN 'YOUR OWN - cannot review' END AS note
        FROM remittance_requests r
        JOIN app_users u    ON u.user_id = r.sender_id
        JOIN corridors c    ON c.corridor_id = r.corridor_id
        JOIN price_quotes q ON q.quote_id = r.quote_id
        JOIN providers pr   ON pr.provider_id = q.provider_id
       WHERE r.status = 'PENDING_APPROVAL'
       ORDER BY r.created_at;
  END pending_requests;

  PROCEDURE review_request(p_user_id    IN NUMBER,
                           p_request_id IN NUMBER,
                           p_decision   IN VARCHAR2,
                           p_comments   IN VARCHAR2) IS
    v_sender NUMBER;
  BEGIN
    sec_pkg.check_access(p_user_id, 'REVIEW_REQUEST');

    IF UPPER(p_decision) NOT IN ('APPROVED', 'REJECTED') THEN
      err_pkg.raise_err(-20021, 'Decision must be APPROVED or REJECTED.');
    END IF;
    IF TRIM(p_comments) IS NULL THEN
      err_pkg.raise_err(-20021, 'Please write a reason for the decision (it is kept in the history).');
    END IF;

    BEGIN
      SELECT sender_id INTO v_sender FROM remittance_requests WHERE request_id = p_request_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        err_pkg.raise_err(-20020, 'Request ' || p_request_id || ' does not exist.');
    END;

    -- Rule 4: Role Segregation of Duties
    IF v_sender = p_user_id THEN
      RAISE err_pkg.e_self_approval;
    END IF;

    -- the trigger trg_reviews updates the request and tells the sender
    INSERT INTO compliance_reviews (request_id, officer_id, decision, comments)
    VALUES (p_request_id, p_user_id, UPPER(p_decision), TRIM(p_comments));
    COMMIT;
  EXCEPTION
    WHEN err_pkg.e_self_approval THEN
      err_pkg.raise_err(-20012, 'Rule 4: you cannot approve or reject your own request (' || p_request_id ||
                        '). Another Compliance Officer must review it.');
  END review_request;

  PROCEDURE spread_anomalies(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'VIEW_ANOMALIES');
    OPEN o_rc FOR
      WITH last_p AS (
        SELECT q.corridor_id, MAX(p.period_index) AS pidx
          FROM price_quotes q JOIN periods p ON p.period_code = q.period_code
         GROUP BY q.corridor_id
      )
      SELECT c.corridor_code, pr.provider_name, q.period_code, q.channel,
             q.fx_margin1_pct, q.total_cost1_pct, q.cost_flag, q.transparent, q.quote_id
        FROM price_quotes q
        JOIN periods p    ON p.period_code = q.period_code
        JOIN last_p l     ON l.corridor_id = q.corridor_id AND l.pidx = p.period_index
        JOIN corridors c  ON c.corridor_id = q.corridor_id
        JOIN providers pr ON pr.provider_id = q.provider_id
       WHERE q.cost_flag = 'HIGH_COST'
       ORDER BY c.is_rwanda_corridor DESC, c.is_east_africa DESC, q.fx_margin1_pct DESC;
  END spread_anomalies;

  PROCEDURE set_corridor_status(p_user_id IN NUMBER, p_corridor_code IN VARCHAR2, p_status IN VARCHAR2) IS
    v_corr NUMBER;
  BEGIN
    sec_pkg.check_access(p_user_id, 'SET_CORRIDOR_STATUS');
    IF UPPER(p_status) NOT IN ('ACTIVE', 'SUSPENDED') THEN
      err_pkg.raise_err(-20021, 'Corridor status must be ACTIVE or SUSPENDED.');
    END IF;
    v_corr := sender_pkg.corridor_id_of(p_corridor_code);
    UPDATE corridors SET status = UPPER(p_status) WHERE corridor_id = v_corr;   -- audited by trigger
    COMMIT;
  END set_corridor_status;

  PROCEDURE override_fee(p_user_id IN NUMBER, p_quote_id IN NUMBER,
                         p_new_fee IN NUMBER, p_new_margin IN NUMBER) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'UPDATE_FEE');
    IF p_new_fee < 0 THEN
      err_pkg.raise_err(-20021, 'A fee cannot be negative.');
    END IF;
    IF p_new_margin < -20 OR p_new_margin > 60 THEN
      err_pkg.raise_err(-20021, 'An FX margin must be between -20% and 60%.');
    END IF;
    -- triggers: recalculate total cost + HIGH_COST flag, write history,
    -- fire rate alerts if the new price is cheap enough
    UPDATE price_quotes
       SET fee1_lcu = NVL(p_new_fee, fee1_lcu),
           fx_margin1_pct = NVL(p_new_margin, fx_margin1_pct)
     WHERE quote_id = p_quote_id;
    IF SQL%ROWCOUNT = 0 THEN
      err_pkg.raise_err(-20020, 'Quote ' || p_quote_id || ' does not exist.');
    END IF;
    COMMIT;
  END override_fee;

  PROCEDURE rejected_rows(p_user_id IN NUMBER, p_reason IN VARCHAR2 DEFAULT NULL, o_rc OUT SYS_REFCURSOR) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'VIEW_LOAD_REPORT');
    OPEN o_rc FOR
      SELECT reject_id, stg_row_id, source_id, period_code, corridor_code, firm, reason_code, reason_text
        FROM rejected_rows
       WHERE p_reason IS NULL OR reason_code = UPPER(p_reason)
       ORDER BY reject_id
       FETCH FIRST 500 ROWS ONLY;
  END rejected_rows;

  PROCEDURE audit_trail(p_user_id IN NUMBER, p_table IN VARCHAR2 DEFAULT NULL, o_rc OUT SYS_REFCURSOR) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'VIEW_AUDIT');
    OPEN o_rc FOR
      SELECT audit_id, TO_CHAR(changed_at, 'YYYY-MM-DD HH24:MI:SS') AS changed_at, changed_by_name,
             table_name, record_key, action, column_name, old_value, new_value
        FROM audit_log
       WHERE p_table IS NULL OR table_name = UPPER(p_table)
       ORDER BY audit_id DESC
       FETCH FIRST 500 ROWS ONLY;
  END audit_trail;

END officer_pkg;
/

-- =====================================================================
-- SYSTEM ADMINISTRATOR
-- =====================================================================
CREATE OR REPLACE PACKAGE admin_pkg AS
  PROCEDURE create_user(p_admin_id  IN  NUMBER,
                        p_username  IN  VARCHAR2,
                        p_full_name IN  VARCHAR2,
                        p_email     IN  VARCHAR2,
                        p_role      IN  VARCHAR2,
                        p_password  IN  VARCHAR2,
                        o_user_id   OUT NUMBER);
  PROCEDURE set_user_status(p_admin_id IN NUMBER, p_username IN VARCHAR2, p_status IN VARCHAR2);
  PROCEDURE list_users(p_admin_id IN NUMBER, o_rc OUT SYS_REFCURSOR);

  PROCEDURE set_provider_status(p_admin_id IN NUMBER, p_provider_name IN VARCHAR2, p_status IN VARCHAR2);

  -- regulatory ceilings and thresholds (live rule change)
  PROCEDURE set_rule(p_admin_id IN NUMBER, p_key IN VARCHAR2, p_value IN NUMBER);
  PROCEDURE list_rules(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR);

  PROCEDURE update_fx_rate(p_admin_id IN NUMBER, p_currency IN VARCHAR2, p_period IN VARCHAR2, p_rwf_per_unit IN NUMBER);

  PROCEDURE run_etl(p_admin_id IN NUMBER);
  PROCEDURE run_forecast(p_admin_id IN NUMBER);
END admin_pkg;
/

CREATE OR REPLACE PACKAGE BODY admin_pkg AS

  PROCEDURE create_user(p_admin_id  IN  NUMBER,
                        p_username  IN  VARCHAR2,
                        p_full_name IN  VARCHAR2,
                        p_email     IN  VARCHAR2,
                        p_role      IN  VARCHAR2,
                        p_password  IN  VARCHAR2,
                        o_user_id   OUT NUMBER) IS
  BEGIN
    sec_pkg.check_access(p_admin_id, 'MANAGE_USERS');
    IF NOT REGEXP_LIKE(TRIM(p_username), '^[A-Za-z][A-Za-z0-9_.]{2,39}$') THEN
      err_pkg.raise_err(-20021, 'Username must start with a letter and have 3-40 letters, digits, _ or .');
    END IF;
    IF LENGTH(p_password) < 8 THEN
      err_pkg.raise_err(-20021, 'Password must have at least 8 characters.');
    END IF;
    INSERT INTO app_users (username, full_name, email, role_code, password_hash)
    VALUES (LOWER(TRIM(p_username)), TRIM(p_full_name), LOWER(TRIM(p_email)), UPPER(p_role),
            sec_pkg.hash_password(TRIM(p_username), p_password))
    RETURNING user_id INTO o_user_id;
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      err_pkg.raise_err(-20021, 'Username or email "' || p_username || '" is already used.');
    WHEN OTHERS THEN
      IF SQLCODE = -2291 THEN   -- foreign key: unknown role
        err_pkg.raise_err(-20021, 'Role "' || p_role || '" does not exist. Use SENDER, OFFICER or ADMIN.');
      END IF;
      RAISE;
  END create_user;

  PROCEDURE set_user_status(p_admin_id IN NUMBER, p_username IN VARCHAR2, p_status IN VARCHAR2) IS
  BEGIN
    sec_pkg.check_access(p_admin_id, 'MANAGE_USERS');
    IF UPPER(p_status) NOT IN ('ACTIVE', 'INACTIVE', 'SUSPENDED') THEN
      err_pkg.raise_err(-20021, 'Status must be ACTIVE, INACTIVE or SUSPENDED.');
    END IF;
    UPDATE app_users SET status = UPPER(p_status) WHERE username = LOWER(TRIM(p_username));
    IF SQL%ROWCOUNT = 0 THEN
      err_pkg.raise_err(-20020, 'User "' || p_username || '" does not exist.');
    END IF;
    COMMIT;
  END set_user_status;

  PROCEDURE list_users(p_admin_id IN NUMBER, o_rc OUT SYS_REFCURSOR) IS
  BEGIN
    sec_pkg.check_access(p_admin_id, 'MANAGE_USERS');
    OPEN o_rc FOR
      SELECT user_id, username, full_name, email, role_code, status,
             TO_CHAR(created_at, 'YYYY-MM-DD') AS created,
             TO_CHAR(status_changed_at, 'YYYY-MM-DD HH24:MI') AS status_changed
        FROM app_users ORDER BY user_id;
  END list_users;

  PROCEDURE set_provider_status(p_admin_id IN NUMBER, p_provider_name IN VARCHAR2, p_status IN VARCHAR2) IS
  BEGIN
    sec_pkg.check_access(p_admin_id, 'MANAGE_PROVIDERS');
    IF UPPER(p_status) NOT IN ('ACTIVE', 'INACTIVE') THEN
      err_pkg.raise_err(-20021, 'Provider status must be ACTIVE or INACTIVE.');
    END IF;
    UPDATE providers SET status = UPPER(p_status) WHERE UPPER(provider_name) = UPPER(TRIM(p_provider_name));
    IF SQL%ROWCOUNT = 0 THEN
      err_pkg.raise_err(-20020, 'Provider "' || p_provider_name || '" does not exist.');
    END IF;
    COMMIT;
  END set_provider_status;

  PROCEDURE set_rule(p_admin_id IN NUMBER, p_key IN VARCHAR2, p_value IN NUMBER) IS
  BEGIN
    sec_pkg.check_access(p_admin_id, 'SET_RULE');
    IF p_value IS NULL OR p_value < 0 THEN
      err_pkg.raise_err(-20021, 'A rule value must be zero or more.');
    END IF;
    IF UPPER(p_key) = 'DAILY_LIMIT_RWF' AND p_value > rules_pkg.get_value('MONTHLY_LIMIT_RWF') THEN
      err_pkg.raise_err(-20021, 'The daily ceiling cannot be higher than the monthly ceiling.');
    END IF;
    UPDATE rule_settings SET num_value = p_value WHERE setting_key = UPPER(p_key);   -- audited
    IF SQL%ROWCOUNT = 0 THEN
      err_pkg.raise_err(-20020, 'Rule "' || p_key || '" does not exist.');
    END IF;
    -- a new HIGH_COST threshold re-flags the existing prices
    IF UPPER(p_key) = 'HIGH_COST_MARGIN_PCT' THEN
      UPDATE price_quotes
         SET cost_flag = CASE WHEN fx_margin1_pct > p_value THEN 'HIGH_COST'
                              WHEN fx_margin1_pct < 0 THEN 'PROMO' ELSE 'NORMAL' END
       WHERE cost_flag <> CASE WHEN fx_margin1_pct > p_value THEN 'HIGH_COST'
                               WHEN fx_margin1_pct < 0 THEN 'PROMO' ELSE 'NORMAL' END;
    END IF;
    COMMIT;
  END set_rule;

  PROCEDURE list_rules(p_user_id IN NUMBER, o_rc OUT SYS_REFCURSOR) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'VIEW_QUOTES');
    OPEN o_rc FOR
      SELECT setting_key, num_value, description, TO_CHAR(updated_at, 'YYYY-MM-DD HH24:MI') AS updated
        FROM rule_settings ORDER BY setting_key;
  END list_rules;

  PROCEDURE update_fx_rate(p_admin_id IN NUMBER, p_currency IN VARCHAR2, p_period IN VARCHAR2, p_rwf_per_unit IN NUMBER) IS
  BEGIN
    sec_pkg.check_access(p_admin_id, 'UPDATE_FX_RATE');
    IF p_rwf_per_unit IS NULL OR p_rwf_per_unit <= 0 THEN
      err_pkg.raise_err(-20021, 'An exchange rate must be greater than zero.');
    END IF;
    UPDATE fx_reference_rates SET rwf_per_unit = p_rwf_per_unit
     WHERE currency_code = UPPER(p_currency) AND period_code = p_period;    -- audited
    IF SQL%ROWCOUNT = 0 THEN
      err_pkg.raise_err(-20020, 'No reference rate for ' || p_currency || ' in ' || p_period || '.');
    END IF;
    COMMIT;
  END update_fx_rate;

  PROCEDURE run_etl(p_admin_id IN NUMBER) IS
  BEGIN
    etl_pkg.run_load(p_admin_id);           -- checks RUN_ETL itself
  END run_etl;

  PROCEDURE run_forecast(p_admin_id IN NUMBER) IS
  BEGIN
    forecast_pkg.run_all(p_admin_id);       -- checks RUN_FORECAST itself
  END run_forecast;

END admin_pkg;
/

PROMPT 07_business_packages.sql finished.
