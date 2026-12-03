-- =====================================================================
-- ColdChain Watch - Phase 4, Part B: compliance score trigger (Rule 7)
-- Run as COLDCHAIN with F5. Safe to run again (CREATE OR REPLACE).
--
-- Fires AFTER a reading is INSERTED (every reading, good or bad).
-- Score = readings within limit / all readings x 100.
-- Below 70 %  -> needs_review = 'Y' (flagged for the admin), and a LOW_COMPLIANCE
--                alert is created the moment the handler drops below 70 %.
-- Back to 70 % or more -> needs_review goes back to 'N'.
-- =====================================================================

CREATE OR REPLACE TRIGGER trg_reading_compliance
AFTER INSERT ON temp_readings
FOR EACH ROW
DECLARE
  v_ok        PLS_INTEGER := CASE WHEN :NEW.is_breach = 'N' THEN 1 ELSE 0 END;
  v_old_flag  handler_compliance.needs_review%TYPE;
  v_new_flag  handler_compliance.needs_review%TYPE;
  v_score     handler_compliance.score_pct%TYPE;
  v_username  app_users.username%TYPE;
BEGIN
  -- the handler's current flag (a handler should already have a row; create one if not)
  BEGIN
    SELECT needs_review INTO v_old_flag
    FROM   handler_compliance
    WHERE  user_id = :NEW.recorded_by
    FOR UPDATE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      INSERT INTO handler_compliance (user_id) VALUES (:NEW.recorded_by);
      v_old_flag := 'N';
  END;

  -- recalculate (in an UPDATE, the right-hand side still sees the OLD values, so we add this reading by hand)
  UPDATE handler_compliance
  SET    total_readings = total_readings + 1,
         ok_readings    = ok_readings + v_ok,
         score_pct      = ROUND((ok_readings + v_ok) / (total_readings + 1) * 100, 2),
         needs_review   = CASE WHEN ROUND((ok_readings + v_ok) / (total_readings + 1) * 100, 2) < 70
                               THEN 'Y' ELSE 'N' END
  WHERE  user_id = :NEW.recorded_by
  RETURNING needs_review, score_pct INTO v_new_flag, v_score;

  -- just dropped below 70 %? tell the admin with an alert
  IF v_old_flag = 'N' AND v_new_flag = 'Y' THEN
    SELECT username INTO v_username FROM app_users WHERE user_id = :NEW.recorded_by;
    INSERT INTO alerts (batch_id, reading_id, alert_type, message)
    VALUES (:NEW.batch_id, :NEW.reading_id, 'LOW_COMPLIANCE',
            'Handler ' || v_username || ' compliance dropped to ' ||
            RTRIM(TO_CHAR(v_score, 'FM990.99'), '.') || ' % (below 70 %). Flagged for admin review.');
  END IF;
END trg_reading_compliance;
/
