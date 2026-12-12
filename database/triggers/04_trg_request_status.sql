-- TRIGGER 3: REQUEST STATUS. AFTER INSERT, row-level on ASSISTANCE_DISTRIBUTIONS.
-- Marks the linked request ADDRESSED when assistance is recorded.
CREATE OR REPLACE TRIGGER trg_dist_update_request
AFTER INSERT ON assistance_distributions
FOR EACH ROW
WHEN (NEW.request_id IS NOT NULL)
BEGIN
  UPDATE assistance_requests
     SET status = 'ADDRESSED', addressed_date = NVL(addressed_date, SYSDATE)
   WHERE request_id = :NEW.request_id AND status IN ('PENDING','IN_PROGRESS');
END;
/
