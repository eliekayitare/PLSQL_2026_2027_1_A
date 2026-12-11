/* =====================================================================
   Kliniki360 - 12_kl_web.sql
   What the website needs on top of KL_APP:
     * KL_WEB  - read actions for staff screens. Each one starts with
                 kl_security.require_role, so staff data is never readable
                 without a valid session and the right role (rule 4).
     * V_LK_*  - public lookup lists for the website's drop-down menus
                 (countries, regions, types, owners, sources, services).

   The website connects as KLINIKI_WEB (created by 13_web_user.sql), which
   can only EXECUTE the packages and SELECT the public views - never touch
   a table directly.
   ===================================================================== */

SET DEFINE OFF

/* ---------- lookup lists (public reference data) ---------- */
CREATE OR REPLACE VIEW v_lk_countries AS
SELECT country_id, country_name FROM country;

CREATE OR REPLACE VIEW v_lk_regions AS
SELECT admin1_id, country_id, admin1_name FROM admin1_region;

CREATE OR REPLACE VIEW v_lk_types AS
SELECT type_id, country_id, type_name, level_group FROM facility_type;

CREATE OR REPLACE VIEW v_lk_ownership AS
SELECT ownership_id, ownership_code, ownership_name FROM ownership_type;

CREATE OR REPLACE VIEW v_lk_coord_sources AS
SELECT coord_source_id, source_name, accuracy_rank FROM coordinate_source;

CREATE OR REPLACE VIEW v_lk_services AS
SELECT service_id, service_name FROM service;

/* ---------- KL_WEB ---------- */
CREATE OR REPLACE PACKAGE kl_web AS
  -- who is logged in (any active staff session)
  FUNCTION whoami          (p_token VARCHAR2) RETURN SYS_REFCURSOR;
  -- profile page: account details, previous login and the current session
  FUNCTION my_profile      (p_token VARCHAR2) RETURN SYS_REFCURSOR;
  -- requests made by the logged-in user, with their decision
  FUNCTION my_requests     (p_token VARCHAR2) RETURN SYS_REFCURSOR;
  -- status history of one facility (staff with access to it)
  FUNCTION facility_history (p_token VARCHAR2, p_facility_id NUMBER) RETURN SYS_REFCURSOR;
  -- pending requests / open reports / new alerts per country (officers: their countries)
  FUNCTION workload        (p_token VARCHAR2) RETURN SYS_REFCURSOR;
  -- ADMIN only
  FUNCTION list_users      (p_token VARCHAR2) RETURN SYS_REFCURSOR;
  FUNCTION recent_audit    (p_token VARCHAR2, p_rows NUMBER DEFAULT 50) RETURN SYS_REFCURSOR;
  FUNCTION load_report     (p_token VARCHAR2) RETURN SYS_REFCURSOR;
  FUNCTION load_rejects    (p_token VARCHAR2) RETURN SYS_REFCURSOR;
END kl_web;
/

CREATE OR REPLACE PACKAGE BODY kl_web AS

  FUNCTION whoami (p_token VARCHAR2) RETURN SYS_REFCURSOR IS
    v_user NUMBER := kl_security.require_role(p_token, NULL);
    c SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT u.user_id, u.username, u.full_name, r.role_code, u.facility_id, f.facility_name,
             (SELECT LISTAGG(co.country_name || NVL2(a.admin1_name, ' / ' || a.admin1_name, ''), ', ')
                     WITHIN GROUP (ORDER BY co.country_name)
              FROM   user_scope s
              JOIN   country co ON co.country_id = s.country_id
              LEFT   JOIN admin1_region a ON a.admin1_id = s.admin1_id
              WHERE  s.user_id = u.user_id) AS area
      FROM   app_user u
      JOIN   app_role r      ON r.role_id = u.role_id
      LEFT   JOIN facility f ON f.facility_id = u.facility_id
      WHERE  u.user_id = v_user;
    RETURN c;
  END whoami;

  FUNCTION my_profile (p_token VARCHAR2) RETURN SYS_REFCURSOR IS
    v_user NUMBER := kl_security.require_role(p_token, NULL);
    c SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT u.username, u.full_name, u.email, u.phone_number, r.role_code, r.role_name,
             f.facility_name, u.is_active, u.created_at,
             (SELECT LISTAGG(co.country_name || NVL2(a.admin1_name, ' / ' || a.admin1_name, ''), ', ')
                     WITHIN GROUP (ORDER BY co.country_name)
              FROM   user_scope s
              JOIN   country co ON co.country_id = s.country_id
              LEFT   JOIN admin1_region a ON a.admin1_id = s.admin1_id
              WHERE  s.user_id = u.user_id) AS area,
             (SELECT action_at FROM audit_log
              WHERE  app_user_id = u.user_id AND action = 'LOGIN'
              ORDER  BY action_at DESC OFFSET 1 ROWS FETCH NEXT 1 ROWS ONLY) AS previous_login,
             (SELECT COUNT(*) FROM audit_log
              WHERE  app_user_id = u.user_id AND action = 'LOGIN'
              AND    action_at > CAST(SYSTIMESTAMP AS TIMESTAMP) - INTERVAL '30' DAY) AS logins_30_days,
             (SELECT COUNT(*) FROM audit_log
              WHERE  app_user_id = u.user_id AND action NOT IN ('LOGIN', 'LOGOUT', 'LOGIN_FAILED')) AS changes_made,
             (SELECT expires_at FROM user_session WHERE session_token = p_token) AS session_expires
      FROM   app_user u
      JOIN   app_role r      ON r.role_id = u.role_id
      LEFT   JOIN facility f ON f.facility_id = u.facility_id
      WHERE  u.user_id = v_user;
    RETURN c;
  END my_profile;

  FUNCTION my_requests (p_token VARCHAR2) RETURN SYS_REFCURSOR IS
    v_user NUMBER := kl_security.require_role(p_token, 'FACILITY_MANAGER,HEALTH_OFFICER,ADMIN');
    c SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT r.request_id, r.request_type, r.facility_id,
             NVL(f.facility_name, r.new_facility_name) AS facility_name,
             r.status, r.requested_at, rv.full_name AS reviewed_by, r.reviewed_at, r.review_comment
      FROM   change_request r
      LEFT   JOIN facility f  ON f.facility_id = r.facility_id
      LEFT   JOIN app_user rv ON rv.user_id = r.reviewed_by
      WHERE  r.requested_by = v_user
      ORDER  BY r.request_id DESC;
    RETURN c;
  END my_requests;

  FUNCTION facility_history (p_token VARCHAR2, p_facility_id NUMBER) RETURN SYS_REFCURSOR IS
    v_user NUMBER := kl_security.require_role(p_token, 'FACILITY_MANAGER,HEALTH_OFFICER,ADMIN');
    c SYS_REFCURSOR;
  BEGIN
    kl_security.check_facility_access(v_user, p_facility_id);
    OPEN c FOR
      SELECT h.changed_at, h.old_status, h.new_status, u.username AS changed_by, h.reason
      FROM   facility_status_history h
      LEFT   JOIN app_user u ON u.user_id = h.changed_by
      WHERE  h.facility_id = p_facility_id
      ORDER  BY h.history_id DESC;
    RETURN c;
  END facility_history;

  FUNCTION workload (p_token VARCHAR2) RETURN SYS_REFCURSOR IS
    v_user  NUMBER := kl_security.require_role(p_token, 'HEALTH_OFFICER,ADMIN');
    v_admin NUMBER := CASE WHEN kl_security.role_of(v_user) = 'ADMIN' THEN 1 ELSE 0 END;
    c SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT w.*
      FROM   v_q7_workload w
      JOIN   country co ON co.country_name = w.country
      WHERE  (v_admin = 1 OR EXISTS (SELECT 1 FROM user_scope s
                                     WHERE s.user_id = v_user AND s.country_id = co.country_id))
      AND    (w.pending_requests + w.open_reports + w.new_alerts > 0 OR v_admin = 0)
      ORDER  BY w.pending_requests + w.open_reports + w.new_alerts DESC, w.country;
    RETURN c;
  END workload;

  FUNCTION list_users (p_token VARCHAR2) RETURN SYS_REFCURSOR IS
    v_user NUMBER := kl_security.require_role(p_token, 'ADMIN');
    c SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT u.user_id, u.username, u.full_name, r.role_code, u.is_active,
             f.facility_name,
             (SELECT LISTAGG(co.country_name || NVL2(a.admin1_name, ' / ' || a.admin1_name, ''), ', ')
                     WITHIN GROUP (ORDER BY co.country_name)
              FROM user_scope s JOIN country co ON co.country_id = s.country_id
              LEFT JOIN admin1_region a ON a.admin1_id = s.admin1_id
              WHERE s.user_id = u.user_id) AS area,
             u.locked_until, u.created_at
      FROM   app_user u
      JOIN   app_role r      ON r.role_id = u.role_id
      LEFT   JOIN facility f ON f.facility_id = u.facility_id
      ORDER  BY u.user_id;
    RETURN c;
  END list_users;

  FUNCTION recent_audit (p_token VARCHAR2, p_rows NUMBER DEFAULT 50) RETURN SYS_REFCURSOR IS
    v_user NUMBER := kl_security.require_role(p_token, 'ADMIN');
    v_rows NUMBER := LEAST(GREATEST(NVL(p_rows, 50), 1), 500);
    c SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT a.audit_id, a.action_at, NVL(u.username, '(system / public)') AS who,
             a.table_name, a.record_id, a.action, a.old_values, a.new_values
      FROM   audit_log a LEFT JOIN app_user u ON u.user_id = a.app_user_id
      ORDER  BY a.audit_id DESC
      FETCH FIRST v_rows ROWS ONLY;
    RETURN c;
  END recent_audit;

  FUNCTION load_report (p_token VARCHAR2) RETURN SYS_REFCURSOR IS
    v_user NUMBER := kl_security.require_role(p_token, 'ADMIN');
    c SYS_REFCURSOR;
  BEGIN
    OPEN c FOR SELECT * FROM v_load_summary ORDER BY load_run_id DESC;
    RETURN c;
  END load_report;

  FUNCTION load_rejects (p_token VARCHAR2) RETURN SYS_REFCURSOR IS
    v_user NUMBER := kl_security.require_role(p_token, 'ADMIN');
    c SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT r.load_run_id, r.source_row_no, r.reason_code, r.reason_text, r.raw_row
      FROM   rejected_row r
      ORDER  BY r.load_run_id DESC, r.source_row_no;
    RETURN c;
  END load_rejects;

END kl_web;
/

SHOW ERRORS PACKAGE BODY kl_web
