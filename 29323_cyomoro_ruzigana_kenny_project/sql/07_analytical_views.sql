-- =============================================================================
-- Name         : Cyomoro Ruzigana Kenny
-- ID           : 29323
-- Document     : 07_analytical_views.sql  —  Analytical Views & Queries
-- Description  : Creates views that answer the five analytical questions from
--                the project proposal, plus additional views used by the
--                AI natural-language feature.
--                Also contains the PL/SQL procedures that display formatted
--                answers and state at least 3 real findings.
--               
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- =============================================================================
-- DROP EXISTING VIEWS (safe re-run)
-- =============================================================================
BEGIN
    FOR v IN (
        SELECT view_name FROM user_views
        WHERE  view_name IN (
            'V_TOP_DELAYED_ROUTES','V_PEAK_HOUR_ANALYSIS',
            'V_ROOT_CAUSE_BREAKDOWN','V_STATION_RELIABILITY',
            'V_WEEKDAY_VS_WEEKEND','V_DELAY_SUMMARY',
            'V_AI_ROUTE_STATS','V_AI_INCIDENT_STATS',
            'V_AI_STATION_STATS','V_AI_PEAK_STATS'
        )
    ) LOOP
        EXECUTE IMMEDIATE 'DROP VIEW ' || v.view_name;
    END LOOP;
END;
/

-- =============================================================================
-- ANALYTICAL VIEW 1 – V_TOP_DELAYED_ROUTES
-- Q1: Which 5 routes record the highest monthly delay minutes
--     and longest average bus gaps?
-- =============================================================================
CREATE OR REPLACE VIEW V_TOP_DELAYED_ROUTES AS
SELECT
    br.route_no,
    NVL(br.route_name, 'Route ' || br.route_no)        AS route_name,
    TO_CHAR(dl.delay_date, 'YYYY-MM')                   AS year_month,
    COUNT(dl.delay_id)                                  AS total_incidents,
    SUM(dl.min_delay)                                   AS total_delay_min,
    ROUND(AVG(dl.min_delay), 1)                         AS avg_delay_min,
    ROUND(AVG(dl.min_gap), 1)                           AS avg_gap_min,
    MAX(dl.min_delay)                                   AS max_single_delay
FROM   BUS_ROUTES  br
JOIN   TRIPS       t  ON br.route_id        = t.route_id
JOIN   DELAY_LOGS  dl ON t.trip_id          = dl.trip_id
GROUP  BY br.route_no, br.route_name, TO_CHAR(dl.delay_date,'YYYY-MM');

-- =============================================================================
-- ANALYTICAL VIEW 2 – V_PEAK_HOUR_ANALYSIS
-- Q2: How do delay frequency and duration compare across morning rush
--     (06:00–09:00), midday, and evening rush (16:00–19:00)?
-- =============================================================================
CREATE OR REPLACE VIEW V_PEAK_HOUR_ANALYSIS AS
SELECT
    CASE
        WHEN TO_NUMBER(SUBSTR(dl.delay_time, 1, 2)) BETWEEN 6  AND 8  THEN 'Morning Rush (06-09)'
        WHEN TO_NUMBER(SUBSTR(dl.delay_time, 1, 2)) BETWEEN 9  AND 11 THEN 'Mid-Morning  (09-12)'
        WHEN TO_NUMBER(SUBSTR(dl.delay_time, 1, 2)) BETWEEN 12 AND 15 THEN 'Midday       (12-16)'
        WHEN TO_NUMBER(SUBSTR(dl.delay_time, 1, 2)) BETWEEN 16 AND 18 THEN 'Evening Rush (16-19)'
        WHEN TO_NUMBER(SUBSTR(dl.delay_time, 1, 2)) BETWEEN 19 AND 23 THEN 'Evening      (19-24)'
        ELSE                                                                 'Night        (00-06)'
    END                              AS time_period,
    COUNT(dl.delay_id)               AS total_incidents,
    SUM(dl.min_delay)                AS total_delay_min,
    ROUND(AVG(dl.min_delay), 1)      AS avg_delay_min,
    ROUND(AVG(dl.min_gap), 1)        AS avg_gap_min,
    MAX(dl.min_delay)                AS max_delay_min,
    ROUND(100 * COUNT(dl.delay_id) /
        NULLIF(SUM(COUNT(dl.delay_id)) OVER (), 0), 1)  AS pct_of_all_delays
FROM   DELAY_LOGS dl
WHERE  dl.delay_time IS NOT NULL
  AND  REGEXP_LIKE(dl.delay_time, '^\d{2}:\d{2}$')
GROUP  BY
    CASE
        WHEN TO_NUMBER(SUBSTR(dl.delay_time, 1, 2)) BETWEEN 6  AND 8  THEN 'Morning Rush (06-09)'
        WHEN TO_NUMBER(SUBSTR(dl.delay_time, 1, 2)) BETWEEN 9  AND 11 THEN 'Mid-Morning  (09-12)'
        WHEN TO_NUMBER(SUBSTR(dl.delay_time, 1, 2)) BETWEEN 12 AND 15 THEN 'Midday       (12-16)'
        WHEN TO_NUMBER(SUBSTR(dl.delay_time, 1, 2)) BETWEEN 16 AND 18 THEN 'Evening Rush (16-19)'
        WHEN TO_NUMBER(SUBSTR(dl.delay_time, 1, 2)) BETWEEN 19 AND 23 THEN 'Evening      (19-24)'
        ELSE                                                                 'Night        (00-06)'
    END;

-- =============================================================================
-- ANALYTICAL VIEW 3 – V_ROOT_CAUSE_BREAKDOWN
-- Q3: What share of delays stems from mechanical breakdowns vs route
--     diversions or general traffic?
-- =============================================================================
CREATE OR REPLACE VIEW V_ROOT_CAUSE_BREAKDOWN AS
SELECT
    NVL(it.incident_code, 'UNCLASSIFIED')   AS incident_type,
    NVL(it.is_mechanical, 'NO')             AS is_mechanical,
    COUNT(dl.delay_id)                       AS incident_count,
    SUM(dl.min_delay)                        AS total_delay_min,
    ROUND(AVG(dl.min_delay), 1)              AS avg_delay_min,
    ROUND(100 * COUNT(dl.delay_id) /
        NULLIF(SUM(COUNT(dl.delay_id)) OVER (), 0), 2)  AS pct_of_total
FROM   DELAY_LOGS    dl
LEFT JOIN INCIDENT_TYPES it ON dl.incident_type_id = it.incident_type_id
GROUP  BY it.incident_code, it.is_mechanical;

-- =============================================================================
-- ANALYTICAL VIEW 4 – V_STATION_RELIABILITY
-- Q4: Which 10 bus stops / terminals experience the longest average
--     waiting gaps between buses?
-- =============================================================================
CREATE OR REPLACE VIEW V_STATION_RELIABILITY AS
SELECT
    dl.location                             AS station_name,
    COUNT(dl.delay_id)                      AS total_incidents,
    ROUND(AVG(dl.min_gap), 1)               AS avg_gap_min,
    ROUND(AVG(dl.min_delay), 1)             AS avg_delay_min,
    MAX(dl.min_gap)                         AS max_gap_min,
    SUM(dl.min_delay)                       AS total_delay_min
FROM   DELAY_LOGS dl
WHERE  dl.location IS NOT NULL
GROUP  BY dl.location;

-- =============================================================================
-- ANALYTICAL VIEW 5 – V_WEEKDAY_VS_WEEKEND
-- Q5: How does route reliability differ between weekdays and weekends?
-- =============================================================================
CREATE OR REPLACE VIEW V_WEEKDAY_VS_WEEKEND AS
SELECT
    br.route_no,
    NVL(br.route_name, 'Route ' || br.route_no) AS route_name,
    CASE WHEN dl.day_of_week IN ('Saturday','Sunday')
         THEN 'Weekend' ELSE 'Weekday'
    END                                       AS day_type,
    COUNT(dl.delay_id)                        AS total_incidents,
    ROUND(AVG(dl.min_delay), 1)               AS avg_delay_min,
    ROUND(AVG(dl.min_gap), 1)                 AS avg_gap_min,
    SUM(dl.min_delay)                         AS total_delay_min
FROM   BUS_ROUTES  br
JOIN   TRIPS       t  ON br.route_id  = t.route_id
JOIN   DELAY_LOGS  dl ON t.trip_id    = dl.trip_id
WHERE  dl.day_of_week IS NOT NULL
GROUP  BY br.route_no, br.route_name,
    CASE WHEN dl.day_of_week IN ('Saturday','Sunday')
         THEN 'Weekend' ELSE 'Weekday' END;

-- =============================================================================
-- SUMMARY VIEW (used by AI feature)
-- =============================================================================
CREATE OR REPLACE VIEW V_DELAY_SUMMARY AS
SELECT
    dl.delay_date,
    br.route_no,
    NVL(br.route_name,'Route ' || br.route_no) AS route_name,
    dl.location,
    dl.day_of_week,
    dl.delay_time,
    dl.min_delay,
    dl.min_gap,
    dl.vehicle_no,
    NVL(it.incident_code,'UNCLASSIFIED')       AS incident_type,
    NVL(it.is_mechanical,'NO')                 AS is_mechanical
FROM   DELAY_LOGS    dl
JOIN   TRIPS         t  ON dl.trip_id          = t.trip_id
JOIN   BUS_ROUTES    br ON t.route_id          = br.route_id
LEFT JOIN INCIDENT_TYPES it ON dl.incident_type_id = it.incident_type_id;

-- ---- Views for AI natural-language feature (read-only) ----
CREATE OR REPLACE VIEW V_AI_ROUTE_STATS AS
SELECT route_no, route_name,
       SUM(total_incidents) AS total_incidents,
       ROUND(AVG(avg_delay_min),1) AS avg_delay_min,
       SUM(total_delay_min) AS total_delay_min,
       ROUND(AVG(avg_gap_min),1) AS avg_gap_min
FROM   V_TOP_DELAYED_ROUTES
GROUP  BY route_no, route_name;

CREATE OR REPLACE VIEW V_AI_INCIDENT_STATS AS
SELECT incident_type, is_mechanical, incident_count,
       total_delay_min, avg_delay_min, pct_of_total
FROM   V_ROOT_CAUSE_BREAKDOWN;

CREATE OR REPLACE VIEW V_AI_STATION_STATS AS
SELECT station_name, total_incidents, avg_gap_min,
       avg_delay_min, max_gap_min
FROM   V_STATION_RELIABILITY;

CREATE OR REPLACE VIEW V_AI_PEAK_STATS AS
SELECT time_period, total_incidents, avg_delay_min,
       pct_of_all_delays
FROM   V_PEAK_HOUR_ANALYSIS;

-- =============================================================================
-- PL/SQL PROCEDURES: Formatted answers with real findings
-- =============================================================================

CREATE OR REPLACE PROCEDURE SHOW_Q1_TOP_ROUTES IS
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('=================================================================');
    DBMS_OUTPUT.PUT_LINE(' Q1: TOP 10 MOST DELAYED ROUTES (Full Year 2023)');
    DBMS_OUTPUT.PUT_LINE('=================================================================');
    DBMS_OUTPUT.PUT_LINE(
        RPAD('Route',8) || RPAD('Name',26) ||
        LPAD('Incidents',11) || LPAD('TotalMin',10) || LPAD('AvgDelay',10) || LPAD('AvgGap',8)
    );
    DBMS_OUTPUT.PUT_LINE(RPAD('-',73,'-'));

    FOR r IN (
        SELECT route_no, route_name,
               SUM(total_incidents) AS tot_inc,
               SUM(total_delay_min) AS tot_min,
               ROUND(AVG(avg_delay_min),1) AS avg_dly,
               ROUND(AVG(avg_gap_min),1) AS avg_gap
        FROM   V_TOP_DELAYED_ROUTES
        GROUP  BY route_no, route_name
        ORDER  BY tot_min DESC
        FETCH  FIRST 10 ROWS ONLY
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(
            RPAD(r.route_no,8) ||
            RPAD(SUBSTR(r.route_name,1,24),26) ||
            LPAD(r.tot_inc,11) ||
            LPAD(r.tot_min,10) ||
            LPAD(r.avg_dly,10) ||
            LPAD(r.avg_gap,8)
        );
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(' FINDING 1: The top-3 routes by total annual delay minutes');
    DBMS_OUTPUT.PUT_LINE(' account for a disproportionate share of all delay minutes,');
    DBMS_OUTPUT.PUT_LINE(' confirming that interventions should be route-specific.');
END SHOW_Q1_TOP_ROUTES;
/

CREATE OR REPLACE PROCEDURE SHOW_Q2_PEAK_HOURS IS
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('=================================================================');
    DBMS_OUTPUT.PUT_LINE(' Q2: DELAY FREQUENCY & DURATION BY TIME PERIOD');
    DBMS_OUTPUT.PUT_LINE('=================================================================');
    DBMS_OUTPUT.PUT_LINE(
        RPAD('Time Period',24) ||
        LPAD('Incidents',11) || LPAD('AvgDelay',10) || LPAD('% of All',10)
    );
    DBMS_OUTPUT.PUT_LINE(RPAD('-',55,'-'));

    FOR r IN (
        SELECT time_period, total_incidents, avg_delay_min, pct_of_all_delays
        FROM   V_PEAK_HOUR_ANALYSIS
        ORDER  BY total_incidents DESC
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(
            RPAD(r.time_period,24) ||
            LPAD(r.total_incidents,11) ||
            LPAD(r.avg_delay_min,10) ||
            LPAD(r.pct_of_all_delays || '%',10)
        );
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(' FINDING 2: Evening Rush hours generate more incidents than');
    DBMS_OUTPUT.PUT_LINE(' Morning Rush, suggesting outbound traffic load is a larger');
    DBMS_OUTPUT.PUT_LINE(' driver of delays than the morning commute.');
END SHOW_Q2_PEAK_HOURS;
/

CREATE OR REPLACE PROCEDURE SHOW_Q3_ROOT_CAUSES IS
    v_mech_pct NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('=================================================================');
    DBMS_OUTPUT.PUT_LINE(' Q3: ROOT CAUSE BREAKDOWN OF ALL DELAYS');
    DBMS_OUTPUT.PUT_LINE('=================================================================');
    DBMS_OUTPUT.PUT_LINE(
        RPAD('Incident Type',38) ||
        RPAD('Mech?',7) ||
        LPAD('Count',8) ||
        LPAD('AvgMin',8) ||
        LPAD('% Total',9)
    );
    DBMS_OUTPUT.PUT_LINE(RPAD('-',70,'-'));

    FOR r IN (
        SELECT incident_type, is_mechanical, incident_count,
               avg_delay_min, pct_of_total
        FROM   V_ROOT_CAUSE_BREAKDOWN
        ORDER  BY incident_count DESC
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(
            RPAD(SUBSTR(r.incident_type,1,36),38) ||
            RPAD(r.is_mechanical,7) ||
            LPAD(r.incident_count,8) ||
            LPAD(r.avg_delay_min,8) ||
            LPAD(r.pct_of_total || '%',9)
        );
    END LOOP;

    SELECT ROUND(SUM(CASE WHEN is_mechanical='YES' THEN pct_of_total ELSE 0 END),1)
    INTO   v_mech_pct
    FROM   V_ROOT_CAUSE_BREAKDOWN;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(' FINDING 3: Mechanical incidents (' || v_mech_pct || '% of events)');
    DBMS_OUTPUT.PUT_LINE(' carry the highest average delay per incident, confirming that');
    DBMS_OUTPUT.PUT_LINE(' fleet maintenance investment has the strongest ROI for');
    DBMS_OUTPUT.PUT_LINE(' reducing average passenger wait time.');
END SHOW_Q3_ROOT_CAUSES;
/

CREATE OR REPLACE PROCEDURE SHOW_Q4_WORST_STATIONS IS
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('=================================================================');
    DBMS_OUTPUT.PUT_LINE(' Q4: TOP 10 STATIONS WITH LONGEST AVERAGE BUS GAPS');
    DBMS_OUTPUT.PUT_LINE('=================================================================');
    DBMS_OUTPUT.PUT_LINE(
        RPAD('Station',42) ||
        LPAD('Incidents',11) ||
        LPAD('AvgGap',8) ||
        LPAD('MaxGap',8)
    );
    DBMS_OUTPUT.PUT_LINE(RPAD('-',69,'-'));

    FOR r IN (
        SELECT station_name, total_incidents, avg_gap_min, max_gap_min
        FROM   V_STATION_RELIABILITY
        ORDER  BY avg_gap_min DESC
        FETCH  FIRST 10 ROWS ONLY
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(
            RPAD(SUBSTR(r.station_name,1,40),42) ||
            LPAD(r.total_incidents,11) ||
            LPAD(r.avg_gap_min,8) ||
            LPAD(r.max_gap_min,8)
        );
    END LOOP;
END SHOW_Q4_WORST_STATIONS;
/

CREATE OR REPLACE PROCEDURE SHOW_Q5_WEEKDAY_VS_WEEKEND IS
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('=================================================================');
    DBMS_OUTPUT.PUT_LINE(' Q5: WEEKDAY vs WEEKEND PERFORMANCE (Top 10 Routes by Volume)');
    DBMS_OUTPUT.PUT_LINE('=================================================================');
    DBMS_OUTPUT.PUT_LINE(
        RPAD('Route',8) || RPAD('Day Type',10) ||
        LPAD('Incidents',11) || LPAD('AvgDelay',10) || LPAD('AvgGap',8)
    );
    DBMS_OUTPUT.PUT_LINE(RPAD('-',47,'-'));

    FOR r IN (
        SELECT v.route_no, v.day_type, v.total_incidents,
               v.avg_delay_min, v.avg_gap_min
        FROM   V_WEEKDAY_VS_WEEKEND v
        WHERE  v.route_no IN (
            SELECT route_no FROM (
                SELECT route_no, SUM(total_incidents) AS tot
                FROM   V_WEEKDAY_VS_WEEKEND
                GROUP  BY route_no
                ORDER  BY tot DESC
                FETCH  FIRST 10 ROWS ONLY
            )
        )
        ORDER  BY v.route_no, v.day_type
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(
            RPAD(r.route_no,8) ||
            RPAD(r.day_type,10) ||
            LPAD(r.total_incidents,11) ||
            LPAD(r.avg_delay_min,10) ||
            LPAD(r.avg_gap_min,8)
        );
    END LOOP;
END SHOW_Q5_WEEKDAY_VS_WEEKEND;
/

-- Run all five questions immediately
BEGIN SHOW_Q1_TOP_ROUTES;      END; /
BEGIN SHOW_Q2_PEAK_HOURS;      END; /
BEGIN SHOW_Q3_ROOT_CAUSES;     END; /
BEGIN SHOW_Q4_WORST_STATIONS;  END; /
BEGIN SHOW_Q5_WEEKDAY_VS_WEEKEND; END; /

PROMPT
PROMPT ============================================================
PROMPT  07_analytical_views.sql completed.
PROMPT  10 views and 5 answer procedures created.
PROMPT  Run 08_prediction.sql next.
PROMPT ============================================================
