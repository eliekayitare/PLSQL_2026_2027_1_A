/* =====================================================================
   Kliniki360 - 06_kl_app.sql
   KL_APP: one procedure or function for each user action. The website
   only calls these, and every business rule lives here (never in the
   website code).

   BUSINESS RULES (from the proposal) and where they are enforced
   ---------------------------------------------------------------------
    1 Valid location .............. validate_facility  (-20011) + CHECK
    2 No duplicates within 100 m .. validate_facility  (-20012)
    3 Allowed type per country .... validate_facility  (-20013)
    4 Managers edit own facility .. kl_security.check_facility_access (-20014),
                                    and only status/services directly
    5 Approval workflow ........... request_* / approve_request / reject_request
                                    (-20015, -20016) + trigger applies change
    6 Closed facilities kept ...... trigger blocks DELETE (-20017),
                                    closure only through an approved request
    7 Services expire after 90 d .. facility_details flag + flag_expired_services
    8 Reports resolved in 14 days . trigger fills due_at, escalate_overdue_reports
    9 Audit trail ................. triggers (07_triggers.sql)
   10 Accounts and scope .......... kl_security.require_role / check_region_scope
   11 Standard reference values ... foreign keys + add_facility_type (ADMIN)
   +  Anti-spam: 5 reports per phone per day (-20018)

   Public actions (citizens: website, USSD, AI) need no login.
   Staff actions take p_token and start with kl_security.require_role.
   ===================================================================== */

SET DEFINE OFF

CREATE OR REPLACE PACKAGE kl_app AS

  e_bad_location     EXCEPTION; PRAGMA EXCEPTION_INIT(e_bad_location,     -20011);
  e_duplicate        EXCEPTION; PRAGMA EXCEPTION_INIT(e_duplicate,        -20012);
  e_type_not_allowed EXCEPTION; PRAGMA EXCEPTION_INIT(e_type_not_allowed, -20013);
  e_own_request      EXCEPTION; PRAGMA EXCEPTION_INIT(e_own_request,      -20015);
  e_request_state    EXCEPTION; PRAGMA EXCEPTION_INIT(e_request_state,    -20016);
  e_report_limit     EXCEPTION; PRAGMA EXCEPTION_INIT(e_report_limit,     -20018);
  e_invalid_value    EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_value,    -20019);
  e_not_found        EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_found,        -20020);

  /* ---------------- PUBLIC (no login) ---------------- */

  -- nearest open facilities to a point. p_level: HEALTH_POST, CLINIC,
  -- HEALTH_CENTRE, HOSPITAL, PRIMARY (post or clinic), or NULL for any.
  FUNCTION find_nearest (p_lat NUMBER, p_lon NUMBER,
                         p_level VARCHAR2 DEFAULT NULL,
                         p_limit NUMBER   DEFAULT NULL) RETURN SYS_REFCURSOR;

  -- nearest open facilities to a place typed by the user (town, region or
  -- a nearby facility name). Used by USSD, where there is no GPS.
  FUNCTION find_near_place (p_place VARCHAR2,
                            p_level VARCHAR2 DEFAULT NULL,
                            p_country VARCHAR2 DEFAULT NULL,
                            p_limit NUMBER   DEFAULT NULL) RETURN SYS_REFCURSOR;

  -- facilities whose name or region contains the text
  FUNCTION search_facilities (p_text VARCHAR2,
                              p_level VARCHAR2 DEFAULT NULL,
                              p_country VARCHAR2 DEFAULT NULL) RETURN SYS_REFCURSOR;

  -- one facility, with its services (service_status = CONFIRMED / NOT RECENTLY CONFIRMED)
  FUNCTION facility_details (p_facility_id NUMBER) RETURN SYS_REFCURSOR;

  -- a citizen reports a problem; returns the report number
  FUNCTION report_problem (p_facility_id NUMBER,
                           p_report_type VARCHAR2,
                           p_details     VARCHAR2 DEFAULT NULL,
                           p_channel     VARCHAR2 DEFAULT 'WEB',
                           p_phone       VARCHAR2 DEFAULT NULL) RETURN NUMBER;

  /* ---------------- FACILITY MANAGER / OFFICER / ADMIN ---------------- */

  -- OPEN or TEMP_CLOSED (managers), OPEN after review (officers).
  -- Permanent closure only through request_closure.
  PROCEDURE set_status (p_token VARCHAR2, p_facility_id NUMBER,
                        p_status VARCHAR2, p_reason VARCHAR2 DEFAULT NULL);

  PROCEDURE confirm_service (p_token VARCHAR2, p_facility_id NUMBER, p_service_name VARCHAR2);
  PROCEDURE remove_service  (p_token VARCHAR2, p_facility_id NUMBER, p_service_name VARCHAR2);

  FUNCTION request_new_facility (p_token VARCHAR2,
                                 p_name VARCHAR2, p_admin1_id NUMBER, p_type_id NUMBER,
                                 p_ownership_id NUMBER,
                                 p_lat NUMBER DEFAULT NULL, p_lon NUMBER DEFAULT NULL,
                                 p_coord_source_id NUMBER DEFAULT NULL,
                                 p_reason VARCHAR2 DEFAULT NULL) RETURN NUMBER;

  -- NULL parameters keep the current value
  FUNCTION request_update (p_token VARCHAR2, p_facility_id NUMBER,
                           p_name VARCHAR2 DEFAULT NULL, p_admin1_id NUMBER DEFAULT NULL,
                           p_type_id NUMBER DEFAULT NULL, p_ownership_id NUMBER DEFAULT NULL,
                           p_lat NUMBER DEFAULT NULL, p_lon NUMBER DEFAULT NULL,
                           p_coord_source_id NUMBER DEFAULT NULL,
                           p_reason VARCHAR2 DEFAULT NULL) RETURN NUMBER;

  FUNCTION request_closure (p_token VARCHAR2, p_facility_id NUMBER, p_reason VARCHAR2) RETURN NUMBER;

  /* ---------------- HEALTH OFFICER / ADMIN ---------------- */

  PROCEDURE approve_request (p_token VARCHAR2, p_request_id NUMBER, p_comment VARCHAR2 DEFAULT NULL);
  PROCEDURE reject_request  (p_token VARCHAR2, p_request_id NUMBER, p_comment VARCHAR2);
  PROCEDURE resolve_report  (p_token VARCHAR2, p_report_id NUMBER, p_note VARCHAR2);
  PROCEDURE acknowledge_alert (p_token VARCHAR2, p_alert_id NUMBER);

  FUNCTION list_pending_requests (p_token VARCHAR2) RETURN SYS_REFCURSOR;
  FUNCTION list_open_reports     (p_token VARCHAR2) RETURN SYS_REFCURSOR;
  FUNCTION list_alerts           (p_token VARCHAR2) RETURN SYS_REFCURSOR;

  /* ---------------- ADMIN ---------------- */

  PROCEDURE add_facility_type (p_token VARCHAR2, p_country_id NUMBER, p_type_name VARCHAR2);
  PROCEDURE run_load (p_token VARCHAR2);

  /* ---------------- SCHEDULED (daily jobs, no user) ---------------- */

  PROCEDURE escalate_overdue_reports;
  PROCEDURE flag_expired_services;

  /* ---------------- shared rule check (also used at approval) ---------------- */
  PROCEDURE validate_facility (p_name VARCHAR2, p_admin1_id NUMBER, p_type_id NUMBER,
                               p_ownership_id NUMBER, p_lat NUMBER, p_lon NUMBER,
                               p_coord_source_id NUMBER, p_exclude_facility_id NUMBER DEFAULT NULL);
END kl_app;
/

CREATE OR REPLACE PACKAGE BODY kl_app AS

  c_levels CONSTANT VARCHAR2(100) := ',HEALTH_POST,CLINIC,HEALTH_CENTRE,HOSPITAL,PRIMARY,';

  /* ================= helpers ================= */

  PROCEDURE check_level (p_level VARCHAR2) IS
  BEGIN
    IF p_level IS NOT NULL AND INSTR(c_levels, ',' || UPPER(p_level) || ',') = 0 THEN
      RAISE_APPLICATION_ERROR(-20019, 'Unknown facility level "' || p_level
        || '". Use HEALTH_POST, CLINIC, HEALTH_CENTRE, HOSPITAL or PRIMARY (post or clinic).');
    END IF;
  END check_level;

  FUNCTION phone_hash (p_phone VARCHAR2) RETURN VARCHAR2 IS
    v VARCHAR2(64);
  BEGIN
    IF p_phone IS NULL THEN RETURN NULL; END IF;
    SELECT LOWER(RAWTOHEX(STANDARD_HASH(REGEXP_REPLACE(p_phone, '[^0-9+]', ''), 'SHA256')))
    INTO v FROM dual;
    RETURN v;
  END phone_hash;

  FUNCTION facility_admin1 (p_facility_id NUMBER) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT admin1_id INTO v FROM facility WHERE facility_id = p_facility_id;
    RETURN v;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20020, 'Facility ' || p_facility_id || ' does not exist.');
  END facility_admin1;

  PROCEDURE check_no_pending (p_facility_id NUMBER) IS
    v_req NUMBER;
  BEGIN
    SELECT MIN(request_id) INTO v_req FROM change_request
    WHERE facility_id = p_facility_id AND status = 'PENDING';
    IF v_req IS NOT NULL THEN
      RAISE_APPLICATION_ERROR(-20016, 'There is already a pending request (#' || v_req
        || ') for this facility. Wait for a health officer to decide on it first.');
    END IF;
  END check_no_pending;

  /* ================= rules 1, 2, 3 ================= */
  PROCEDURE validate_facility (p_name VARCHAR2, p_admin1_id NUMBER, p_type_id NUMBER,
                               p_ownership_id NUMBER, p_lat NUMBER, p_lon NUMBER,
                               p_coord_source_id NUMBER, p_exclude_facility_id NUMBER DEFAULT NULL) IS
    v_country_id   NUMBER;
    v_country_name country.country_name%TYPE;
    v_type_country NUMBER;
    v_type_name    facility_type.type_name%TYPE;
    v_count        NUMBER;
    v_dup_id       NUMBER;
    v_limit        NUMBER := kl_util.setting('DUPLICATE_DISTANCE_M');
    v_name         VARCHAR2(400 CHAR) := kl_util.clean_text(p_name);
  BEGIN
    IF v_name IS NULL THEN
      RAISE_APPLICATION_ERROR(-20019, 'The facility name is required.');
    ELSIF LENGTH(v_name) > 100 THEN
      RAISE_APPLICATION_ERROR(-20019, 'The facility name must be at most 100 characters.');
    END IF;

    BEGIN
      SELECT a.country_id, c.country_name INTO v_country_id, v_country_name
      FROM admin1_region a JOIN country c ON c.country_id = a.country_id
      WHERE a.admin1_id = p_admin1_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20020, 'Region ' || NVL(TO_CHAR(p_admin1_id), '(empty)') || ' does not exist.');
    END;

    -- Rule 3: the type must be an official type of the facility's country
    BEGIN
      SELECT country_id, type_name INTO v_type_country, v_type_name
      FROM facility_type WHERE type_id = p_type_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20013, 'Facility type ' || NVL(TO_CHAR(p_type_id), '(empty)') || ' does not exist.');
    END;
    IF v_type_country <> v_country_id THEN
      RAISE_APPLICATION_ERROR(-20013, 'Facility type "' || v_type_name
        || '" is not an official type in ' || v_country_name || '.');
    END IF;

    SELECT COUNT(*) INTO v_count FROM ownership_type WHERE ownership_id = p_ownership_id;
    IF v_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20013, 'Ownership type ' || NVL(TO_CHAR(p_ownership_id), '(empty)')
        || ' is not in the standard list.');
    END IF;

    IF p_coord_source_id IS NOT NULL THEN
      SELECT COUNT(*) INTO v_count FROM coordinate_source WHERE coord_source_id = p_coord_source_id;
      IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20013, 'Coordinate source ' || p_coord_source_id || ' is not in the standard list.');
      END IF;
    END IF;

    -- Rule 1: both coordinates or none, inside sub-Saharan Africa
    IF (p_lat IS NULL) <> (p_lon IS NULL) THEN
      RAISE_APPLICATION_ERROR(-20011, 'Give both latitude and longitude, or neither.');
    END IF;
    IF p_lat IS NOT NULL AND (p_lat NOT BETWEEN -35 AND 26 OR p_lon NOT BETWEEN -26 AND 64) THEN
      RAISE_APPLICATION_ERROR(-20011, 'Location ' || p_lat || ', ' || p_lon
        || ' is outside sub-Saharan Africa (latitude -35 to 26, longitude -26 to 64).');
    END IF;

    -- Rule 2: same country + name + type within N metres = duplicate
    SELECT MIN(f.facility_id) INTO v_dup_id
    FROM   facility f JOIN admin1_region a ON a.admin1_id = f.admin1_id
    WHERE  a.country_id = v_country_id
    AND    f.type_id = p_type_id
    AND    UPPER(f.facility_name) = UPPER(v_name)
    AND    f.status <> 'CLOSED'
    AND    f.facility_id <> NVL(p_exclude_facility_id, -1)
    AND   ((p_lat IS NOT NULL AND f.latitude IS NOT NULL
            AND kl_util.distance_m(p_lat, p_lon, f.latitude, f.longitude) <= v_limit)
        OR (p_lat IS NULL AND f.latitude IS NULL AND f.admin1_id = p_admin1_id));

    IF v_dup_id IS NOT NULL THEN
      RAISE_APPLICATION_ERROR(-20012, 'A ' || v_type_name || ' named "' || v_name
        || '" already exists ' || CASE WHEN p_lat IS NOT NULL THEN 'within ' || v_limit || ' m'
                                       ELSE 'in the same region' END
        || ' (facility #' || v_dup_id || ').');
    END IF;
  END validate_facility;

  /* ================= PUBLIC ================= */

  FUNCTION find_nearest (p_lat NUMBER, p_lon NUMBER,
                         p_level VARCHAR2 DEFAULT NULL,
                         p_limit NUMBER   DEFAULT NULL) RETURN SYS_REFCURSOR IS
    c      SYS_REFCURSOR;
    v_lim  NUMBER := NVL(p_limit, kl_util.setting('NEAREST_RESULTS'));
    v_cos  NUMBER;
  BEGIN
    IF p_lat IS NULL OR p_lon IS NULL THEN
      RAISE_APPLICATION_ERROR(-20011, 'A location (latitude and longitude) is needed to find the nearest facilities.');
    END IF;
    IF p_lat NOT BETWEEN -35 AND 26 OR p_lon NOT BETWEEN -26 AND 64 THEN
      RAISE_APPLICATION_ERROR(-20011, 'Kliniki360 covers sub-Saharan Africa only (latitude -35 to 26, longitude -26 to 64).');
    END IF;
    check_level(p_level);
    IF v_lim NOT BETWEEN 1 AND 20 THEN
      RAISE_APPLICATION_ERROR(-20019, 'Ask for 1 to 20 results.');
    END IF;
    v_cos := COS(p_lat * ACOS(-1) / 180);

    -- step 1: 50 closest by a fast flat-earth estimate; step 2: exact distance on those
    OPEN c FOR
      SELECT facility_id, facility_name, facility_type, level_group, region, country,
             ownership, status, latitude, longitude,
             ROUND(kl_util.distance_m(p_lat, p_lon, latitude, longitude) / 1000, 1) AS distance_km
      FROM (
        SELECT f.facility_id, f.facility_name, t.type_name AS facility_type, t.level_group,
               a.admin1_name AS region, c2.country_name AS country, o.ownership_name AS ownership,
               f.status, f.latitude, f.longitude
        FROM   facility f
        JOIN   facility_type t   ON t.type_id = f.type_id
        JOIN   admin1_region a   ON a.admin1_id = f.admin1_id
        JOIN   country c2        ON c2.country_id = a.country_id
        JOIN   ownership_type o  ON o.ownership_id = f.ownership_id
        WHERE  f.status IN ('OPEN', 'UNDER_REVIEW')
        AND    f.location_status = 'OK'
        AND   (p_level IS NULL OR t.level_group = UPPER(p_level)
                OR (UPPER(p_level) = 'PRIMARY' AND t.level_group IN ('HEALTH_POST', 'CLINIC')))
        ORDER  BY POWER(f.latitude - p_lat, 2) + POWER((f.longitude - p_lon) * v_cos, 2)
        FETCH FIRST 50 ROWS ONLY
      )
      ORDER BY distance_km
      FETCH FIRST v_lim ROWS ONLY;
    RETURN c;
  END find_nearest;

  FUNCTION find_near_place (p_place VARCHAR2,
                            p_level VARCHAR2 DEFAULT NULL,
                            p_country VARCHAR2 DEFAULT NULL,
                            p_limit NUMBER   DEFAULT NULL) RETURN SYS_REFCURSOR IS
    v_place VARCHAR2(200 CHAR) := UPPER(kl_util.clean_text(p_place));
    v_lat   NUMBER;
    v_lon   NUMBER;
    v_n     NUMBER;
  BEGIN
    IF v_place IS NULL OR LENGTH(v_place) < 3 THEN
      RAISE_APPLICATION_ERROR(-20019, 'Type at least 3 letters of your town, region or a nearby facility.');
    END IF;

    -- centre of the facilities whose name or region matches the place
    SELECT AVG(f.latitude), AVG(f.longitude), COUNT(*) INTO v_lat, v_lon, v_n
    FROM   facility f
    JOIN   admin1_region a ON a.admin1_id = f.admin1_id
    JOIN   country c       ON c.country_id = a.country_id
    WHERE  f.location_status = 'OK'
    AND   (p_country IS NULL OR UPPER(c.country_name) = UPPER(TRIM(p_country)))
    AND   (UPPER(f.facility_name) LIKE '%' || v_place || '%' OR UPPER(a.admin1_name) = v_place);

    IF v_n = 0 THEN
      RAISE_APPLICATION_ERROR(-20020, 'No place or facility matching "' || p_place
        || '" was found. Try a nearby town or facility name.');
    END IF;
    RETURN find_nearest(v_lat, v_lon, p_level, p_limit);
  END find_near_place;

  FUNCTION search_facilities (p_text VARCHAR2,
                              p_level VARCHAR2 DEFAULT NULL,
                              p_country VARCHAR2 DEFAULT NULL) RETURN SYS_REFCURSOR IS
    c      SYS_REFCURSOR;
    v_text VARCHAR2(200 CHAR) := UPPER(kl_util.clean_text(p_text));
  BEGIN
    IF v_text IS NULL OR LENGTH(v_text) < 3 THEN
      RAISE_APPLICATION_ERROR(-20019, 'Type at least 3 letters to search.');
    END IF;
    check_level(p_level);

    OPEN c FOR
      SELECT f.facility_id, f.facility_name, t.type_name AS facility_type, t.level_group,
             a.admin1_name AS region, c2.country_name AS country, f.status, f.location_status
      FROM   facility f
      JOIN   facility_type t ON t.type_id = f.type_id
      JOIN   admin1_region a ON a.admin1_id = f.admin1_id
      JOIN   country c2      ON c2.country_id = a.country_id
      WHERE  f.status <> 'CLOSED'
      AND   (p_level IS NULL OR t.level_group = UPPER(p_level)
                OR (UPPER(p_level) = 'PRIMARY' AND t.level_group IN ('HEALTH_POST', 'CLINIC')))
      AND   (p_country IS NULL OR UPPER(c2.country_name) = UPPER(TRIM(p_country)))
      AND   (UPPER(f.facility_name) LIKE '%' || v_text || '%' OR UPPER(a.admin1_name) LIKE '%' || v_text || '%')
      ORDER  BY CASE WHEN UPPER(f.facility_name) LIKE v_text || '%' THEN 0 ELSE 1 END, f.facility_name
      FETCH FIRST 20 ROWS ONLY;
    RETURN c;
  END search_facilities;

  FUNCTION facility_details (p_facility_id NUMBER) RETURN SYS_REFCURSOR IS
    c      SYS_REFCURSOR;
    v_days NUMBER := kl_util.setting('SERVICE_EXPIRY_DAYS');
    v_adm  NUMBER := facility_admin1(p_facility_id);   -- raises -20020 if missing
  BEGIN
    OPEN c FOR
      SELECT f.facility_id, f.facility_name, t.type_name AS facility_type, t.level_group,
             a.admin1_name AS region, c2.country_name AS country, o.ownership_name AS ownership,
             f.status, f.location_status, f.latitude, f.longitude,
             s.service_name, fs.confirmed_on,
             CASE WHEN s.service_name IS NULL THEN NULL
                  WHEN fs.confirmed_on >= TRUNC(SYSDATE) - v_days THEN 'CONFIRMED'
                  ELSE 'NOT RECENTLY CONFIRMED' END AS service_status
      FROM   facility f
      JOIN   facility_type t   ON t.type_id = f.type_id
      JOIN   admin1_region a   ON a.admin1_id = f.admin1_id
      JOIN   country c2        ON c2.country_id = a.country_id
      JOIN   ownership_type o  ON o.ownership_id = f.ownership_id
      LEFT   JOIN facility_service fs ON fs.facility_id = f.facility_id
      LEFT   JOIN service s           ON s.service_id = fs.service_id
      WHERE  f.facility_id = p_facility_id
      ORDER  BY s.service_name;
    RETURN c;
  END facility_details;

  FUNCTION report_problem (p_facility_id NUMBER,
                           p_report_type VARCHAR2,
                           p_details     VARCHAR2 DEFAULT NULL,
                           p_channel     VARCHAR2 DEFAULT 'WEB',
                           p_phone       VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
    v_adm   NUMBER := facility_admin1(p_facility_id);
    v_hash  VARCHAR2(64) := phone_hash(p_phone);
    v_today NUMBER;
    v_id    NUMBER;
  BEGIN
    IF UPPER(p_report_type) NOT IN ('CLOSED', 'WRONG_LOCATION', 'SERVICE_MISSING', 'OTHER') THEN
      RAISE_APPLICATION_ERROR(-20019, 'Unknown problem type "' || p_report_type
        || '". Use CLOSED, WRONG_LOCATION, SERVICE_MISSING or OTHER.');
    END IF;
    IF UPPER(p_channel) NOT IN ('USSD', 'WEB', 'AI_CHAT') THEN
      RAISE_APPLICATION_ERROR(-20019, 'Unknown channel "' || p_channel || '".');
    END IF;
    IF UPPER(p_report_type) = 'OTHER' AND TRIM(p_details) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20019, 'Please describe the problem.');
    END IF;

    IF v_hash IS NOT NULL THEN
      SELECT COUNT(*) INTO v_today FROM citizen_report
      WHERE reporter_phone_hash = v_hash AND created_at >= TRUNC(CAST(SYSTIMESTAMP AS TIMESTAMP));
      IF v_today >= kl_util.setting('MAX_REPORTS_PER_PHONE_DAY') THEN
        RAISE_APPLICATION_ERROR(-20018, 'You have already sent ' || v_today
          || ' reports today. Please try again tomorrow.');
      END IF;
    END IF;

    INSERT INTO citizen_report (facility_id, report_type, details, channel, reporter_phone_hash)
    VALUES (p_facility_id, UPPER(p_report_type), SUBSTR(TRIM(p_details), 1, 400), UPPER(p_channel), v_hash)
    RETURNING report_id INTO v_id;
    COMMIT;
    RETURN v_id;
  END report_problem;

  /* ================= MANAGER / OFFICER ================= */

  PROCEDURE set_status (p_token VARCHAR2, p_facility_id NUMBER,
                        p_status VARCHAR2, p_reason VARCHAR2 DEFAULT NULL) IS
    v_user   NUMBER := kl_security.require_role(p_token, 'FACILITY_MANAGER,HEALTH_OFFICER,ADMIN');
    v_role   VARCHAR2(30) := kl_security.role_of(v_user);
    v_old    facility.status%TYPE;
    v_new    VARCHAR2(20) := UPPER(TRIM(p_status));
  BEGIN
    kl_security.check_facility_access(v_user, p_facility_id);
    SELECT status INTO v_old FROM facility WHERE facility_id = p_facility_id;

    IF v_new = 'CLOSED' THEN
      RAISE_APPLICATION_ERROR(-20019, 'To close a facility permanently, submit a closure request '
        || 'so that a health officer can approve it.');
    ELSIF v_new NOT IN ('OPEN', 'TEMP_CLOSED') THEN
      RAISE_APPLICATION_ERROR(-20019, 'Status must be OPEN or TEMP_CLOSED.');
    ELSIF v_old = 'CLOSED' THEN
      RAISE_APPLICATION_ERROR(-20019, 'This facility is permanently closed. Submit a new-facility request to reopen it.');
    ELSIF v_old = 'UNDER_REVIEW' AND v_role = 'FACILITY_MANAGER' THEN
      RAISE_APPLICATION_ERROR(-20004, 'This facility is under review after citizen reports. '
        || 'Only a health officer can change its status.');
    ELSIF v_old = v_new THEN
      RAISE_APPLICATION_ERROR(-20019, 'The facility is already ' || v_new || '.');
    ELSIF v_new = 'TEMP_CLOSED' AND TRIM(p_reason) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20019, 'Give a reason for the temporary closure.');
    END IF;

    kl_ctx.g_reason := NVL(TRIM(p_reason), 'Status changed to ' || v_new);
    UPDATE facility SET status = v_new WHERE facility_id = p_facility_id;
    kl_ctx.g_reason := NULL;
    COMMIT;
  END set_status;

  PROCEDURE confirm_service (p_token VARCHAR2, p_facility_id NUMBER, p_service_name VARCHAR2) IS
    v_user NUMBER := kl_security.require_role(p_token, 'FACILITY_MANAGER,HEALTH_OFFICER,ADMIN');
    v_svc  NUMBER;
  BEGIN
    kl_security.check_facility_access(v_user, p_facility_id);
    BEGIN
      SELECT service_id INTO v_svc FROM service WHERE UPPER(service_name) = UPPER(TRIM(p_service_name));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20019, 'Unknown service "' || p_service_name || '". Choose one from the service list.');
    END;

    MERGE INTO facility_service fs
    USING (SELECT p_facility_id fid, v_svc sid FROM dual) x
    ON (fs.facility_id = x.fid AND fs.service_id = x.sid)
    WHEN MATCHED THEN UPDATE SET fs.confirmed_on = SYSDATE, fs.confirmed_by = v_user
    WHEN NOT MATCHED THEN INSERT (facility_id, service_id, confirmed_on, confirmed_by)
                          VALUES (x.fid, x.sid, SYSDATE, v_user);
    COMMIT;
  END confirm_service;

  PROCEDURE remove_service (p_token VARCHAR2, p_facility_id NUMBER, p_service_name VARCHAR2) IS
    v_user NUMBER := kl_security.require_role(p_token, 'FACILITY_MANAGER,HEALTH_OFFICER,ADMIN');
  BEGIN
    kl_security.check_facility_access(v_user, p_facility_id);
    DELETE FROM facility_service
    WHERE facility_id = p_facility_id
    AND   service_id = (SELECT service_id FROM service WHERE UPPER(service_name) = UPPER(TRIM(p_service_name)));
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20020, 'This facility does not list the service "' || p_service_name || '".');
    END IF;
    COMMIT;
  END remove_service;

  FUNCTION request_new_facility (p_token VARCHAR2,
                                 p_name VARCHAR2, p_admin1_id NUMBER, p_type_id NUMBER,
                                 p_ownership_id NUMBER,
                                 p_lat NUMBER DEFAULT NULL, p_lon NUMBER DEFAULT NULL,
                                 p_coord_source_id NUMBER DEFAULT NULL,
                                 p_reason VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
    v_user NUMBER := kl_security.require_role(p_token, 'FACILITY_MANAGER,HEALTH_OFFICER,ADMIN');
    v_id   NUMBER;
  BEGIN
    kl_security.check_region_scope(v_user, p_admin1_id);
    validate_facility(p_name, p_admin1_id, p_type_id, p_ownership_id, p_lat, p_lon, p_coord_source_id);

    INSERT INTO change_request (request_type, new_facility_name, new_admin1_id, new_type_id,
                                new_ownership_id, new_latitude, new_longitude, new_coord_source_id,
                                reason, requested_by)
    VALUES ('NEW_FACILITY', kl_util.clean_text(p_name), p_admin1_id, p_type_id,
            p_ownership_id, p_lat, p_lon, p_coord_source_id, p_reason, v_user)
    RETURNING request_id INTO v_id;
    COMMIT;
    RETURN v_id;
  END request_new_facility;

  FUNCTION request_update (p_token VARCHAR2, p_facility_id NUMBER,
                           p_name VARCHAR2 DEFAULT NULL, p_admin1_id NUMBER DEFAULT NULL,
                           p_type_id NUMBER DEFAULT NULL, p_ownership_id NUMBER DEFAULT NULL,
                           p_lat NUMBER DEFAULT NULL, p_lon NUMBER DEFAULT NULL,
                           p_coord_source_id NUMBER DEFAULT NULL,
                           p_reason VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
    v_user NUMBER := kl_security.require_role(p_token, 'FACILITY_MANAGER,HEALTH_OFFICER,ADMIN');
    v_f    facility%ROWTYPE;
    v_id   NUMBER;
  BEGIN
    kl_security.check_facility_access(v_user, p_facility_id);
    SELECT * INTO v_f FROM facility WHERE facility_id = p_facility_id;

    IF v_f.status = 'CLOSED' THEN
      RAISE_APPLICATION_ERROR(-20019, 'This facility is closed and cannot be changed.');
    END IF;
    IF p_name IS NULL AND p_admin1_id IS NULL AND p_type_id IS NULL AND p_ownership_id IS NULL
       AND p_lat IS NULL AND p_lon IS NULL AND p_coord_source_id IS NULL THEN
      RAISE_APPLICATION_ERROR(-20019, 'Nothing to change: give at least one new value.');
    END IF;
    IF p_admin1_id IS NOT NULL THEN
      kl_security.check_region_scope(v_user, p_admin1_id);
    END IF;
    check_no_pending(p_facility_id);

    -- check the facility as it would look after the change
    validate_facility(NVL(p_name, v_f.facility_name), NVL(p_admin1_id, v_f.admin1_id),
                      NVL(p_type_id, v_f.type_id), NVL(p_ownership_id, v_f.ownership_id),
                      CASE WHEN p_lat IS NOT NULL OR p_lon IS NOT NULL THEN p_lat ELSE v_f.latitude END,
                      CASE WHEN p_lat IS NOT NULL OR p_lon IS NOT NULL THEN p_lon ELSE v_f.longitude END,
                      NVL(p_coord_source_id, v_f.coord_source_id), p_facility_id);

    INSERT INTO change_request (request_type, facility_id, new_facility_name, new_admin1_id, new_type_id,
                                new_ownership_id, new_latitude, new_longitude, new_coord_source_id,
                                reason, requested_by)
    VALUES ('UPDATE_FACILITY', p_facility_id, kl_util.clean_text(p_name), p_admin1_id, p_type_id,
            p_ownership_id, p_lat, p_lon, p_coord_source_id, p_reason, v_user)
    RETURNING request_id INTO v_id;
    COMMIT;
    RETURN v_id;
  END request_update;

  FUNCTION request_closure (p_token VARCHAR2, p_facility_id NUMBER, p_reason VARCHAR2) RETURN NUMBER IS
    v_user   NUMBER := kl_security.require_role(p_token, 'FACILITY_MANAGER,HEALTH_OFFICER,ADMIN');
    v_status facility.status%TYPE;
    v_id     NUMBER;
  BEGIN
    kl_security.check_facility_access(v_user, p_facility_id);
    SELECT status INTO v_status FROM facility WHERE facility_id = p_facility_id;
    IF v_status = 'CLOSED' THEN
      RAISE_APPLICATION_ERROR(-20019, 'This facility is already closed.');
    END IF;
    IF TRIM(p_reason) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20016, 'A reason is required to close a facility.');
    END IF;
    check_no_pending(p_facility_id);

    INSERT INTO change_request (request_type, facility_id, reason, requested_by)
    VALUES ('CLOSE_FACILITY', p_facility_id, TRIM(p_reason), v_user)
    RETURNING request_id INTO v_id;
    COMMIT;
    RETURN v_id;
  END request_closure;

  /* ================= OFFICER ================= */

  PROCEDURE load_request_for_review (p_user NUMBER, p_request_id NUMBER, p_req OUT change_request%ROWTYPE) IS
  BEGIN
    BEGIN
      SELECT * INTO p_req FROM change_request WHERE request_id = p_request_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20020, 'Request #' || p_request_id || ' does not exist.');
    END;
    IF p_req.status <> 'PENDING' THEN
      RAISE_APPLICATION_ERROR(-20016, 'Request #' || p_request_id || ' was already '
        || LOWER(p_req.status) || ' and cannot be decided again.');
    END IF;
    IF p_req.requested_by = p_user THEN
      RAISE_APPLICATION_ERROR(-20015, 'You cannot approve or reject your own request (#' || p_request_id || ').');
    END IF;
    kl_security.check_region_scope(p_user,
      CASE WHEN p_req.facility_id IS NULL THEN p_req.new_admin1_id
           ELSE facility_admin1(p_req.facility_id) END);
  END load_request_for_review;

  PROCEDURE approve_request (p_token VARCHAR2, p_request_id NUMBER, p_comment VARCHAR2 DEFAULT NULL) IS
    v_user NUMBER := kl_security.require_role(p_token, 'HEALTH_OFFICER,ADMIN');
    v_req  change_request%ROWTYPE;
    v_f    facility%ROWTYPE;
  BEGIN
    load_request_for_review(v_user, p_request_id, v_req);

    -- the data may have changed since the request was made: check the rules again
    IF v_req.request_type = 'NEW_FACILITY' THEN
      validate_facility(v_req.new_facility_name, v_req.new_admin1_id, v_req.new_type_id,
                        v_req.new_ownership_id, v_req.new_latitude, v_req.new_longitude,
                        v_req.new_coord_source_id);
    ELSIF v_req.request_type = 'UPDATE_FACILITY' THEN
      SELECT * INTO v_f FROM facility WHERE facility_id = v_req.facility_id;
      IF v_f.status = 'CLOSED' THEN
        RAISE_APPLICATION_ERROR(-20019, 'The facility was closed since this request was made.');
      END IF;
      validate_facility(NVL(v_req.new_facility_name, v_f.facility_name),
                        NVL(v_req.new_admin1_id, v_f.admin1_id),
                        NVL(v_req.new_type_id, v_f.type_id),
                        NVL(v_req.new_ownership_id, v_f.ownership_id),
                        NVL(v_req.new_latitude, v_f.latitude), NVL(v_req.new_longitude, v_f.longitude),
                        NVL(v_req.new_coord_source_id, v_f.coord_source_id), v_req.facility_id);
    END IF;

    -- the BEFORE UPDATE trigger on CHANGE_REQUEST applies the change to FACILITY
    UPDATE change_request
    SET    status = 'APPROVED', reviewed_by = v_user, reviewed_at = CAST(SYSTIMESTAMP AS TIMESTAMP),
           review_comment = TRIM(p_comment)
    WHERE  request_id = p_request_id;
    COMMIT;
  END approve_request;

  PROCEDURE reject_request (p_token VARCHAR2, p_request_id NUMBER, p_comment VARCHAR2) IS
    v_user NUMBER := kl_security.require_role(p_token, 'HEALTH_OFFICER,ADMIN');
    v_req  change_request%ROWTYPE;
  BEGIN
    IF TRIM(p_comment) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20016, 'A reason is required to reject a request.');
    END IF;
    load_request_for_review(v_user, p_request_id, v_req);

    UPDATE change_request
    SET    status = 'REJECTED', reviewed_by = v_user, reviewed_at = CAST(SYSTIMESTAMP AS TIMESTAMP),
           review_comment = TRIM(p_comment)
    WHERE  request_id = p_request_id;
    COMMIT;
  END reject_request;

  PROCEDURE resolve_report (p_token VARCHAR2, p_report_id NUMBER, p_note VARCHAR2) IS
    v_user   NUMBER := kl_security.require_role(p_token, 'HEALTH_OFFICER,ADMIN');
    v_rep    citizen_report%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO v_rep FROM citizen_report WHERE report_id = p_report_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20020, 'Report #' || p_report_id || ' does not exist.');
    END;
    IF v_rep.status = 'RESOLVED' THEN
      RAISE_APPLICATION_ERROR(-20016, 'Report #' || p_report_id || ' is already resolved.');
    END IF;
    IF TRIM(p_note) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20016, 'Write what was done to resolve the report.');
    END IF;
    kl_security.check_region_scope(v_user, facility_admin1(v_rep.facility_id));

    UPDATE citizen_report
    SET    status = 'RESOLVED', resolved_by = v_user, resolved_at = CAST(SYSTIMESTAMP AS TIMESTAMP),
           resolution_note = TRIM(p_note)
    WHERE  report_id = p_report_id;
    COMMIT;
  END resolve_report;

  PROCEDURE acknowledge_alert (p_token VARCHAR2, p_alert_id NUMBER) IS
    v_user    NUMBER := kl_security.require_role(p_token, 'HEALTH_OFFICER,ADMIN');
    v_alert   alert%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO v_alert FROM alert WHERE alert_id = p_alert_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20020, 'Alert #' || p_alert_id || ' does not exist.');
    END;
    IF v_alert.status <> 'NEW' THEN
      RAISE_APPLICATION_ERROR(-20016, 'Alert #' || p_alert_id || ' was already ' || LOWER(v_alert.status) || '.');
    END IF;
    IF v_alert.facility_id IS NOT NULL THEN
      kl_security.check_region_scope(v_user, facility_admin1(v_alert.facility_id));
    ELSIF kl_security.role_of(v_user) <> 'ADMIN' THEN
      DECLARE v_ok NUMBER;
      BEGIN
        SELECT COUNT(*) INTO v_ok FROM user_scope WHERE user_id = v_user AND country_id = v_alert.country_id;
        IF v_ok = 0 THEN
          RAISE_APPLICATION_ERROR(-20005, 'This alert is about a country outside your area.');
        END IF;
      END;
    END IF;

    UPDATE alert SET status = 'ACKNOWLEDGED', acknowledged_by = v_user, acknowledged_at = CAST(SYSTIMESTAMP AS TIMESTAMP)
    WHERE alert_id = p_alert_id;
    COMMIT;
  END acknowledge_alert;

  FUNCTION list_pending_requests (p_token VARCHAR2) RETURN SYS_REFCURSOR IS
    v_user NUMBER := kl_security.require_role(p_token, 'HEALTH_OFFICER,ADMIN');
    v_admin NUMBER := CASE WHEN kl_security.role_of(v_user) = 'ADMIN' THEN 1 ELSE 0 END;
    c SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT r.request_id, r.request_type, r.facility_id,
             NVL(f.facility_name, r.new_facility_name) AS facility_name,
             a.admin1_name AS region, co.country_name AS country,
             r.reason, u.full_name AS requested_by, r.requested_at
      FROM   change_request r
      LEFT   JOIN facility f   ON f.facility_id = r.facility_id
      JOIN   admin1_region a   ON a.admin1_id = NVL(f.admin1_id, r.new_admin1_id)
      JOIN   country co        ON co.country_id = a.country_id
      JOIN   app_user u        ON u.user_id = r.requested_by
      WHERE  r.status = 'PENDING'
      AND   (v_admin = 1 OR EXISTS (SELECT 1 FROM user_scope s
                                    WHERE s.user_id = v_user AND s.country_id = a.country_id
                                    AND (s.admin1_id IS NULL OR s.admin1_id = a.admin1_id)))
      ORDER  BY r.requested_at;
    RETURN c;
  END list_pending_requests;

  FUNCTION list_open_reports (p_token VARCHAR2) RETURN SYS_REFCURSOR IS
    v_user NUMBER := kl_security.require_role(p_token, 'HEALTH_OFFICER,ADMIN');
    v_admin NUMBER := CASE WHEN kl_security.role_of(v_user) = 'ADMIN' THEN 1 ELSE 0 END;
    c SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT r.report_id, r.facility_id, f.facility_name, a.admin1_name AS region,
             co.country_name AS country, r.report_type, r.details, r.channel,
             r.status, r.created_at, r.due_at,
             CASE WHEN r.due_at < CAST(SYSTIMESTAMP AS TIMESTAMP) THEN 'OVERDUE' ELSE 'ON TIME' END AS timeliness
      FROM   citizen_report r
      JOIN   facility f       ON f.facility_id = r.facility_id
      JOIN   admin1_region a  ON a.admin1_id = f.admin1_id
      JOIN   country co       ON co.country_id = a.country_id
      WHERE  r.status IN ('OPEN', 'ESCALATED')
      AND   (v_admin = 1 OR EXISTS (SELECT 1 FROM user_scope s
                                    WHERE s.user_id = v_user AND s.country_id = a.country_id
                                    AND (s.admin1_id IS NULL OR s.admin1_id = a.admin1_id)))
      ORDER  BY r.due_at;
    RETURN c;
  END list_open_reports;

  FUNCTION list_alerts (p_token VARCHAR2) RETURN SYS_REFCURSOR IS
    v_user NUMBER := kl_security.require_role(p_token, 'HEALTH_OFFICER,ADMIN');
    v_admin NUMBER := CASE WHEN kl_security.role_of(v_user) = 'ADMIN' THEN 1 ELSE 0 END;
    c SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT al.alert_id, al.alert_type, al.severity, al.message, al.status, al.created_at,
             al.facility_id, f.facility_name, NVL(co.country_name, co2.country_name) AS country
      FROM   alert al
      LEFT   JOIN facility f       ON f.facility_id = al.facility_id
      LEFT   JOIN admin1_region a  ON a.admin1_id = f.admin1_id
      LEFT   JOIN country co       ON co.country_id = a.country_id
      LEFT   JOIN country co2      ON co2.country_id = al.country_id
      WHERE  al.status = 'NEW'
      AND   (v_admin = 1 OR EXISTS (SELECT 1 FROM user_scope s
                                    WHERE s.user_id = v_user
                                    AND s.country_id = NVL(a.country_id, al.country_id)
                                    AND (s.admin1_id IS NULL OR s.admin1_id = a.admin1_id)))
      ORDER  BY CASE al.severity WHEN 'HIGH' THEN 1 WHEN 'MEDIUM' THEN 2 ELSE 3 END, al.created_at;
    RETURN c;
  END list_alerts;

  /* ================= ADMIN ================= */

  PROCEDURE add_facility_type (p_token VARCHAR2, p_country_id NUMBER, p_type_name VARCHAR2) IS
    v_user NUMBER := kl_security.require_role(p_token, 'ADMIN');
    v_name VARCHAR2(200 CHAR) := kl_util.clean_text(p_type_name);
    v_n    NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_n FROM country WHERE country_id = p_country_id;
    IF v_n = 0 THEN
      RAISE_APPLICATION_ERROR(-20020, 'Country ' || p_country_id || ' does not exist.');
    END IF;
    IF v_name IS NULL OR LENGTH(v_name) > 50 THEN
      RAISE_APPLICATION_ERROR(-20019, 'The type name is required (at most 50 characters).');
    END IF;
    INSERT INTO facility_type (country_id, type_name, level_group)
    VALUES (p_country_id, v_name, kl_util.level_group(v_name));
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      RAISE_APPLICATION_ERROR(-20013, 'This country already has the type "' || v_name || '".');
  END add_facility_type;

  PROCEDURE run_load (p_token VARCHAR2) IS
    v_user NUMBER := kl_security.require_role(p_token, 'ADMIN');
  BEGIN
    kl_load.load_facilities(p_run_by => v_user);
  END run_load;

  /* ================= SCHEDULED JOBS ================= */

  -- Rule 8: reports not resolved in time are escalated (a trigger creates the alert)
  PROCEDURE escalate_overdue_reports IS
  BEGIN
    kl_ctx.set_user(NULL);
    UPDATE citizen_report SET status = 'ESCALATED'
    WHERE  status = 'OPEN' AND due_at < CAST(SYSTIMESTAMP AS TIMESTAMP);
    COMMIT;
  END escalate_overdue_reports;

  -- Rule 7: one alert per facility whose services were not confirmed for N days
  PROCEDURE flag_expired_services IS
    v_days NUMBER := kl_util.setting('SERVICE_EXPIRY_DAYS');
  BEGIN
    INSERT INTO alert (alert_type, severity, facility_id, message)
    SELECT 'SERVICE_EXPIRED', 'LOW', fs.facility_id,
           SUBSTR(MAX(f.facility_name) || ': ' || COUNT(*) || ' service(s) not confirmed for more than '
                  || v_days || ' days.', 1, 400)
    FROM   facility_service fs JOIN facility f ON f.facility_id = fs.facility_id
    WHERE  fs.confirmed_on < TRUNC(SYSDATE) - v_days
    AND    f.status <> 'CLOSED'
    AND    NOT EXISTS (SELECT 1 FROM alert al
                       WHERE al.facility_id = fs.facility_id
                       AND al.alert_type = 'SERVICE_EXPIRED' AND al.status = 'NEW')
    GROUP  BY fs.facility_id;
    COMMIT;
  END flag_expired_services;

END kl_app;
/

SHOW ERRORS PACKAGE BODY kl_app
