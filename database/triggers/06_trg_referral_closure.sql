-- Rule 7 (friendly error before the CHECK constraint ck_ref_closure fires).
CREATE OR REPLACE TRIGGER trg_ref_closure
BEFORE INSERT OR UPDATE OF status, outcome, closing_date ON medical_referrals
FOR EACH ROW
BEGIN
  IF :NEW.status = 'CLOSED' AND (:NEW.outcome IS NULL OR :NEW.closing_date IS NULL) THEN
    RAISE_APPLICATION_ERROR(-20007, 'A referral cannot be closed without an outcome and a closing date.');
  END IF;
END;
/
