-- Rule 6: analysis uses de-identified, permission-gated views. Identifiable views are gated by role.
-- Each view filters with pkg_security.* so an unauthenticated / unauthorised session sees ZERO rows.

-- ===== Public UNHCR aggregates (no personal data) =====
CREATE OR REPLACE VIEW v_an_population_by_type AS
SELECT p.data_year, ca.iso3_code AS asylum_iso3, ca.country_name AS asylum_country, ca.is_great_lakes,
       p.population_type, SUM(p.population_value) AS total_population
  FROM unhcr_population p JOIN countries ca ON ca.country_id = p.coa_country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1
 GROUP BY p.data_year, ca.iso3_code, ca.country_name, ca.is_great_lakes, p.population_type;

-- "Displaced" = refugees (REF) + asylum-seekers (ASY) + IDPs (IDP) + other people in need of international protection (OIP).
-- Returnees, stateless, others of concern and host-community figures are reported separately, not added here.
CREATE OR REPLACE VIEW v_an_population_by_country AS
SELECT data_year, asylum_iso3, asylum_country, is_great_lakes, SUM(total_population) AS total_displaced
  FROM v_an_population_by_type
 WHERE population_type IN ('REF','ASY','IDP','OIP')
 GROUP BY data_year, asylum_iso3, asylum_country, is_great_lakes;

CREATE OR REPLACE VIEW v_an_origin_by_asylum AS
SELECT p.data_year, ca.iso3_code AS asylum_iso3, ca.country_name AS asylum_country,
       co.iso3_code AS origin_iso3, co.country_name AS origin_country, SUM(p.population_value) AS total_population
  FROM unhcr_population p
  JOIN countries ca ON ca.country_id = p.coa_country_id
  JOIN countries co ON co.country_id = p.coo_country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1
 GROUP BY p.data_year, ca.iso3_code, ca.country_name, co.iso3_code, co.country_name;

-- ===== De-identified operational aggregates (no beneficiary identifiers) =====
CREATE OR REPLACE VIEW v_an_requests_summary AS
SELECT ac.category_code, ac.category_name, ac.pillar, c.iso3_code AS country_iso3, rg.region_name,
       ar.period_code, ar.status, COUNT(*) AS request_count
  FROM assistance_requests ar
  JOIN assistance_categories ac ON ac.category_id = ar.category_id
  JOIN service_locations sl ON sl.location_id = ar.location_id
  JOIN regions rg ON rg.region_id = sl.region_id
  JOIN countries c ON c.country_id = rg.country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1 AND pkg_security.in_scope_location(ar.location_id) = 1
 GROUP BY ac.category_code, ac.category_name, ac.pillar, c.iso3_code, rg.region_name, ar.period_code, ar.status;

CREATE OR REPLACE VIEW v_an_activities_summary AS
SELECT o.org_name, ac.category_name, ac.pillar, c.iso3_code AS country_iso3, rg.region_name, sl.location_name,
       a.period_code, COUNT(*) AS activity_count, SUM(a.participants) AS participants
  FROM humanitarian_activities a
  JOIN organisations o ON o.org_id = a.org_id
  JOIN assistance_categories ac ON ac.category_id = a.category_id
  JOIN service_locations sl ON sl.location_id = a.location_id
  JOIN regions rg ON rg.region_id = sl.region_id
  JOIN countries c ON c.country_id = rg.country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1 AND pkg_security.in_scope_location(a.location_id) = 1
 GROUP BY o.org_name, ac.category_name, ac.pillar, c.iso3_code, rg.region_name, sl.location_name, a.period_code;

CREATE OR REPLACE VIEW v_an_unmet_by_region AS
SELECT c.iso3_code AS country_iso3, rg.region_name,
       COUNT(*) AS total_requests,
       COUNT(CASE WHEN ar.status IN ('PENDING','IN_PROGRESS') THEN 1 END) AS unmet_requests,
       ROUND(100 * COUNT(CASE WHEN ar.status IN ('PENDING','IN_PROGRESS') THEN 1 END) / COUNT(*), 1) AS unmet_pct
  FROM assistance_requests ar
  JOIN service_locations sl ON sl.location_id = ar.location_id
  JOIN regions rg ON rg.region_id = sl.region_id
  JOIN countries c ON c.country_id = rg.country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1 AND pkg_security.in_scope_location(ar.location_id) = 1
 GROUP BY c.iso3_code, rg.region_name;

CREATE OR REPLACE VIEW v_an_health_needs_summary AS
SELECT c.iso3_code AS country_iso3, rg.region_name, sl.location_name, ac.category_name, hn.severity, COUNT(*) AS need_count
  FROM health_needs hn
  JOIN assistance_categories ac ON ac.category_id = hn.category_id
  JOIN service_locations sl ON sl.location_id = hn.location_id
  JOIN regions rg ON rg.region_id = sl.region_id
  JOIN countries c ON c.country_id = rg.country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1 AND pkg_security.in_scope_location(hn.location_id) = 1
 GROUP BY c.iso3_code, rg.region_name, sl.location_name, ac.category_name, hn.severity;

CREATE OR REPLACE VIEW v_an_location_needs AS      -- Q3: recorded health + social needs per location
SELECT country_iso3, region_name, location_name, SUM(need_count) AS recorded_needs, 'HEALTH' AS pillar
  FROM v_an_health_needs_summary GROUP BY country_iso3, region_name, location_name
UNION ALL
SELECT c.iso3_code, rg.region_name, sl.location_name, COUNT(*), 'SOCIAL'
  FROM assistance_requests ar
  JOIN service_locations sl ON sl.location_id = ar.location_id
  JOIN regions rg ON rg.region_id = sl.region_id
  JOIN countries c ON c.country_id = rg.country_id
 WHERE (SELECT pkg_security.can_read_analytics FROM dual) = 1 AND pkg_security.in_scope_location(ar.location_id) = 1
 GROUP BY c.iso3_code, rg.region_name, sl.location_name;

-- ===== Identifiable, role-gated views =====
CREATE OR REPLACE VIEW v_med_health_needs AS      -- Medical Officer only (HEALTH_READ)
SELECT hn.need_id, b.beneficiary_code, ac.category_name, sl.location_name, hn.severity, hn.status, hn.clinical_note, hn.recorded_on
  FROM health_needs hn
  JOIN beneficiaries b ON b.beneficiary_id = hn.beneficiary_id
  JOIN assistance_categories ac ON ac.category_id = hn.category_id
  JOIN service_locations sl ON sl.location_id = hn.location_id
 WHERE (SELECT pkg_security.can_read_medical FROM dual) = 1 AND pkg_security.in_scope_location(hn.location_id) = 1;

CREATE OR REPLACE VIEW v_med_referrals AS
SELECT r.referral_id, r.need_id, b.beneficiary_code, ff.facility_name AS from_facility, tf.facility_name AS to_facility,
       r.referral_date, r.status, r.outcome, r.closing_date
  FROM medical_referrals r
  JOIN health_needs hn ON hn.need_id = r.need_id
  JOIN beneficiaries b ON b.beneficiary_id = hn.beneficiary_id
  LEFT JOIN medical_facilities ff ON ff.facility_id = r.from_facility
  JOIN medical_facilities tf ON tf.facility_id = r.to_facility
 WHERE (SELECT pkg_security.can_read_medical FROM dual) = 1 AND pkg_security.in_scope_location(hn.location_id) = 1;

CREATE OR REPLACE VIEW v_social_requests AS       -- Social Worker / Coordinator (SOCIAL_READ); NO medical columns
SELECT ar.request_id, b.beneficiary_code, ac.category_name, p.programme_name, sl.location_name,
       ar.request_date, ar.urgency, ar.status
  FROM assistance_requests ar
  JOIN beneficiaries b ON b.beneficiary_id = ar.beneficiary_id
  JOIN assistance_categories ac ON ac.category_id = ar.category_id
  JOIN programmes p ON p.programme_id = ar.programme_id
  JOIN service_locations sl ON sl.location_id = ar.location_id
 WHERE (SELECT pkg_security.can_read_social FROM dual) = 1 AND pkg_security.in_scope_location(ar.location_id) = 1;

CREATE OR REPLACE VIEW v_social_distributions AS
SELECT d.distribution_id, d.request_id, b.beneficiary_code, ac.category_name, d.period_code,
       d.quantity, u.unit_code, d.is_exception, d.exception_reason, d.distribution_date
  FROM assistance_distributions d
  JOIN beneficiaries b ON b.beneficiary_id = d.beneficiary_id
  JOIN assistance_categories ac ON ac.category_id = d.category_id
  JOIN measurement_units u ON u.unit_id = d.unit_id
 WHERE (SELECT pkg_security.can_read_social FROM dual) = 1 AND pkg_security.in_scope_location(d.location_id) = 1;

CREATE OR REPLACE VIEW v_regional_alerts AS
SELECT n.notification_id, c.iso3_code AS country_iso3, rg.region_name, n.alert_type, n.message,
       n.threshold_value, n.actual_value, n.created_on, n.is_read
  FROM notifications n JOIN regions rg ON rg.region_id = n.region_id JOIN countries c ON c.country_id = rg.country_id
 WHERE (SELECT pkg_security.perm_flag('REGION_REPORT') FROM dual) = 1 AND pkg_security.in_scope_country(rg.country_id) = 1;

CREATE OR REPLACE VIEW v_audit_history AS
SELECT audit_id, table_name, operation, record_key, app_user_id, db_user, event_date, old_values, new_values
  FROM audit_log WHERE (SELECT pkg_security.perm_flag('AUDIT_READ') FROM dual) = 1;
