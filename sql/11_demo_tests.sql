/* =====================================================================
   11_demo_tests.sql        RUN AS: remit_app   (after 10_run_load.sql)
   Shows every business rule and automatic action working.
   Each test prints PASS when the system behaves as the rule says
   (including "blocked with a clear error" when it should block).
   Run it with F5 (Run Script) and read the Script Output.
   ===================================================================== */
-- treat the ampersand sign as plain text, not as a variable to ask for
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  v_admin   NUMBER;  v_jean NUMBER;  v_aline NUMBER;
  v_eric    NUMBER;  v_grace NUMBER; v_paul NUMBER;  v_diane NUMBER;
  v_quote   NUMBER;  v_hc_quote NUMBER;
  v_req     NUMBER;  v_req_big NUMBER; v_req_jean NUMBER;
  v_status  VARCHAR2(30);
  v_msg     VARCHAR2(4000);
  v_alert   NUMBER;
  v_n       NUMBER;
  v_rc      SYS_REFCURSOR;
  v_orig_fee    NUMBER;
  v_orig_margin NUMBER;
  v_pass    PLS_INTEGER := 0;
  v_fail    PLS_INTEGER := 0;

  PROCEDURE title(p VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- ' || p || ' ---');
  END;
  PROCEDURE pass(p VARCHAR2) IS
  BEGIN
    v_pass := v_pass + 1;
    DBMS_OUTPUT.PUT_LINE('  PASS  ' || p);
  END;
  PROCEDURE fail(p VARCHAR2) IS
  BEGIN
    v_fail := v_fail + 1;
    DBMS_OUTPUT.PUT_LINE('  FAIL  ' || p);
  END;
  FUNCTION user_of(p VARCHAR2) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT user_id INTO v FROM app_users WHERE username = p;
    RETURN v;
  END;
BEGIN
  v_admin := user_of('admin'); v_jean := user_of('officer.jean'); v_aline := user_of('officer.aline');
  v_eric  := user_of('eric');  v_grace := user_of('grace'); v_paul := user_of('paul'); v_diane := user_of('diane');

  -- start clean: cancel eric's and jean's open requests from earlier runs or
  -- from the website, so today's totals (Rule 2) start from zero
  FOR r IN (SELECT request_id, sender_id FROM remittance_requests
             WHERE sender_id IN (v_eric, v_jean)
               AND status IN ('SUBMITTED', 'PENDING_APPROVAL')) LOOP
    sender_pkg.cancel_request(r.sender_id, r.request_id);
  END LOOP;
  -- approved requests still count for today, so the test uses a fresh
  -- check only when there are none
  SELECT COUNT(*) INTO v_n FROM remittance_requests
   WHERE sender_id = v_eric AND status = 'APPROVED' AND created_at >= TRUNC(SYSDATE);
  IF v_n > 0 THEN
    DBMS_OUTPUT.PUT_LINE('Note: eric has approved requests today, Rule 2 amounts may differ.');
  END IF;

  -- a normal and a high-cost price on Rwanda -> Kenya, latest quarter
  SELECT MIN(quote_id) KEEP (DENSE_RANK FIRST ORDER BY total_cost1_pct) INTO v_quote
    FROM price_quotes q JOIN corridors c ON c.corridor_id = q.corridor_id
   WHERE c.corridor_code = 'RWAKEN' AND q.cost_flag <> 'HIGH_COST'
     AND q.period_code = sender_pkg.latest_period(c.corridor_id);
  SELECT MAX(quote_id) INTO v_hc_quote
    FROM price_quotes q JOIN corridors c ON c.corridor_id = q.corridor_id
   WHERE c.corridor_code = 'RWAKEN' AND q.cost_flag = 'HIGH_COST'
     AND q.period_code = sender_pkg.latest_period(c.corridor_id);
  SELECT fee1_lcu, fx_margin1_pct INTO v_orig_fee, v_orig_margin FROM price_quotes WHERE quote_id = v_quote;
  DBMS_OUTPUT.PUT_LINE('Cheapest normal RWAKEN quote: ' || v_quote || ', a HIGH_COST quote: ' || NVL(TO_CHAR(v_hc_quote), 'none'));

  -- =================================================================
  title('RULE 1  Active Account Mandate');
  BEGIN
    sender_pkg.compare_providers(v_paul, 'RWAKEN', 200000, v_rc);
    fail('suspended user could compare prices');
  EXCEPTION WHEN err_pkg.e_inactive_account THEN pass('paul (SUSPENDED) blocked: ' || SQLERRM);
  END;
  BEGIN
    sender_pkg.my_requests(v_diane, v_rc);
    fail('inactive user could read requests');
  EXCEPTION WHEN err_pkg.e_inactive_account THEN pass('diane (INACTIVE) blocked: ' || SQLERRM);
  END;

  -- =================================================================
  title('RULE 5  Minimum Transfer Floor');
  BEGIN
    sender_pkg.create_request(v_eric, 'RWAKEN', v_quote, 5000, v_req, v_status, v_msg);
    fail('5,000 RWF request was accepted');
  EXCEPTION WHEN err_pkg.e_below_minimum THEN pass(SQLERRM);
  END;

  -- =================================================================
  title('RULE 2  Daily and Monthly Regulatory Ceiling');
  sender_pkg.create_request(v_eric, 'RWAKEN', v_quote, 300000, v_req, v_status, v_msg);
  IF v_status = 'SUBMITTED' THEN pass('300,000 RWF within limit -> ' || v_msg);
  ELSE fail('small request got ' || v_status); END IF;

  sender_pkg.create_request(v_eric, 'RWAKEN', v_quote, 2500000, v_req_big, v_status, v_msg);
  IF v_status = 'PENDING_APPROVAL' THEN pass('2,500,000 RWF over the daily ceiling -> ' || v_msg);
  ELSE fail('big request got ' || v_status); END IF;

  BEGIN   -- try to skip the officer by hand, like typing it in SQL Developer
    UPDATE remittance_requests SET status = 'APPROVED' WHERE request_id = v_req_big;
    fail('request approved without a review record');
  EXCEPTION WHEN err_pkg.e_needs_approval THEN pass('direct UPDATE blocked by trigger: ' || SQLERRM);
  END;

  -- =================================================================
  title('RULE 4  Role Segregation of Duties');
  sender_pkg.create_request(v_jean, 'RWAKEN', v_quote, 3000000, v_req_jean, v_status, v_msg);
  BEGIN
    officer_pkg.review_request(v_jean, v_req_jean, 'APPROVED', 'my own transfer');
    fail('officer approved own request');
  EXCEPTION WHEN err_pkg.e_self_approval THEN pass(SQLERRM);
  END;
  BEGIN
    officer_pkg.override_fee(v_eric, v_quote, 0, 0);
    fail('sender changed a provider fee through the package');
  EXCEPTION WHEN err_pkg.e_not_allowed THEN pass('package: ' || SQLERRM);
  END;
  BEGIN   -- the trigger also protects the table if a sender gets past the package
    sec_pkg.check_access(v_eric, 'VIEW_QUOTES');
    UPDATE price_quotes SET fee1_lcu = 0 WHERE quote_id = v_quote;
    fail('sender changed a fee directly');
  EXCEPTION WHEN err_pkg.e_sender_change THEN pass('trigger: ' || SQLERRM);
  END;
  BEGIN
    sec_pkg.check_access(v_eric, 'VIEW_QUOTES');
    UPDATE fx_reference_rates SET rwf_per_unit = 1 WHERE currency_code = 'KES' AND ROWNUM = 1;
    fail('sender changed an FX rate directly');
  EXCEPTION WHEN err_pkg.e_sender_change THEN pass('trigger: ' || SQLERRM);
  END;
  sec_pkg.clear_user;

  -- another officer may decide (automatic: status updated + sender told)
  officer_pkg.review_request(v_aline, v_req_jean, 'APPROVED', 'Documents checked');
  officer_pkg.review_request(v_jean, v_req_big, 'REJECTED', 'Source of funds not provided');
  SELECT status INTO v_status FROM remittance_requests WHERE request_id = v_req_big;
  IF v_status = 'REJECTED' THEN pass('trigger set request ' || v_req_big || ' to REJECTED after review');
  ELSE fail('request status is ' || v_status); END IF;
  SELECT status INTO v_status FROM remittance_requests WHERE request_id = v_req_jean;
  IF v_status = 'APPROVED' THEN pass('trigger set request ' || v_req_jean || ' to APPROVED after review');
  ELSE fail('request status is ' || v_status); END IF;

  -- =================================================================
  title('RULE 3  Excessive FX Spread Block');
  SELECT COUNT(*) INTO v_n FROM price_quotes
   WHERE fx_margin1_pct > rules_pkg.get_value('HIGH_COST_MARGIN_PCT') AND cost_flag <> 'HIGH_COST';
  IF v_n = 0 THEN pass('every quote with margin > 8% is flagged HIGH_COST');
  ELSE fail(v_n || ' quotes above 8% not flagged'); END IF;
  SELECT COUNT(*) INTO v_n FROM price_quotes WHERE cost_flag = 'HIGH_COST';
  DBMS_OUTPUT.PUT_LINE('        HIGH_COST quotes in the data: ' || v_n);

  -- an officer override pushes a margin above 8% -> trigger re-flags it
  officer_pkg.override_fee(v_jean, v_quote, NULL, 9.5);
  SELECT cost_flag INTO v_status FROM price_quotes WHERE quote_id = v_quote;
  IF v_status = 'HIGH_COST' THEN pass('margin changed to 9.5% -> trigger flagged quote HIGH_COST');
  ELSE fail('flag is ' || v_status); END IF;
  -- HIGH_COST is never the PRIMARY recommendation
  DECLARE
    v_rank NUMBER; v_qid NUMBER; v_rec VARCHAR2(200);
    r_prov VARCHAR2(200); r_ch VARCHAR2(20); r_pi VARCHAR2(100); r_pm VARCHAR2(60); r_sp VARCHAR2(30);
    r_fee NUMBER; r_cur VARCHAR2(3); r_mg NUMBER; r_cost NUMBER; r_lcu NUMBER; r_flag VARCHAR2(10); r_per VARCHAR2(7);
    v_bad NUMBER := 0;
  BEGIN
    sender_pkg.compare_providers(v_grace, 'RWAKEN', 300000, v_rc);
    LOOP
      FETCH v_rc INTO v_rank, v_qid, r_prov, r_ch, r_pi, r_pm, r_sp, r_fee, r_cur, r_mg, r_cost, r_lcu, r_flag, v_rec, r_per;
      EXIT WHEN v_rc%NOTFOUND;
      IF r_flag = 'HIGH_COST' AND v_rec = 'PRIMARY CHOICE' THEN v_bad := 1; END IF;
      IF v_rec = 'PRIMARY CHOICE' THEN
        DBMS_OUTPUT.PUT_LINE('        primary choice: ' || r_prov || ' at ' || r_cost || '%');
      END IF;
    END LOOP;
    CLOSE v_rc;
    IF v_bad = 0 THEN pass('no HIGH_COST provider recommended as primary'); ELSE fail('HIGH_COST was primary'); END IF;
  END;
  officer_pkg.override_fee(v_jean, v_quote, v_orig_fee, v_orig_margin);   -- put it back

  -- =================================================================
  title('AUTOMATIC ACTION  rate alert fires on a cheaper price');
  sender_pkg.set_rate_alert(v_grace, 'RWAKEN', 0.5, v_alert, v_msg);
  DBMS_OUTPUT.PUT_LINE('        ' || v_msg);
  officer_pkg.override_fee(v_jean, v_quote, 0, 0.2);      -- provider runs a promotion
  SELECT status INTO v_status FROM rate_alerts WHERE alert_id = v_alert;
  IF v_status = 'TRIGGERED' THEN pass('alert ' || v_alert || ' TRIGGERED and grace notified');
  ELSE fail('alert is ' || v_status); END IF;
  officer_pkg.override_fee(v_jean, v_quote, v_orig_fee, v_orig_margin);

  -- =================================================================
  title('AUTOMATIC ACTION  corridor suspension');
  officer_pkg.set_corridor_status(v_jean, 'RWAKEN', 'SUSPENDED');
  BEGIN
    sender_pkg.create_request(v_eric, 'RWAKEN', v_quote, 100000, v_req, v_status, v_msg);
    fail('request accepted on a suspended corridor');
  EXCEPTION WHEN err_pkg.e_corridor_closed THEN pass(SQLERRM);
  END;
  officer_pkg.set_corridor_status(v_jean, 'RWAKEN', 'ACTIVE');

  -- =================================================================
  title('RULE 6  Mandatory Audit and Rate History');
  SELECT COUNT(*) INTO v_n FROM audit_log;
  IF v_n > 0 THEN pass(v_n || ' history rows written (who, old value, new value, when)');
  ELSE fail('no history'); END IF;
  BEGIN
    DELETE FROM audit_log WHERE ROWNUM = 1;
    fail('history row deleted');
  EXCEPTION WHEN err_pkg.e_audit_immutable THEN pass(SQLERRM);
  END;

  -- =================================================================
  title('ROLES  actions not allowed for a role');
  BEGIN
    admin_pkg.set_rule(v_eric, 'DAILY_LIMIT_RWF', 99999999);
    fail('sender changed a limit');
  EXCEPTION WHEN err_pkg.e_not_allowed THEN pass(SQLERRM);
  END;
  BEGIN
    officer_pkg.review_request(v_admin, v_req_big, 'APPROVED', 'x');
    fail('admin reviewed a request');
  EXCEPTION WHEN err_pkg.e_not_allowed THEN pass(SQLERRM);
  END;

  sec_pkg.clear_user;
  COMMIT;
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '==== ' || v_pass || ' passed, ' || v_fail || ' failed ====');
END;
/

-- What happened, in the history and in the notifications
SELECT audit_id, changed_by_name, table_name, record_key, column_name, old_value, new_value,
       TO_CHAR(changed_at, 'HH24:MI:SS') AS at_time
  FROM audit_log ORDER BY audit_id DESC FETCH FIRST 20 ROWS ONLY;

SELECT u.username, n.category, n.message
  FROM notifications n JOIN app_users u ON u.user_id = n.user_id
 ORDER BY n.notification_id DESC FETCH FIRST 15 ROWS ONLY;
