-- ===========================================================
-- 05_price_rules.sql 
-- Business rules for entering prices, outlier review and corrections.
-- RULES ENFORCED HERE
--  R1  Only active users act (pkg_security)
--  R2  A Market Officer can only enter/correct prices for assigned markets
--  R3  Price > 0, not in the future, valid unit and price type
--  R4  Duplicate (market, commodity, unit, date, price type) is rejected
--  R5  Price > factor x median or < median / factor  -> saved as PENDING_REVIEW
--      (only an Analyst or Admin can approve or reject it)
--  R6  A correction needs a written reason (5+ characters) and is approved
--      by an Analyst or Admin who is NOT the person who asked for it
-- ===========================================================

CREATE OR REPLACE PACKAGE pkg_price AS
  -- Set to TRUE only inside this package while an approved change is applied.
  -- A trigger (next file) blocks every other direct change to price_rwf.
  g_internal_update BOOLEAN := FALSE;

  PROCEDURE enter_price (p_actor IN VARCHAR2, p_market_id IN NUMBER, p_commodity_id IN NUMBER,
                         p_unit_code IN VARCHAR2, p_price_date IN DATE, p_price_rwf IN NUMBER,
                         p_price_type IN VARCHAR2 DEFAULT 'Retail',
                         p_price_id OUT NUMBER, p_review_status OUT VARCHAR2);

  PROCEDURE review_flagged_price (p_actor IN VARCHAR2, p_price_id IN NUMBER,
                                  p_decision IN VARCHAR2,      -- APPROVE or REJECT
                                  p_note IN VARCHAR2);

  PROCEDURE request_correction (p_actor IN VARCHAR2, p_price_id IN NUMBER,
                                p_new_price IN NUMBER, p_reason IN VARCHAR2,
                                p_correction_id OUT NUMBER);

  PROCEDURE decide_correction (p_actor IN VARCHAR2, p_correction_id IN NUMBER,
                               p_decision IN VARCHAR2);        -- APPROVED or REJECTED
END pkg_price;
/

CREATE OR REPLACE PACKAGE BODY pkg_price AS

  FUNCTION unit_factor (p_unit_id IN NUMBER) RETURN NUMBER IS
    l_f NUMBER;
  BEGIN
    SELECT to_base_factor INTO l_f FROM unit_of_measure WHERE unit_id = p_unit_id;
    RETURN l_f;
  END unit_factor;

  ---------------------------------------------------------------
  PROCEDURE enter_price (p_actor IN VARCHAR2, p_market_id IN NUMBER, p_commodity_id IN NUMBER,
                         p_unit_code IN VARCHAR2, p_price_date IN DATE, p_price_rwf IN NUMBER,
                         p_price_type IN VARCHAR2 DEFAULT 'Retail',
                         p_price_id OUT NUMBER, p_review_status OUT VARCHAR2) IS
    l_user    app_user%ROWTYPE;
    l_unit_id NUMBER;
    l_n       NUMBER;
    l_median  NUMBER;
    l_factor  NUMBER;
    l_type    VARCHAR2(10) := INITCAP(TRIM(p_price_type));
  BEGIN
    -- R1 + role, R2
    l_user := pkg_security.require_role(p_actor, 'MARKET_OFFICER', 'enter prices');
    pkg_security.require_market_access(l_user.user_id, p_market_id);

    -- R3 validation
    IF p_price_rwf IS NULL OR p_price_rwf <= 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value, 'Price must be greater than 0.');
    END IF;
    IF p_price_date IS NULL THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value, 'Price date is required.');
    END IF;
    IF TRUNC(p_price_date) > TRUNC(SYSDATE) THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_future_date, 'Price date cannot be in the future.');
    END IF;
    IF l_type NOT IN ('Retail', 'Wholesale') THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value, 'Price type must be Retail or Wholesale.');
    END IF;

    SELECT COUNT(*) INTO l_n FROM commodity WHERE commodity_id = p_commodity_id;
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'Commodity ' || p_commodity_id || ' does not exist.');
    END IF;
    BEGIN
      SELECT unit_id INTO l_unit_id FROM unit_of_measure WHERE unit_code = TRIM(p_unit_code);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref,
          'Unknown unit "' || p_unit_code || '". Valid units: KG, L, Unit, Sack.');
    END;

    -- R4 duplicate
    SELECT COUNT(*) INTO l_n FROM price_record
    WHERE  market_id = p_market_id AND commodity_id = p_commodity_id AND unit_id = l_unit_id
    AND    price_date = TRUNC(p_price_date) AND price_type = l_type;
    IF l_n > 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_duplicate,
        'A price already exists for this market, commodity, unit, date and price type.');
    END IF;

    -- R5 outlier check against the median for this commodity and unit
    SELECT setting_value INTO l_factor FROM system_setting WHERE setting_key = 'OUTLIER_FACTOR';
    SELECT MEDIAN(price_rwf) INTO l_median FROM price_record
    WHERE  commodity_id = p_commodity_id AND unit_id = l_unit_id;

    p_review_status := 'VALID';
    IF l_median IS NOT NULL AND
       (p_price_rwf > l_factor * l_median OR p_price_rwf < l_median / l_factor) THEN
      p_review_status := 'PENDING_REVIEW';
    END IF;

    INSERT INTO price_record (market_id, commodity_id, unit_id, price_date, price_type, price_flag,
                              price_rwf, review_status, entered_by)
    VALUES (p_market_id, p_commodity_id, l_unit_id, TRUNC(p_price_date), l_type, 'actual',
            p_price_rwf, p_review_status, l_user.user_id)
    RETURNING price_id INTO p_price_id;
    COMMIT;
  END enter_price;

  ---------------------------------------------------------------
  PROCEDURE review_flagged_price (p_actor IN VARCHAR2, p_price_id IN NUMBER,
                                  p_decision IN VARCHAR2, p_note IN VARCHAR2) IS
    l_user   app_user%ROWTYPE;
    l_status VARCHAR2(15);
    l_new    VARCHAR2(15);
    l_dec    VARCHAR2(10) := UPPER(TRIM(p_decision));
  BEGIN
    l_user := pkg_security.require_role(p_actor, 'ANALYST,ADMIN', 'review flagged prices');
    IF l_dec NOT IN ('APPROVE', 'REJECT') THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value, 'Decision must be APPROVE or REJECT.');
    END IF;
    IF p_note IS NULL OR LENGTH(TRIM(p_note)) < 5 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_reason_required, 'A written note (5+ characters) is required.');
    END IF;
    BEGIN
      SELECT review_status INTO l_status FROM price_record WHERE price_id = p_price_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'Price ' || p_price_id || ' does not exist.');
    END;
    IF l_status <> 'PENDING_REVIEW' THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_state,
        'Price ' || p_price_id || ' is not waiting for review (status: ' || l_status || ').');
    END IF;
    l_new := CASE l_dec WHEN 'APPROVE' THEN 'VALID' ELSE 'REJECTED' END;
    UPDATE price_record SET review_status = l_new WHERE price_id = p_price_id;
    pkg_security.log_action('PRICE_RECORD', TO_CHAR(p_price_id), 'DECISION',
                            'status=' || l_status, 'status=' || l_new || '; note=' || p_note);
    COMMIT;
  END review_flagged_price;

  ---------------------------------------------------------------
  PROCEDURE request_correction (p_actor IN VARCHAR2, p_price_id IN NUMBER,
                                p_new_price IN NUMBER, p_reason IN VARCHAR2,
                                p_correction_id OUT NUMBER) IS
    l_user app_user%ROWTYPE;
    l_p    price_record%ROWTYPE;
    l_n    NUMBER;
  BEGIN
    l_user := pkg_security.require_role(p_actor, 'MARKET_OFFICER', 'request price corrections');
    BEGIN
      SELECT * INTO l_p FROM price_record WHERE price_id = p_price_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'Price ' || p_price_id || ' does not exist.');
    END;
    pkg_security.require_market_access(l_user.user_id, l_p.market_id);

    IF p_reason IS NULL OR LENGTH(TRIM(p_reason)) < 5 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_reason_required,
        'A written reason (5+ characters) is required for every correction.');
    END IF;
    IF p_new_price IS NULL OR p_new_price <= 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value, 'New price must be greater than 0.');
    END IF;
    IF p_new_price = l_p.price_rwf THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value, 'New price is the same as the current price.');
    END IF;
    SELECT COUNT(*) INTO l_n FROM price_correction WHERE price_id = p_price_id AND decision = 'PENDING';
    IF l_n > 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_state, 'This price already has a pending correction.');
    END IF;

    INSERT INTO price_correction (price_id, old_price_rwf, new_price_rwf, reason, requested_by)
    VALUES (p_price_id, l_p.price_rwf, p_new_price, TRIM(p_reason), l_user.user_id)
    RETURNING correction_id INTO p_correction_id;
    pkg_security.log_action('PRICE_CORRECTION', TO_CHAR(p_correction_id), 'INSERT',
                            'price=' || l_p.price_rwf, 'price=' || p_new_price || '; reason=' || TRIM(p_reason));
    COMMIT;
  END request_correction;

  ---------------------------------------------------------------
  PROCEDURE decide_correction (p_actor IN VARCHAR2, p_correction_id IN NUMBER,
                               p_decision IN VARCHAR2) IS
    l_user app_user%ROWTYPE;
    l_c    price_correction%ROWTYPE;
    l_dec  VARCHAR2(10) := UPPER(TRIM(p_decision));
    l_unit NUMBER;
    l_norm NUMBER;
  BEGIN
    l_user := pkg_security.require_role(p_actor, 'ANALYST,ADMIN', 'approve or reject corrections');
    IF l_dec NOT IN ('APPROVED', 'REJECTED') THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_value, 'Decision must be APPROVED or REJECTED.');
    END IF;
    BEGIN
      SELECT * INTO l_c FROM price_correction WHERE correction_id = p_correction_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_ref, 'Correction ' || p_correction_id || ' does not exist.');
    END;
    IF l_c.decision <> 'PENDING' THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_invalid_state,
        'Correction ' || p_correction_id || ' was already decided (' || l_c.decision || ').');
    END IF;
    IF l_c.requested_by = l_user.user_id THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_self_approval, 'You cannot decide a correction you requested.');
    END IF;

    UPDATE price_correction
    SET    decision = l_dec, decided_by = l_user.user_id, decided_at = SYSTIMESTAMP
    WHERE  correction_id = p_correction_id;

    IF l_dec = 'APPROVED' THEN
      SELECT unit_id INTO l_unit FROM price_record WHERE price_id = l_c.price_id;
      l_norm := l_c.new_price_rwf * unit_factor(l_unit);
      g_internal_update := TRUE;
      BEGIN
        UPDATE price_record
        SET    price_rwf = l_c.new_price_rwf,
               norm_price_rwf = l_norm,
               review_status = 'VALID'
        WHERE  price_id = l_c.price_id;
      EXCEPTION
        WHEN OTHERS THEN g_internal_update := FALSE; RAISE;
      END;
      g_internal_update := FALSE;
    END IF;

    pkg_security.log_action('PRICE_CORRECTION', TO_CHAR(p_correction_id), 'DECISION',
                            'decision=PENDING', 'decision=' || l_dec || '; price ' || l_c.price_id ||
                            ': ' || l_c.old_price_rwf || ' -> ' || l_c.new_price_rwf);
    COMMIT;
  END decide_correction;

END pkg_price;
/

SHOW ERRORS