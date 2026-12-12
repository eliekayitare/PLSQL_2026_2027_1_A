-- Database-level access guards (Rules 1, 2): enforce roles even if the UI is bypassed.
-- Medical Officers cannot touch social-assistance tables; Social Workers cannot touch medical tables.
CREATE OR REPLACE TRIGGER trg_guard_health_needs
BEFORE INSERT OR UPDATE OR DELETE ON health_needs
BEGIN
  pkg_security.require_permission('HEALTH_WRITE');
END;
/
CREATE OR REPLACE TRIGGER trg_guard_referrals
BEFORE INSERT OR UPDATE OR DELETE ON medical_referrals
BEGIN
  pkg_security.require_permission('HEALTH_WRITE');
END;
/
CREATE OR REPLACE TRIGGER trg_guard_requests
BEFORE INSERT OR UPDATE OR DELETE ON assistance_requests
BEGIN
  pkg_security.require_permission('SOCIAL_WRITE');
END;
/
CREATE OR REPLACE TRIGGER trg_guard_distributions
BEFORE INSERT OR UPDATE OR DELETE ON assistance_distributions
BEGIN
  pkg_security.require_permission('SOCIAL_WRITE');
END;
/
