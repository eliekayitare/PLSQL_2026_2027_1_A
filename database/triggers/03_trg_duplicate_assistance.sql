-- TRIGGER 2: DUPLICATE ASSISTANCE (Rule 5). BEFORE INSERT, row-level on ASSISTANCE_DISTRIBUTIONS.
-- Normal rows: blocked (ORA-20005) if a committed non-exception row exists for the same
-- beneficiary + category + programme + period. Exception rows: need DUPLICATE_EXCEPTION permission + reason.
-- Same-transaction duplicates are caught by unique index uq_dist_no_duplicate (-> ORA-20005 via pkg_assist).
CREATE OR REPLACE TRIGGER trg_dist_duplicate
BEFORE INSERT ON assistance_distributions
FOR EACH ROW
BEGIN
  IF :NEW.is_exception = 'Y' THEN
    pkg_security.require_permission('DUPLICATE_EXCEPTION');
    IF :NEW.exception_reason IS NULL OR LENGTH(TRIM(:NEW.exception_reason)) < 10 THEN
      RAISE_APPLICATION_ERROR(-20005, 'A duplicate-assistance exception requires a documented reason (min. 10 characters).');
    END IF;
  ELSIF pkg_assist.is_duplicate_committed(:NEW.beneficiary_id, :NEW.category_id, :NEW.programme_id, :NEW.period_code) = 1 THEN
    RAISE_APPLICATION_ERROR(-20005, 'Duplicate assistance blocked: same beneficiary, assistance type, programme and period. ' ||
                                    'Record an authorised exception with a reason if justified.');
  END IF;
END;
/
