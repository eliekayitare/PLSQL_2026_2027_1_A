-- =====================================================================
-- ColdChain Watch - Phase 4, Part A: the two BREACH triggers
-- Run as COLDCHAIN with F5. Safe to run again (CREATE OR REPLACE).
--
-- Both fire AFTER a row is INSERTED into TEMP_READINGS, only when that
-- reading is above the limit (is_breach = 'Y').
--
--  trg_reading_alert  (Rule 2)  creates a SPOILAGE_RISK alert
--  trg_reading_spoil  (Rule 5)  adds 1 hour above limit to the batch (readings are hourly)
--                               and flags the batch SPOILED when
--                                 - total hours above limit is MORE than 3, or
--                                 - this single reading is MORE than 5 C above the limit
--                               A SPOILED alert is created at that moment.
-- =====================================================================

CREATE OR REPLACE TRIGGER trg_reading_alert
AFTER INSERT ON temp_readings
FOR EACH ROW
WHEN (NEW.is_breach = 'Y')
BEGIN
  INSERT INTO alerts (batch_id, reading_id, alert_type, message)
  VALUES (:NEW.batch_id, :NEW.reading_id, 'SPOILAGE_RISK',
          'Temperature ' || RTRIM(TO_CHAR(:NEW.temp_c, 'FM990.99'), '.') ||
          ' C is above the limit of ' || RTRIM(TO_CHAR(:NEW.limit_c, 'FM990.9'), '.') ||
          ' C (+' || RTRIM(TO_CHAR(:NEW.excess_c, 'FM990.99'), '.') ||
          ' C) at stage ' || :NEW.stage || '.');
END trg_reading_alert;
/

CREATE OR REPLACE TRIGGER trg_reading_spoil
AFTER INSERT ON temp_readings
FOR EACH ROW
WHEN (NEW.is_breach = 'Y')
DECLARE
  v_hours    batches.hours_above_limit%TYPE;
  v_spoiled  batches.is_spoiled%TYPE;
  v_reason   VARCHAR2(120);
BEGIN
  -- one more hour above the limit
  UPDATE batches
  SET    hours_above_limit = hours_above_limit + 1
  WHERE  batch_id = :NEW.batch_id
  RETURNING hours_above_limit, is_spoiled INTO v_hours, v_spoiled;

  -- Rule 5: flag it (only once)
  IF v_spoiled = 'N' AND (v_hours > 3 OR :NEW.excess_c > 5) THEN
    IF :NEW.excess_c > 5 THEN
      v_reason := 'a single reading was more than 5 C above the limit';
    ELSE
      v_reason := 'more than 3 hours above the limit in total';
    END IF;

    UPDATE batches SET is_spoiled = 'Y' WHERE batch_id = :NEW.batch_id;

    INSERT INTO alerts (batch_id, reading_id, alert_type, message)
    VALUES (:NEW.batch_id, :NEW.reading_id, 'SPOILED',
            'Batch ' || :NEW.batch_id || ' flagged SPOILED: ' || v_reason || '.');
  END IF;
END trg_reading_spoil;
/
