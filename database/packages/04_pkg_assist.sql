-- Business operations enforcing Rules 2,3,4,5,7. Every public procedure authenticates + checks permission.
CREATE OR REPLACE PACKAGE pkg_assist AS
  PROCEDURE validate_context(p_programme_id IN NUMBER, p_location_id IN NUMBER);          -- Rule 3
  FUNCTION  is_duplicate(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER,
                         p_programme_id IN NUMBER, p_period_code IN VARCHAR2) RETURN BOOLEAN;  -- Rule 5
  FUNCTION  is_duplicate_committed(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER,
                         p_programme_id IN NUMBER, p_period_code IN VARCHAR2) RETURN NUMBER;   -- used by trigger
  PROCEDURE add_location(p_location_name IN VARCHAR2, p_region_id IN NUMBER, p_type IN VARCHAR2, p_location_id OUT NUMBER);
  PROCEDURE add_programme(p_name IN VARCHAR2, p_start IN DATE, p_end IN DATE, p_programme_id OUT NUMBER);
  PROCEDURE approve_programme(p_programme_id IN NUMBER);
  PROCEDURE record_request(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER, p_programme_id IN NUMBER,
                           p_location_id IN NUMBER, p_urgency IN VARCHAR2, p_request_id OUT NUMBER);
  PROCEDURE record_distribution(p_request_id IN NUMBER, p_quantity IN NUMBER, p_unit_code IN VARCHAR2,
                                p_is_exception IN VARCHAR2 DEFAULT 'N', p_reason IN VARCHAR2 DEFAULT NULL,
                                p_distribution_id OUT NUMBER);
  PROCEDURE record_health_need(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER, p_location_id IN NUMBER,
                               p_severity IN VARCHAR2, p_note IN VARCHAR2, p_need_id OUT NUMBER);
  PROCEDURE open_referral(p_need_id IN NUMBER, p_from_facility IN NUMBER, p_to_facility IN NUMBER, p_referral_id OUT NUMBER);
  PROCEDURE close_referral(p_referral_id IN NUMBER, p_outcome IN VARCHAR2, p_closing_date IN DATE);   -- Rule 7
  PROCEDURE record_activity(p_programme_id IN NUMBER, p_location_id IN NUMBER, p_category_id IN NUMBER,
                            p_activity_date IN DATE, p_participants IN NUMBER, p_description IN VARCHAR2,
                            p_activity_id OUT NUMBER);
  PROCEDURE refresh_unmet_alerts;                                                          -- used by Trigger 4
END pkg_assist;
/
CREATE OR REPLACE PACKAGE BODY pkg_assist AS

  FUNCTION period_of(p_date IN DATE) RETURN VARCHAR2 IS
  BEGIN RETURN TO_CHAR(p_date, 'YYYY-MM'); END;

  PROCEDURE validate_context(p_programme_id IN NUMBER, p_location_id IN NUMBER) IS
    l_prog_status VARCHAR2(10); l_org_id NUMBER; l_org_status VARCHAR2(10); l_loc_active CHAR(1);
  BEGIN
    BEGIN
      SELECT p.status, p.org_id, o.status INTO l_prog_status, l_org_id, l_org_status
        FROM programmes p JOIN organisations o ON o.org_id = p.org_id
       WHERE p.programme_id = p_programme_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20008, 'Programme ' || p_programme_id || ' is not registered.');
    END;
    IF l_org_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20008, 'Organisation of programme ' || p_programme_id || ' is not active.');
    END IF;
    IF l_prog_status <> 'APPROVED' THEN
      RAISE_APPLICATION_ERROR(-20008, 'Programme ' || p_programme_id || ' is ' || l_prog_status || ', not APPROVED.');
    END IF;
    BEGIN
      SELECT is_active INTO l_loc_active FROM service_locations WHERE location_id = p_location_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20008, 'Location ' || p_location_id || ' does not exist.');
    END;
    IF l_loc_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20008, 'Location ' || p_location_id || ' is inactive.');
    END IF;
    pkg_security.require_scope(p_location_id);
    IF pkg_security.g_org_id IS NOT NULL AND pkg_security.g_org_id <> l_org_id THEN
      RAISE_APPLICATION_ERROR(-20004, 'Access denied: programme belongs to another organisation.');
    END IF;
  END;

  FUNCTION is_duplicate(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER,
                        p_programme_id IN NUMBER, p_period_code IN VARCHAR2) RETURN BOOLEAN IS
    l_cnt NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_cnt FROM assistance_distributions
     WHERE beneficiary_id = p_beneficiary_id AND category_id = p_category_id
       AND programme_id = p_programme_id AND period_code = p_period_code AND is_exception = 'N';
    RETURN l_cnt > 0;
  END;

  -- Autonomous read: safe to call from a row trigger on the same table (avoids ORA-04091 mutating table).
  FUNCTION is_duplicate_committed(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER,
                        p_programme_id IN NUMBER, p_period_code IN VARCHAR2) RETURN NUMBER IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    l_cnt NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_cnt FROM assistance_distributions
     WHERE beneficiary_id = p_beneficiary_id AND category_id = p_category_id
       AND programme_id = p_programme_id AND period_code = p_period_code AND is_exception = 'N';
    ROLLBACK;
    RETURN CASE WHEN l_cnt > 0 THEN 1 ELSE 0 END;
  END;

  PROCEDURE add_location(p_location_name IN VARCHAR2, p_region_id IN NUMBER, p_type IN VARCHAR2, p_location_id OUT NUMBER) IS
    l_country NUMBER;
  BEGIN
    pkg_security.require_permission('PROGRAMME_WRITE');
    SELECT country_id INTO l_country FROM regions WHERE region_id = p_region_id;
    IF pkg_security.g_country_id IS NOT NULL AND pkg_security.g_country_id <> l_country THEN
      RAISE_APPLICATION_ERROR(-20004, 'Access denied: region is outside your authorised country.');
    END IF;
    INSERT INTO service_locations (location_name, region_id, location_type)
    VALUES (p_location_name, p_region_id, p_type) RETURNING location_id INTO p_location_id;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20008, 'Region ' || p_region_id || ' does not exist.');
  END;

  PROCEDURE add_programme(p_name IN VARCHAR2, p_start IN DATE, p_end IN DATE, p_programme_id OUT NUMBER) IS
  BEGIN
    pkg_security.require_permission('PROGRAMME_WRITE');
    IF pkg_security.g_org_id IS NULL THEN
      RAISE_APPLICATION_ERROR(-20008, 'Your account is not linked to a registered organisation.');
    END IF;
    INSERT INTO programmes (org_id, programme_name, status, start_date, end_date)
    VALUES (pkg_security.g_org_id, p_name, 'DRAFT', p_start, p_end) RETURNING programme_id INTO p_programme_id;
  END;

  PROCEDURE approve_programme(p_programme_id IN NUMBER) IS
  BEGIN
    pkg_security.require_permission('REF_DATA_MANAGE');
    UPDATE programmes SET status = 'APPROVED' WHERE programme_id = p_programme_id AND status = 'DRAFT';
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20008, 'Programme ' || p_programme_id || ' not found or not in DRAFT status.');
    END IF;
  END;

  PROCEDURE record_request(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER, p_programme_id IN NUMBER,
                           p_location_id IN NUMBER, p_urgency IN VARCHAR2, p_request_id OUT NUMBER) IS
    l_pillar VARCHAR2(10);
  BEGIN
    pkg_security.require_permission('SOCIAL_WRITE');
    validate_context(p_programme_id, p_location_id);
    BEGIN
      SELECT pillar INTO l_pillar FROM assistance_categories WHERE category_id = p_category_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Unknown assistance category ' || p_category_id);
    END;
    IF l_pillar <> 'SOCIAL' THEN
      RAISE_APPLICATION_ERROR(-20003, 'Health categories are recorded by Medical Officers, not as social requests.');
    END IF;
    INSERT INTO assistance_requests (beneficiary_id, category_id, programme_id, location_id, period_code, urgency, created_by)
    VALUES (p_beneficiary_id, p_category_id, p_programme_id, p_location_id, period_of(SYSDATE),
            NVL(p_urgency,'NORMAL'), pkg_security.g_user_id) RETURNING request_id INTO p_request_id;
  END;

  PROCEDURE record_distribution(p_request_id IN NUMBER, p_quantity IN NUMBER, p_unit_code IN VARCHAR2,
                                p_is_exception IN VARCHAR2 DEFAULT 'N', p_reason IN VARCHAR2 DEFAULT NULL,
                                p_distribution_id OUT NUMBER) IS
    l_req assistance_requests%ROWTYPE; l_unit NUMBER; l_org NUMBER;
  BEGIN
    pkg_security.require_permission('SOCIAL_WRITE');
    -- Rule 4: positive quantity + defined unit
    IF p_quantity IS NULL OR p_quantity <= 0 THEN
      RAISE_APPLICATION_ERROR(-20006, 'Quantity must be a positive number (received ' || NVL(TO_CHAR(p_quantity),'NULL') || ').');
    END IF;
    BEGIN
      SELECT unit_id INTO l_unit FROM measurement_units WHERE unit_code = UPPER(p_unit_code);
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20006, 'Unit "' || p_unit_code || '" is not a defined measurement unit.');
    END;
    BEGIN
      SELECT * INTO l_req FROM assistance_requests WHERE request_id = p_request_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Assistance request ' || p_request_id || ' not found.');
    END;
    validate_context(l_req.programme_id, l_req.location_id);                    -- Rules 2, 3
    SELECT org_id INTO l_org FROM programmes WHERE programme_id = l_req.programme_id;
    INSERT INTO assistance_distributions
      (request_id, beneficiary_id, category_id, programme_id, org_id, location_id, period_code,
       quantity, unit_id, is_exception, exception_reason, recorded_by)
    VALUES
      (l_req.request_id, l_req.beneficiary_id, l_req.category_id, l_req.programme_id, l_org, l_req.location_id,
       period_of(SYSDATE), p_quantity, l_unit, NVL(p_is_exception,'N'), p_reason, pkg_security.g_user_id)
    RETURNING distribution_id INTO p_distribution_id;
  EXCEPTION WHEN DUP_VAL_ON_INDEX THEN                                           -- backstop of Rule 5
    RAISE_APPLICATION_ERROR(-20005, 'Duplicate assistance blocked: this beneficiary already received this ' ||
                            'assistance type from this programme in this period. An authorised user may record an exception with a reason.');
  END;

  PROCEDURE record_health_need(p_beneficiary_id IN NUMBER, p_category_id IN NUMBER, p_location_id IN NUMBER,
                               p_severity IN VARCHAR2, p_note IN VARCHAR2, p_need_id OUT NUMBER) IS
    l_pillar VARCHAR2(10);
  BEGIN
    pkg_security.require_permission('HEALTH_WRITE');
    pkg_security.require_scope(p_location_id);
    BEGIN
      SELECT pillar INTO l_pillar FROM assistance_categories WHERE category_id = p_category_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Unknown category ' || p_category_id);
    END;
    IF l_pillar <> 'HEALTH' THEN
      RAISE_APPLICATION_ERROR(-20003, 'Medical Officers cannot record social-assistance categories.');
    END IF;
    INSERT INTO health_needs (beneficiary_id, category_id, location_id, severity, clinical_note, recorded_by)
    VALUES (p_beneficiary_id, p_category_id, p_location_id, p_severity, p_note, pkg_security.g_user_id)
    RETURNING need_id INTO p_need_id;
  END;

  PROCEDURE open_referral(p_need_id IN NUMBER, p_from_facility IN NUMBER, p_to_facility IN NUMBER, p_referral_id OUT NUMBER) IS
    l_loc NUMBER;
  BEGIN
    pkg_security.require_permission('HEALTH_WRITE');
    BEGIN
      SELECT location_id INTO l_loc FROM health_needs WHERE need_id = p_need_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Health need ' || p_need_id || ' not found.');
    END;
    pkg_security.require_scope(l_loc);
    INSERT INTO medical_referrals (need_id, from_facility, to_facility, created_by)
    VALUES (p_need_id, p_from_facility, p_to_facility, pkg_security.g_user_id)
    RETURNING referral_id INTO p_referral_id;
    UPDATE health_needs SET status = 'REFERRED' WHERE need_id = p_need_id;
  END;

  PROCEDURE close_referral(p_referral_id IN NUMBER, p_outcome IN VARCHAR2, p_closing_date IN DATE) IS
    l_loc NUMBER; l_need NUMBER;
  BEGIN
    pkg_security.require_permission('HEALTH_WRITE');
    IF p_outcome IS NULL OR p_closing_date IS NULL THEN                           -- Rule 7
      RAISE_APPLICATION_ERROR(-20007, 'A referral cannot be closed without an outcome and a closing date.');
    END IF;
    BEGIN
      SELECT n.location_id, n.need_id INTO l_loc, l_need
        FROM medical_referrals r JOIN health_needs n ON n.need_id = r.need_id
       WHERE r.referral_id = p_referral_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Referral ' || p_referral_id || ' not found.');
    END;
    pkg_security.require_scope(l_loc);
    UPDATE medical_referrals SET status = 'CLOSED', outcome = p_outcome, closing_date = p_closing_date
     WHERE referral_id = p_referral_id AND status = 'OPEN';
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20007, 'Referral ' || p_referral_id || ' is already closed.');
    END IF;
    UPDATE health_needs SET status = 'RESOLVED' WHERE need_id = l_need;
  END;

  PROCEDURE record_activity(p_programme_id IN NUMBER, p_location_id IN NUMBER, p_category_id IN NUMBER,
                            p_activity_date IN DATE, p_participants IN NUMBER, p_description IN VARCHAR2,
                            p_activity_id OUT NUMBER) IS
    l_org NUMBER; l_pillar VARCHAR2(10);
  BEGIN
    pkg_security.require_permission('ACTIVITY_WRITE');
    validate_context(p_programme_id, p_location_id);
    IF p_participants IS NULL OR p_participants <= 0 THEN
      RAISE_APPLICATION_ERROR(-20006, 'Participants must be a positive number.');
    END IF;
    SELECT pillar INTO l_pillar FROM assistance_categories WHERE category_id = p_category_id;
    IF pkg_security.g_role_code = 'MEDICAL_OFFICER' AND l_pillar <> 'HEALTH' THEN
      RAISE_APPLICATION_ERROR(-20003, 'Medical Officers may record health activities only.');
    ELSIF pkg_security.g_role_code = 'SOCIAL_WORKER' AND l_pillar <> 'SOCIAL' THEN
      RAISE_APPLICATION_ERROR(-20003, 'Social Workers may record social activities only.');
    END IF;
    SELECT org_id INTO l_org FROM programmes WHERE programme_id = p_programme_id;
    INSERT INTO humanitarian_activities
      (org_id, programme_id, location_id, category_id, activity_date, period_code, participants, description, recorded_by)
    VALUES (l_org, p_programme_id, p_location_id, p_category_id, TRUNC(p_activity_date),
            period_of(p_activity_date), p_participants, p_description, pkg_security.g_user_id)
    RETURNING activity_id INTO p_activity_id;
  END;

  -- Trigger 4 logic: one alert per region whose PENDING/IN_PROGRESS requests exceed the threshold.
  PROCEDURE refresh_unmet_alerts IS
    l_threshold NUMBER;
  BEGIN
    SELECT TO_NUMBER(setting_value) INTO l_threshold FROM system_settings WHERE setting_key = 'UNMET_THRESHOLD';
    INSERT INTO notifications (region_id, alert_type, message, threshold_value, actual_value)
    SELECT x.region_id, 'UNMET_REQUESTS',
           'Unmet requests (' || x.cnt || ') exceed threshold (' || l_threshold || ') in region ' || x.region_name,
           l_threshold, x.cnt
      FROM (SELECT rg.region_id, rg.region_name, COUNT(*) AS cnt
              FROM assistance_requests ar
              JOIN service_locations sl ON sl.location_id = ar.location_id
              JOIN regions rg ON rg.region_id = sl.region_id
             WHERE ar.status IN ('PENDING','IN_PROGRESS')
             GROUP BY rg.region_id, rg.region_name
            HAVING COUNT(*) > l_threshold) x
     WHERE NOT EXISTS (SELECT 1 FROM notifications n
                        WHERE n.region_id = x.region_id AND n.alert_type = 'UNMET_REQUESTS' AND n.is_read = 'N');
  END;
END pkg_assist;
/
