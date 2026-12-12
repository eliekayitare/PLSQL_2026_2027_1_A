-- TRIGGER 4: UNMET-NEEDS ALERT. AFTER INSERT, statement-level on ASSISTANCE_REQUESTS.
-- Creates one unread alert per region whose unmet requests exceed SYSTEM_SETTINGS.UNMET_THRESHOLD.
CREATE OR REPLACE TRIGGER trg_req_unmet_alert
AFTER INSERT ON assistance_requests
BEGIN
  pkg_assist.refresh_unmet_alerts;
END;
/
