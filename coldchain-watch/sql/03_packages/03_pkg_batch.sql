-- =====================================================================
-- ColdChain Watch - Phase 3: pkg_batch  (batch lifecycle)
-- Run as COLDCHAIN with F5. Safe to run again (CREATE OR REPLACE).
-- Parts so far:  B = register_batch     D = handover     E = close_batch
--
-- Business rules handled here
--   Rule 1  active user + allowed role                         (pkg_security)
--   Rule 3  sequential custody: AT_FARM -> IN_TRANSIT -> AT_MARKET (no skipping)
--   Rule 4  only the CURRENT CUSTODIAN may hand the batch over
--   Rule 5  a batch flagged SPOILED can no longer be handed over or cleared at the
--           market; only a MARKET_AGENT can close it, and only as SPOILED
--
-- Error codes
--   -20020 unknown produce type        -20021 quantity must be > 0
--   -20022 harvest date in the future  -20023 user has no district
--   -20030 batch not found             -20031 you are not the current custodian
--   -20032 batch already closed        -20041 batch is flagged SPOILED (handover blocked)
--   -20042 batch is at the market      -20043 stage skipped
--   -20044 wrong role for next stage   -20045 receiving user does not exist
--   -20046 receiving user is inactive
--   -20050 outcome must be CLOSED or SPOILED
--   -20051 batch is flagged SPOILED: it cannot be cleared, only closed as SPOILED
--   -20052 batch is not flagged SPOILED: it cannot be closed as SPOILED
--   -20053 batch has not reached the market yet
-- (-20001 / -20002 / -20003 come from pkg_security)
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_batch AS
  -- A FARMER registers a newly harvested batch. It starts AT_FARM, held by that farmer.
  PROCEDURE register_batch (p_user_id       IN NUMBER,
                            p_produce_name  IN VARCHAR2,      -- MILK, FISH or TOMATOES
                            p_quantity_kg   IN NUMBER,
                            p_harvested_at  IN DATE DEFAULT SYSDATE);

  -- The current custodian hands the batch to the next person in the chain:
  --   farmer      -> transporter   (AT_FARM    -> IN_TRANSIT)
  --   transporter -> market agent  (IN_TRANSIT -> AT_MARKET)
  PROCEDURE handover (p_user_id     IN NUMBER,
                      p_batch_id    IN NUMBER,
                      p_to_user_id  IN NUMBER);

  -- A MARKET_AGENT closes a batch.
  --   p_outcome = 'CLOSED'  : normal clearance. The batch must be AT_MARKET and held by this agent.
  --   p_outcome = 'SPOILED' : only for batches flagged spoiled (Rule 5). Any active market agent may
  --                           close them, wherever the batch is (a flagged batch can never be handed over).
  PROCEDURE close_batch (p_user_id   IN NUMBER,
                         p_batch_id  IN NUMBER,
                         p_outcome   IN VARCHAR2);
END pkg_batch;
/

CREATE OR REPLACE PACKAGE BODY pkg_batch AS

  -- ------------------------------------------------------------------
  -- Part B: register a batch
  -- ------------------------------------------------------------------
  PROCEDURE register_batch (p_user_id       IN NUMBER,
                            p_produce_name  IN VARCHAR2,
                            p_quantity_kg   IN NUMBER,
                            p_harvested_at  IN DATE DEFAULT SYSDATE) IS
    v_produce_id  produce_types.produce_id%TYPE;
    v_district    app_users.district_id%TYPE;
    v_batch_id    batches.batch_id%TYPE;
  BEGIN
    -- Rule 1: active user with the FARMER role
    pkg_security.check_access(p_user_id, 'FARMER');

    SELECT district_id INTO v_district FROM app_users WHERE user_id = p_user_id;
    IF v_district IS NULL THEN
      RAISE_APPLICATION_ERROR(-20023, 'Your account has no district. Contact the admin.');
    END IF;

    BEGIN
      SELECT produce_id INTO v_produce_id
      FROM   produce_types
      WHERE  produce_name = UPPER(TRIM(p_produce_name));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20020, 'Unknown produce type "' || p_produce_name || '". Use MILK, FISH or TOMATOES.');
    END;

    IF p_quantity_kg IS NULL OR p_quantity_kg <= 0 THEN
      RAISE_APPLICATION_ERROR(-20021, 'Quantity must be greater than 0.');
    END IF;

    IF p_harvested_at IS NULL OR p_harvested_at > SYSDATE THEN
      RAISE_APPLICATION_ERROR(-20022, 'Harvest date cannot be in the future.');
    END IF;

    -- the batch starts AT_FARM and the farmer is the first custodian
    INSERT INTO batches (produce_id, farmer_id, origin_district_id, quantity_kg,
                         harvested_at, status, current_custodian_id)
    VALUES (v_produce_id, p_user_id, v_district, p_quantity_kg,
            p_harvested_at, 'AT_FARM', p_user_id)
    RETURNING batch_id INTO v_batch_id;

    -- first line of the custody history (nobody before the farmer)
    INSERT INTO batch_custody (batch_id, from_user_id, to_user_id, from_status, to_status)
    VALUES (v_batch_id, NULL, p_user_id, NULL, 'AT_FARM');

    COMMIT;
    -- milk is measured in liters, fish and tomatoes in kg (the column is still called quantity_kg)
    DBMS_OUTPUT.PUT_LINE('Batch ' || v_batch_id || ' registered: ' || p_quantity_kg
                         || CASE WHEN UPPER(TRIM(p_produce_name)) = 'MILK' THEN ' liters of ' ELSE ' kg of ' END
                         || UPPER(TRIM(p_produce_name)) || '. Status AT_FARM.');
  END register_batch;

  -- ------------------------------------------------------------------
  -- Part D: hand a batch over to the next stage
  -- ------------------------------------------------------------------
  PROCEDURE handover (p_user_id     IN NUMBER,
                      p_batch_id    IN NUMBER,
                      p_to_user_id  IN NUMBER) IS
    v_status       batches.status%TYPE;
    v_custodian    batches.current_custodian_id%TYPE;
    v_spoiled      batches.is_spoiled%TYPE;
    v_to_active    app_users.is_active%TYPE;
    v_to_role      roles.role_name%TYPE;
    v_to_name      app_users.username%TYPE;
    v_expected     roles.role_name%TYPE;
    v_new_status   batches.status%TYPE;
  BEGIN
    -- Rule 1: active user; only a farmer or a transporter can hand a batch over
    pkg_security.check_access(p_user_id, 'FARMER,TRANSPORTER');

    -- lock the batch row so two people cannot hand it over at the same time
    BEGIN
      SELECT status, current_custodian_id, is_spoiled
      INTO   v_status, v_custodian, v_spoiled
      FROM   batches
      WHERE  batch_id = p_batch_id
      FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20030, 'Batch ' || p_batch_id || ' does not exist.');
    END;

    -- Rule 4: only the current custodian
    IF v_custodian <> p_user_id THEN
      RAISE_APPLICATION_ERROR(-20031, 'You are not the current custodian of batch ' || p_batch_id || '.');
    END IF;

    IF v_status IN ('CLOSED', 'SPOILED') THEN
      RAISE_APPLICATION_ERROR(-20032, 'Batch ' || p_batch_id || ' is already closed.');
    END IF;

    -- Rule 5: spoiled batches are locked
    IF v_spoiled = 'Y' THEN
      RAISE_APPLICATION_ERROR(-20041, 'Batch ' || p_batch_id ||
        ' is flagged SPOILED. Handover is blocked; a market agent must close it as spoiled.');
    END IF;

    IF v_status = 'AT_MARKET' THEN
      RAISE_APPLICATION_ERROR(-20042, 'Batch ' || p_batch_id ||
        ' is already at the market. It can only be closed, not handed over.');
    END IF;

    -- who must receive it next?
    IF v_status = 'AT_FARM' THEN
      v_expected   := 'TRANSPORTER';
      v_new_status := 'IN_TRANSIT';
    ELSE                                   -- IN_TRANSIT
      v_expected   := 'MARKET_AGENT';
      v_new_status := 'AT_MARKET';
    END IF;

    -- the receiving user: must exist, be active, and have the right role
    BEGIN
      SELECT u.is_active, r.role_name, u.username
      INTO   v_to_active, v_to_role, v_to_name
      FROM   app_users u JOIN roles r ON r.role_id = u.role_id
      WHERE  u.user_id = p_to_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20045, 'Receiving user ' || p_to_user_id || ' does not exist.');
    END;

    IF v_to_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20046, 'The receiving user ' || v_to_name || ' has an inactive account.');
    END IF;

    -- Rule 3: no skipping stages
    IF v_status = 'AT_FARM' AND v_to_role = 'MARKET_AGENT' THEN
      RAISE_APPLICATION_ERROR(-20043,
        'Stage skipped: a batch AT_FARM must go to a TRANSPORTER first (IN_TRANSIT), not directly to the market.');
    END IF;
    IF v_to_role <> v_expected THEN
      RAISE_APPLICATION_ERROR(-20044,
        'Wrong receiver: a batch ' || v_status || ' must be handed to a ' || v_expected ||
        ', but ' || v_to_name || ' is a ' || v_to_role || '.');
    END IF;

    -- do the handover and write the custody history
    UPDATE batches
    SET    status = v_new_status, current_custodian_id = p_to_user_id
    WHERE  batch_id = p_batch_id;

    INSERT INTO batch_custody (batch_id, from_user_id, to_user_id, from_status, to_status)
    VALUES (p_batch_id, p_user_id, p_to_user_id, v_status, v_new_status);

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Batch ' || p_batch_id || ' handed over: ' || v_status || ' -> ' || v_new_status ||
                         '. New custodian: ' || v_to_name || '.');
  END handover;

  -- ------------------------------------------------------------------
  -- Part E: close a batch (normal clearance or spoiled write-off)
  -- ------------------------------------------------------------------
  PROCEDURE close_batch (p_user_id   IN NUMBER,
                         p_batch_id  IN NUMBER,
                         p_outcome   IN VARCHAR2) IS
    v_outcome     VARCHAR2(10) := UPPER(TRIM(p_outcome));
    v_status      batches.status%TYPE;
    v_custodian   batches.current_custodian_id%TYPE;
    v_spoiled     batches.is_spoiled%TYPE;
  BEGIN
    -- Rule 1: active user, MARKET_AGENT only
    pkg_security.check_access(p_user_id, 'MARKET_AGENT');

    IF v_outcome IS NULL OR v_outcome NOT IN ('CLOSED', 'SPOILED') THEN
      RAISE_APPLICATION_ERROR(-20050, 'Outcome must be CLOSED or SPOILED.');
    END IF;

    BEGIN
      SELECT status, current_custodian_id, is_spoiled
      INTO   v_status, v_custodian, v_spoiled
      FROM   batches
      WHERE  batch_id = p_batch_id
      FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20030, 'Batch ' || p_batch_id || ' does not exist.');
    END;

    IF v_status IN ('CLOSED', 'SPOILED') THEN
      RAISE_APPLICATION_ERROR(-20032, 'Batch ' || p_batch_id || ' is already closed.');
    END IF;

    IF v_outcome = 'CLOSED' THEN
      -- Rule 5: a spoiled batch can never be cleared
      IF v_spoiled = 'Y' THEN
        RAISE_APPLICATION_ERROR(-20051, 'Batch ' || p_batch_id ||
          ' is flagged SPOILED. Market clearance is blocked; close it as SPOILED.');
      END IF;
      IF v_status <> 'AT_MARKET' THEN
        RAISE_APPLICATION_ERROR(-20053, 'Batch ' || p_batch_id || ' has not reached the market yet (status ' || v_status || ').');
      END IF;
      -- Rule 4: only the market agent who holds it
      IF v_custodian <> p_user_id THEN
        RAISE_APPLICATION_ERROR(-20031, 'You are not the current custodian of batch ' || p_batch_id || '.');
      END IF;
    ELSE
      -- outcome SPOILED: allowed only when the batch really is flagged spoiled
      IF v_spoiled <> 'Y' THEN
        RAISE_APPLICATION_ERROR(-20052, 'Batch ' || p_batch_id ||
          ' is not flagged SPOILED, so it cannot be closed as SPOILED.');
      END IF;
    END IF;

    UPDATE batches
    SET    status = v_outcome, current_custodian_id = p_user_id
    WHERE  batch_id = p_batch_id;

    INSERT INTO batch_custody (batch_id, from_user_id, to_user_id, from_status, to_status)
    VALUES (p_batch_id, v_custodian, p_user_id, v_status, v_outcome);

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Batch ' || p_batch_id || ' closed: ' || v_status || ' -> ' || v_outcome || '.');
  END close_batch;

END pkg_batch;
/
