/* =====================================================================
   Kliniki360 - 10_views.sql
   Views that answer the questions of the proposal (project rule 7), and
   the read-only views given to the AI account KLINIKI_AI (rule 9).

   Proposal question                                      Answered by
   -----------------------------------------------------  ----------------------------------
   Q1 Nearest open facilities / hospital to me .......... kl_app.find_nearest (needs a location)
   Q2 Facilities per country and region, by type ........ V_Q2_FACILITIES_BY_REGION,
                                                          V_COUNTRY_SUMMARY
   Q3 Regions with no hospital at all ................... V_Q3_REGIONS_WITHOUT_HOSPITAL
   Q4 Who runs the facilities (ownership share) ......... V_Q4_OWNERSHIP_MIX
   Q5 Missing or low-accuracy coordinates ............... V_Q5_LOCATION_QUALITY
   Q6 Facilities offering a service, last confirmed ..... V_Q6_FACILITY_SERVICES
   Q7 Pending requests and reports, overdue ............. V_Q7_WORKLOAD          (staff only)
   Q8 Facilities opened or closed in a period ........... V_Q8_STATUS_CHANGES
   ===================================================================== */

SET DEFINE OFF

/* ---------- All facilities, public columns only (no user data) ---------- */
CREATE OR REPLACE VIEW v_public_facility AS
SELECT f.facility_id,
       f.facility_name,
       t.type_name       AS facility_type,
       t.level_group,
       a.admin1_name     AS region,
       c.country_name    AS country,
       o.ownership_name  AS ownership,
       f.status,
       f.location_status,
       f.latitude,
       f.longitude,
       cs.source_name    AS coordinate_source
FROM   facility f
JOIN   facility_type t      ON t.type_id = f.type_id
JOIN   admin1_region a      ON a.admin1_id = f.admin1_id
JOIN   country c            ON c.country_id = a.country_id
JOIN   ownership_type o     ON o.ownership_id = f.ownership_id
LEFT   JOIN coordinate_source cs ON cs.coord_source_id = f.coord_source_id;

/* ---------- Q2: one row per country, by care level ---------- */
CREATE OR REPLACE VIEW v_country_summary AS
SELECT c.country_id,
       c.country_name AS country,
       COUNT(f.facility_id)                                              AS facilities,
       COUNT(CASE WHEN t.level_group = 'HOSPITAL'      THEN 1 END)       AS hospitals,
       COUNT(CASE WHEN t.level_group = 'HEALTH_CENTRE' THEN 1 END)       AS health_centres,
       COUNT(CASE WHEN t.level_group = 'HEALTH_POST'   THEN 1 END)       AS health_posts,
       COUNT(CASE WHEN t.level_group = 'CLINIC'        THEN 1 END)       AS clinics,
       COUNT(CASE WHEN t.level_group = 'OTHER'         THEN 1 END)       AS other_level,
       COUNT(DISTINCT a.admin1_id)                                       AS regions,
       COUNT(CASE WHEN f.location_status = 'MISSING' THEN 1 END)         AS missing_location,
       COUNT(CASE WHEN o.ownership_code  = 'UNKNOWN' THEN 1 END)         AS unknown_owner
FROM   country c
JOIN   admin1_region a   ON a.country_id = c.country_id
JOIN   facility f        ON f.admin1_id = a.admin1_id AND f.status <> 'CLOSED'
JOIN   facility_type t   ON t.type_id = f.type_id
JOIN   ownership_type o  ON o.ownership_id = f.ownership_id
GROUP  BY c.country_id, c.country_name;

/* ---------- Q2: per region and care level ---------- */
CREATE OR REPLACE VIEW v_q2_facilities_by_region AS
SELECT c.country_name AS country,
       a.admin1_name  AS region,
       t.level_group,
       COUNT(*)       AS facilities
FROM   facility f
JOIN   admin1_region a ON a.admin1_id = f.admin1_id
JOIN   country c       ON c.country_id = a.country_id
JOIN   facility_type t ON t.type_id = f.type_id
WHERE  f.status <> 'CLOSED'
GROUP  BY c.country_name, a.admin1_name, t.level_group;

/* ---------- Q3: regions with no open hospital ---------- */
CREATE OR REPLACE VIEW v_q3_regions_without_hospital AS
SELECT c.country_name AS country,
       a.admin1_name  AS region,
       (SELECT COUNT(*) FROM facility f
        WHERE f.admin1_id = a.admin1_id AND f.status <> 'CLOSED') AS facilities_in_region
FROM   admin1_region a
JOIN   country c ON c.country_id = a.country_id
WHERE  NOT EXISTS (SELECT 1
                   FROM   facility f JOIN facility_type t ON t.type_id = f.type_id
                   WHERE  f.admin1_id = a.admin1_id
                   AND    t.level_group = 'HOSPITAL'
                   AND    f.status <> 'CLOSED');

/* ---------- Q4: ownership share per country ---------- */
CREATE OR REPLACE VIEW v_q4_ownership_mix AS
SELECT country, ownership, facilities,
       ROUND(100 * RATIO_TO_REPORT(facilities) OVER (PARTITION BY country), 1) AS pct_of_country
FROM (
  SELECT c.country_name AS country, o.ownership_name AS ownership, COUNT(*) AS facilities
  FROM   facility f
  JOIN   admin1_region a  ON a.admin1_id = f.admin1_id
  JOIN   country c        ON c.country_id = a.country_id
  JOIN   ownership_type o ON o.ownership_id = f.ownership_id
  WHERE  f.status <> 'CLOSED'
  GROUP  BY c.country_name, o.ownership_name
);

/* ---------- Q5: location quality per country ---------- */
CREATE OR REPLACE VIEW v_q5_location_quality AS
SELECT c.country_name AS country,
       COUNT(*) AS facilities,
       COUNT(CASE WHEN f.location_status = 'MISSING' THEN 1 END) AS missing,
       COUNT(CASE WHEN f.location_status = 'SUSPECT' THEN 1 END) AS suspect,
       COUNT(CASE WHEN f.location_status = 'OK' AND cs.accuracy_rank >= 4 THEN 1 END) AS low_accuracy_source,
       ROUND(100 * COUNT(CASE WHEN f.location_status <> 'OK'
                                OR cs.accuracy_rank >= 4 THEN 1 END) / COUNT(*), 1) AS pct_needing_check
FROM   facility f
JOIN   admin1_region a      ON a.admin1_id = f.admin1_id
JOIN   country c            ON c.country_id = a.country_id
LEFT   JOIN coordinate_source cs ON cs.coord_source_id = f.coord_source_id
WHERE  f.status <> 'CLOSED'
GROUP  BY c.country_name;

/* ---------- Q6: services, with confirmation status (rule 7) ---------- */
CREATE OR REPLACE VIEW v_q6_facility_services AS
SELECT pf.facility_id, pf.facility_name, pf.facility_type, pf.region, pf.country, pf.status,
       s.service_name,
       fs.confirmed_on,
       CASE WHEN fs.confirmed_on >= TRUNC(SYSDATE) - (SELECT setting_value FROM app_setting
                                                      WHERE setting_key = 'SERVICE_EXPIRY_DAYS')
            THEN 'CONFIRMED' ELSE 'NOT RECENTLY CONFIRMED' END AS service_status
FROM   facility_service fs
JOIN   service s           ON s.service_id = fs.service_id
JOIN   v_public_facility pf ON pf.facility_id = fs.facility_id;

/* ---------- Q7: staff workload per country (not given to the AI) ---------- */
CREATE OR REPLACE VIEW v_q7_workload AS
SELECT c.country_name AS country,
       (SELECT COUNT(*) FROM change_request r
        LEFT JOIN facility f2 ON f2.facility_id = r.facility_id
        JOIN admin1_region a2 ON a2.admin1_id = NVL(f2.admin1_id, r.new_admin1_id)
        WHERE r.status = 'PENDING' AND a2.country_id = c.country_id)               AS pending_requests,
       (SELECT COUNT(*) FROM citizen_report cr
        JOIN facility f3 ON f3.facility_id = cr.facility_id
        JOIN admin1_region a3 ON a3.admin1_id = f3.admin1_id
        WHERE cr.status IN ('OPEN','ESCALATED') AND a3.country_id = c.country_id)  AS open_reports,
       (SELECT COUNT(*) FROM citizen_report cr
        JOIN facility f4 ON f4.facility_id = cr.facility_id
        JOIN admin1_region a4 ON a4.admin1_id = f4.admin1_id
        WHERE cr.status IN ('OPEN','ESCALATED') AND cr.due_at < CAST(SYSTIMESTAMP AS TIMESTAMP)
        AND a4.country_id = c.country_id)                                          AS overdue_reports,
       (SELECT COUNT(*) FROM alert al
        LEFT JOIN facility f5 ON f5.facility_id = al.facility_id
        LEFT JOIN admin1_region a5 ON a5.admin1_id = f5.admin1_id
        WHERE al.status = 'NEW' AND NVL(a5.country_id, al.country_id) = c.country_id) AS new_alerts
FROM   country c;

/* ---------- Q8: facilities opened / closed / reopened, by date ---------- */
CREATE OR REPLACE VIEW v_q8_status_changes AS
SELECT TRUNC(h.changed_at) AS change_date,
       c.country_name      AS country,
       a.admin1_name       AS region,
       f.facility_name,
       h.old_status,
       h.new_status,
       CASE WHEN h.old_status IS NULL          THEN 'OPENED'
            WHEN h.new_status = 'CLOSED'       THEN 'CLOSED'
            WHEN h.new_status = 'TEMP_CLOSED'  THEN 'TEMPORARILY CLOSED'
            WHEN h.new_status = 'UNDER_REVIEW' THEN 'UNDER REVIEW'
            WHEN h.new_status = 'OPEN'         THEN 'REOPENED'
       END AS change_kind,
       h.reason
FROM   facility_status_history h
JOIN   facility f      ON f.facility_id = h.facility_id
JOIN   admin1_region a ON a.admin1_id = f.admin1_id
JOIN   country c       ON c.country_id = a.country_id;

/* ---------- Prediction results (filled by kl_forecast, 15_population_forecast.sql) ---------- */
CREATE OR REPLACE VIEW v_coverage_forecast AS
SELECT c.country_name AS country, cf.target_year, cf.method, cf.predicted_population,
       cf.facility_count, cf.facilities_per_10k, cf.backtest_mape, cf.is_chosen
FROM   coverage_forecast cf JOIN country c ON c.country_id = cf.country_id;

/* =====================================================================
   AI ACCESS (rule 9): KLINIKI_AI can only SELECT these views.
   No table, no package, no staff or citizen data.
   ===================================================================== */
GRANT SELECT ON v_public_facility             TO kliniki_ai;
GRANT SELECT ON v_country_summary             TO kliniki_ai;
GRANT SELECT ON v_q2_facilities_by_region     TO kliniki_ai;
GRANT SELECT ON v_q3_regions_without_hospital TO kliniki_ai;
GRANT SELECT ON v_q4_ownership_mix            TO kliniki_ai;
GRANT SELECT ON v_q5_location_quality         TO kliniki_ai;
GRANT SELECT ON v_q6_facility_services        TO kliniki_ai;
GRANT SELECT ON v_q8_status_changes           TO kliniki_ai;
GRANT SELECT ON v_coverage_forecast           TO kliniki_ai;

/* ---------- Answers to Q2 - Q5 ---------- */
PROMPT Q2 - top 10 countries by number of public facilities
SELECT country, facilities, hospitals, health_centres, health_posts, clinics
FROM v_country_summary ORDER BY facilities DESC FETCH FIRST 10 ROWS ONLY;

PROMPT Q3 - regions with no hospital (count per country)
SELECT country, COUNT(*) AS regions_without_hospital
FROM v_q3_regions_without_hospital GROUP BY country ORDER BY 2 DESC FETCH FIRST 10 ROWS ONLY;

PROMPT Q4 - ownership mix in Rwanda
SELECT ownership, facilities, pct_of_country FROM v_q4_ownership_mix
WHERE country = 'Rwanda' ORDER BY facilities DESC;

PROMPT Q5 - countries with the most locations needing a check
SELECT * FROM v_q5_location_quality ORDER BY pct_needing_check DESC FETCH FIRST 10 ROWS ONLY;
