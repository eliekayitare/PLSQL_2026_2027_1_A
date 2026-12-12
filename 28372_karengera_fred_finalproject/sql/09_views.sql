-- 09_views.sql
-- views for my questions + the v_ai_ views. the AI user can only read the v_ai_ ones.

-- Q1, Q2 growth per sector
CREATE OR REPLACE VIEW v_sector_growth AS
SELECT se.sector_id,
       se.sector_name,
       d.district_name,
       NVL(s1.building_count, 0)                              AS buildings_2009,
       NVL(s2.building_count, 0)                              AS buildings_2015,
       NVL(s2.building_count, 0) - NVL(s1.building_count, 0)  AS net_change,
       ROUND(100 * (NVL(s2.building_count,0) - NVL(s1.building_count,0))
             / NULLIF(s1.building_count, 0), 1)               AS growth_pct
  FROM sectors se
  JOIN districts d ON d.district_id = se.district_id
  LEFT JOIN sector_stats s1 ON s1.sector_id = se.sector_id AND s1.period_id = 1
  LEFT JOIN sector_stats s2 ON s2.sector_id = se.sector_id AND s2.period_id = 2;

-- Q3 types
CREATE OR REPLACE VIEW v_type_mix AS
SELECT se.sector_name,
       d.district_name,
       p.period_label,
       p.ref_year,
       t.type_code,
       t.type_name,
       COUNT(*) AS buildings
  FROM building_observations o
  JOIN buildings b       ON b.building_id = o.building_id
  JOIN sectors se        ON se.sector_id  = b.sector_id
  JOIN districts d       ON d.district_id = se.district_id
  JOIN survey_periods p  ON p.period_id   = o.period_id
  JOIN building_types t  ON t.type_code   = o.type_code
 GROUP BY se.sector_name, d.district_name, p.period_label, p.ref_year, t.type_code, t.type_name;

-- Q4 footprint 2015
CREATE OR REPLACE VIEW v_sector_footprint AS
SELECT se.sector_name,
       d.district_name,
       st.building_count                              AS buildings_2015,
       ROUND(st.total_area_m2)                        AS total_footprint_m2,
       ROUND(st.total_area_m2 / NULLIF(st.building_count,0), 1) AS avg_footprint_m2
  FROM sector_stats st
  JOIN sectors se  ON se.sector_id  = st.sector_id
  JOIN districts d ON d.district_id = se.district_id
 WHERE st.period_id = 2;

-- Q5 multistorey 2015
CREATE OR REPLACE VIEW v_sector_multistorey AS
SELECT se.sector_name,
       d.district_name,
       st.building_count                                      AS buildings_2015,
       st.multistorey_count                                   AS multistorey_2015,
       ROUND(100 * st.multistorey_count / NULLIF(st.building_count,0), 2) AS multistorey_pct
  FROM sector_stats st
  JOIN sectors se  ON se.sector_id  = st.sector_id
  JOIN districts d ON d.district_id = se.district_id
 WHERE st.period_id = 2;

-- Q6 forecast (both methods)
CREATE OR REPLACE VIEW v_forecast AS
SELECT se.sector_name,
       d.district_name,
       p.target_year,
       MAX(p.base_count_2015)                                            AS buildings_2015,
       MAX(CASE WHEN p.method = 'LINEAR'   THEN p.predicted_count END)   AS linear_forecast,
       MAX(CASE WHEN p.method = 'COMPOUND' THEN p.predicted_count END)   AS compound_forecast
  FROM predictions p
  JOIN sectors se  ON se.sector_id  = p.sector_id
  JOIN districts d ON d.district_id = se.district_id
 GROUP BY se.sector_name, d.district_name, p.target_year;

-- change types count
CREATE OR REPLACE VIEW v_change_summary AS
SELECT c.change_code, c.description, COUNT(b.building_id) AS buildings
  FROM change_types c
  LEFT JOIN buildings b ON b.change_code = c.change_code
 GROUP BY c.change_code, c.description;

-- load report
CREATE OR REPLACE VIEW v_load_report AS
SELECT r.run_id, r.started_at, r.rows_read, r.rows_loaded, r.rows_rejected, r.rows_fixed,
       j.reason, COUNT(j.reject_id) AS rejected_for_reason
  FROM load_runs r
  LEFT JOIN rejected_rows j ON j.run_id = r.run_id
 GROUP BY r.run_id, r.started_at, r.rows_read, r.rows_loaded, r.rows_rejected, r.rows_fixed, j.reason;

-- views for the AI (only these are granted to kigali_ai)
CREATE OR REPLACE VIEW v_ai_sector_summary AS
SELECT g.sector_name, g.district_name, g.buildings_2009, g.buildings_2015,
       g.net_change, g.growth_pct,
       f.total_footprint_m2 AS footprint_2015_m2, f.avg_footprint_m2 AS avg_footprint_2015_m2,
       m.multistorey_2015, m.multistorey_pct
  FROM v_sector_growth g
  LEFT JOIN v_sector_footprint   f ON f.sector_name = g.sector_name AND f.district_name = g.district_name
  LEFT JOIN v_sector_multistorey m ON m.sector_name = g.sector_name AND m.district_name = g.district_name;

CREATE OR REPLACE VIEW v_ai_type_mix AS
SELECT sector_name, district_name, ref_year, type_name, buildings FROM v_type_mix;

CREATE OR REPLACE VIEW v_ai_forecast AS
SELECT sector_name, district_name, target_year, buildings_2015, linear_forecast, compound_forecast
  FROM v_forecast;

CREATE OR REPLACE VIEW v_ai_change_summary AS
SELECT description AS change_type, buildings FROM v_change_summary;

BEGIN
  EXECUTE IMMEDIATE 'GRANT SELECT ON v_ai_sector_summary TO kigali_ai';
  EXECUTE IMMEDIATE 'GRANT SELECT ON v_ai_type_mix TO kigali_ai';
  EXECUTE IMMEDIATE 'GRANT SELECT ON v_ai_forecast TO kigali_ai';
  EXECUTE IMMEDIATE 'GRANT SELECT ON v_ai_change_summary TO kigali_ai';
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Grants to KIGALI_AI skipped (' || SQLERRM ||
                         '). Run 00_setup_as_system.sql first.');
END;
/
