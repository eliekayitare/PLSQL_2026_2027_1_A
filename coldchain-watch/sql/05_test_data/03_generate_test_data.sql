-- =====================================================================
-- ColdChain Watch - Phase 5, Part B: generate ~90 realistic batches
-- Run as COLDCHAIN with F5, ONCE, after 02_reset_operational.sql.
-- If you need to run it again: run 02_reset_operational.sql first.
--
-- WHAT IT DOES
--   Creates 90 batches (30 milk, 30 fish, 30 tomatoes) harvested on random days of
--   2024-2025 in the morning. Each batch goes through the REAL procedures, so every
--   business rule and every trigger is used:
--      farm   : 3 hourly readings      (the farmer, in his district)
--      transit: 6 hourly readings      (the transporter: 3 h in the farm district, 3 h in Kigali)
--      market : 3 hourly readings      (the market agent, in Kigali)
--   If a batch becomes SPOILED on the way (Rule 5) it stops there and a market agent
--   closes it as SPOILED, exactly like in real life.
--
-- HOW THE TEMPERATURES ARE MADE (be ready to explain this!)
--   * The AMBIENT temperature is REAL: read from DISTRICT_WEATHER (Open-Meteo) for the
--     same district and the same hour as the reading.
--   * The batch temperature is a SIMULATED model on top of it:
--        temp = limit + stage margin + produce sensitivity x stage heat factor x (ambient - 18)
--               + handler habit + small random noise
--     so hot hours push temperatures up, trucks (transit) are the most exposed,
--     fish is the most sensitive, tomatoes the least, and some handlers are
--     better than others. The random numbers use a fixed seed, so the result is repeatable.
-- =====================================================================
SET SERVEROUTPUT ON

DECLARE
  c_batches  CONSTANT PLS_INTEGER := 90;

  TYPE t_num IS TABLE OF NUMBER       INDEX BY PLS_INTEGER;
  TYPE t_str IS TABLE OF VARCHAR2(30) INDEX BY PLS_INTEGER;
  TYPE t_lim IS TABLE OF NUMBER       INDEX BY VARCHAR2(20);

  v_off   t_num;      -- handler habit (degrees added to every reading of that handler)
  v_dist  t_str;      -- user id -> district name
  v_lim   t_lim;      -- produce name -> limit

  v_f1 NUMBER; v_f2 NUMBER;     -- farmers
  v_t1 NUMBER; v_t2 NUMBER;     -- transporters
  v_m1 NUMBER; v_m2 NUMBER;     -- market agents

  v_n       PLS_INTEGER;
  v_produce VARCHAR2(20);
  v_farmer  NUMBER;
  v_trans   NUMBER;
  v_market  NUMBER;
  v_fdist   VARCHAR2(30);
  v_d       VARCHAR2(30);
  v_h0      DATE;
  v_batch   NUMBER;

  FUNCTION get_user_id (p_name IN VARCHAR2) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT user_id INTO v FROM app_users WHERE username = p_name;
    RETURN v;
  END get_user_id;

  -- REAL ambient temperature for a district and an hour
  FUNCTION ambient (p_district IN VARCHAR2, p_time IN DATE) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT w.temp_c INTO v
    FROM   district_weather w JOIN districts d ON d.district_id = w.district_id
    WHERE  d.district_name = p_district AND w.obs_time = p_time;
    RETURN v;
  END ambient;

  -- SIMULATED batch temperature on top of the real ambient temperature
  FUNCTION model_temp (p_produce IN VARCHAR2, p_stage IN VARCHAR2,
                       p_ambient IN NUMBER, p_user IN NUMBER) RETURN NUMBER IS
    v_sens NUMBER := CASE p_produce WHEN 'FISH' THEN 1.3 WHEN 'TOMATOES' THEN 0.9 ELSE 1.0 END;
    v_marg NUMBER := CASE p_stage   WHEN 'FARM' THEN -2.0 WHEN 'TRANSIT' THEN -2.0 ELSE -1.7 END;
    v_heat NUMBER := CASE p_stage   WHEN 'FARM' THEN 0.06 WHEN 'TRANSIT' THEN 0.17 ELSE 0.09 END;
  BEGIN
    RETURN ROUND(v_lim(p_produce) + v_marg + v_sens * v_heat * (p_ambient - 18)
                 + v_off(p_user) + DBMS_RANDOM.NORMAL * 0.6, 1);
  END model_temp;

  FUNCTION batch_is_spoiled (p_batch IN NUMBER) RETURN BOOLEAN IS
    v CHAR(1);
  BEGIN
    SELECT is_spoiled INTO v FROM batches WHERE batch_id = p_batch;
    RETURN v = 'Y';
  END batch_is_spoiled;

  -- record ONE reading through the real procedure
  PROCEDURE reading (p_user IN NUMBER, p_batch IN NUMBER, p_produce IN VARCHAR2,
                     p_stage IN VARCHAR2, p_district IN VARCHAR2, p_time IN DATE) IS
  BEGIN
    pkg_reading.log_temperature(p_user, p_batch,
        model_temp(p_produce, p_stage, ambient(p_district, p_time), p_user),
        p_time, p_district);
  END reading;

BEGIN
  SELECT COUNT(*) INTO v_n FROM batches;
  IF v_n > 0 THEN
    RAISE_APPLICATION_ERROR(-20099, 'Batches already exist. Run 02_reset_operational.sql first.');
  END IF;

  DBMS_OUTPUT.DISABLE;                 -- the procedures print messages; keep them quiet here
  DBMS_RANDOM.SEED(2026);              -- fixed seed = same data every time

  v_f1 := get_user_id('farmer_jean');       v_f2 := get_user_id('farmer_marie');
  v_t1 := get_user_id('transporter_paul');  v_t2 := get_user_id('transporter_aline');
  v_m1 := get_user_id('market_eric');       v_m2 := get_user_id('market_grace');

  -- handler habits: negative = careful, positive = careless
  v_off(v_f1) := -0.2;  v_off(v_f2) := 0.5;
  v_off(v_t1) :=  0.0;  v_off(v_t2) := 0.7;
  v_off(v_m1) := -0.1;  v_off(v_m2) := 0.4;

  FOR r IN (SELECT u.user_id, d.district_name
            FROM   app_users u JOIN districts d ON d.district_id = u.district_id) LOOP
    v_dist(r.user_id) := r.district_name;
  END LOOP;
  FOR r IN (SELECT produce_name, max_temp_c FROM produce_types) LOOP
    v_lim(r.produce_name) := r.max_temp_c;
  END LOOP;

  FOR i IN 1 .. c_batches LOOP
    v_produce := CASE MOD(i, 3) WHEN 1 THEN 'MILK' WHEN 2 THEN 'FISH' ELSE 'TOMATOES' END;
    v_farmer  := CASE WHEN DBMS_RANDOM.VALUE < 0.5 THEN v_f1 ELSE v_f2 END;
    v_trans   := CASE WHEN DBMS_RANDOM.VALUE < 0.5 THEN v_t1 ELSE v_t2 END;
    v_market  := CASE WHEN DBMS_RANDOM.VALUE < 0.5 THEN v_m1 ELSE v_m2 END;
    v_fdist   := v_dist(v_farmer);

    -- harvest: a random day of 2024-2025, a whole hour between 05:00 and 12:00
    v_h0 := DATE '2024-01-01' + TRUNC(DBMS_RANDOM.VALUE(0, 725))
            + NUMTODSINTERVAL(TRUNC(DBMS_RANDOM.VALUE(5, 13)), 'HOUR');

    pkg_batch.register_batch(v_farmer, v_produce, ROUND(DBMS_RANDOM.VALUE(20, 500)), v_h0);
    SELECT MAX(batch_id) INTO v_batch FROM batches;

    -- FARM: 3 hourly readings by the farmer
    FOR k IN 0 .. 2 LOOP
      reading(v_farmer, v_batch, v_produce, 'FARM', v_fdist, v_h0 + NUMTODSINTERVAL(k, 'HOUR'));
      EXIT WHEN batch_is_spoiled(v_batch);
    END LOOP;

    -- TRANSIT: 6 hourly readings by the transporter
    IF NOT batch_is_spoiled(v_batch) THEN
      pkg_batch.handover(v_farmer, v_batch, v_trans);
      FOR k IN 0 .. 5 LOOP
        v_d := CASE WHEN k < 3 THEN v_fdist ELSE 'Kigali' END;
        reading(v_trans, v_batch, v_produce, 'TRANSIT', v_d, v_h0 + NUMTODSINTERVAL(3 + k, 'HOUR'));
        EXIT WHEN batch_is_spoiled(v_batch);
      END LOOP;
    END IF;

    -- MARKET: 3 hourly readings by the market agent
    IF NOT batch_is_spoiled(v_batch) THEN
      pkg_batch.handover(v_trans, v_batch, v_market);
      FOR k IN 0 .. 2 LOOP
        reading(v_market, v_batch, v_produce, 'MARKET', 'Kigali', v_h0 + NUMTODSINTERVAL(9 + k, 'HOUR'));
        EXIT WHEN batch_is_spoiled(v_batch);
      END LOOP;
    END IF;

    -- close: a flagged batch can only be closed as SPOILED (Rule 5)
    IF batch_is_spoiled(v_batch) THEN
      pkg_batch.close_batch(v_market, v_batch, 'SPOILED');
    ELSE
      pkg_batch.close_batch(v_market, v_batch, 'CLOSED');
    END IF;
  END LOOP;

  DBMS_OUTPUT.ENABLE(1000000);
  DBMS_OUTPUT.PUT_LINE('Generated ' || c_batches || ' batches.');
END;
/

-- ---------------- CHECKS ----------------
SELECT (SELECT COUNT(*) FROM batches)       AS batches,
       (SELECT COUNT(*) FROM temp_readings) AS readings,
       (SELECT COUNT(*) FROM alerts)        AS alerts,
       (SELECT COUNT(*) FROM batch_custody) AS custody_lines,
       (SELECT COUNT(*) FROM audit_log)     AS audit_lines
FROM dual;

SELECT p.produce_name, b.status, COUNT(*) AS batches
FROM   batches b JOIN produce_types p ON p.produce_id = b.produce_id
GROUP  BY p.produce_name, b.status
ORDER  BY p.produce_name, b.status;

SELECT u.username, c.total_readings, c.score_pct, c.needs_review
FROM   handler_compliance c JOIN app_users u ON u.user_id = c.user_id
ORDER  BY c.score_pct;
