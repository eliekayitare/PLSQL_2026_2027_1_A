-- =====================================================================
-- ColdChain Watch - Phase 3, Part C: pkg_reading  (record temperatures)
-- Run as COLDCHAIN with F5. Safe to run again (CREATE OR REPLACE).
--
-- Business rules handled here
--   Rule 1  active user with an allowed role              (pkg_security)
--   Rule 2  every reading is checked against the produce limit
--   Rule 4  only the CURRENT CUSTODIAN of the batch may record a reading
-- What happens AFTER a breach (alert, hours above limit, spoiled flag,
-- compliance score, history) is done by TRIGGERS in Phase 4.
--
-- Error codes
--   -20030 batch not found            -20031 you are not the current custodian
--   -20032 batch is already closed    -20033 unknown district
--   -20035 reading time in the future -20036 reading time before harvest
--   -20038 temperature missing or outside -30..60 C
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_reading AS
  -- p_reading_time: empty = now.   p_district_name: empty = farm/market district.
  -- A transporter normally gives the district where the truck is.
  PROCEDURE log_temperature (p_user_id        IN NUMBER,
                             p_batch_id       IN NUMBER,
                             p_temp_c         IN NUMBER,
                             p_reading_time   IN DATE     DEFAULT SYSDATE,
                             p_district_name  IN VARCHAR2 DEFAULT NULL);
END pkg_reading;
/

CREATE OR REPLACE PACKAGE BODY pkg_reading AS

  PROCEDURE log_temperature (p_user_id        IN NUMBER,
                             p_batch_id       IN NUMBER,
                             p_temp_c         IN NUMBER,
                             p_reading_time   IN DATE     DEFAULT SYSDATE,
                             p_district_name  IN VARCHAR2 DEFAULT NULL) IS
    v_status        batches.status%TYPE;
    v_custodian     batches.current_custodian_id%TYPE;
    v_produce       batches.produce_id%TYPE;
    v_origin        batches.origin_district_id%TYPE;
    v_harvest       batches.harvested_at%TYPE;
    v_limit         produce_types.max_temp_c%TYPE;
    v_user_district app_users.district_id%TYPE;
    v_district      districts.district_id%TYPE;
    v_stage         VARCHAR2(10);
    v_excess        NUMBER;
    v_breach        CHAR(1);
    v_reading_id    temp_readings.reading_id%TYPE;
  BEGIN
    -- Rule 1: active user, any handler role (farmer, transporter or market agent)
    pkg_security.check_access(p_user_id, 'FARMER,TRANSPORTER,MARKET_AGENT');

    BEGIN
      SELECT status, current_custodian_id, produce_id, origin_district_id, harvested_at
      INTO   v_status, v_custodian, v_produce, v_origin, v_harvest
      FROM   batches
      WHERE  batch_id = p_batch_id;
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

    IF p_temp_c IS NULL OR p_temp_c < -30 OR p_temp_c > 60 THEN
      RAISE_APPLICATION_ERROR(-20038, 'Temperature must be a number between -30 and 60 C.');
    END IF;

    IF p_reading_time IS NULL OR p_reading_time > SYSDATE THEN
      RAISE_APPLICATION_ERROR(-20035, 'Reading time cannot be in the future.');
    END IF;
    IF p_reading_time < v_harvest THEN
      RAISE_APPLICATION_ERROR(-20036, 'Reading time cannot be before the harvest date.');
    END IF;

    -- the stage comes from where the batch is now
    v_stage := CASE v_status
                 WHEN 'AT_FARM'    THEN 'FARM'
                 WHEN 'IN_TRANSIT' THEN 'TRANSIT'
                 ELSE                   'MARKET'
               END;

    -- which district was the reading taken in?
    SELECT district_id INTO v_user_district FROM app_users WHERE user_id = p_user_id;
    IF p_district_name IS NOT NULL THEN
      BEGIN
        SELECT district_id INTO v_district
        FROM   districts
        WHERE  UPPER(district_name) = UPPER(TRIM(p_district_name));
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          RAISE_APPLICATION_ERROR(-20033, 'Unknown district "' || p_district_name || '".');
      END;
    ELSIF v_stage = 'FARM' THEN
      v_district := v_origin;
    ELSE
      v_district := NVL(v_user_district, v_origin);
    END IF;

    -- Rule 2: compare with the limit of this produce
    SELECT max_temp_c INTO v_limit FROM produce_types WHERE produce_id = v_produce;
    IF p_temp_c > v_limit THEN
      v_breach := 'Y';
      v_excess := p_temp_c - v_limit;
    ELSE
      v_breach := 'N';
      v_excess := 0;
    END IF;

    INSERT INTO temp_readings (batch_id, recorded_by, district_id, stage, reading_time,
                               temp_c, limit_c, excess_c, is_breach)
    VALUES (p_batch_id, p_user_id, v_district, v_stage, p_reading_time,
            p_temp_c, v_limit, v_excess, v_breach)
    RETURNING reading_id INTO v_reading_id;

    COMMIT;

    IF v_breach = 'Y' THEN
      DBMS_OUTPUT.PUT_LINE('Reading ' || v_reading_id || ' saved: ' || p_temp_c || ' C is ABOVE the limit of '
                           || v_limit || ' C (+' || v_excess || ' C). Stage ' || v_stage || '.');
    ELSE
      DBMS_OUTPUT.PUT_LINE('Reading ' || v_reading_id || ' saved: ' || p_temp_c || ' C is within the limit of '
                           || v_limit || ' C. Stage ' || v_stage || '.');
    END IF;
  END log_temperature;

END pkg_reading;
/
