-- =============================================================================
-- Name         : Cyomoro Ruzigana Kenny
-- ID           : 29323
-- Document     : 09_ai_feature.sql  —  Natural Language Query Feature (AI)
-- Description  : Implements the "Ask your system" feature.
--                A user types a question in plain words; the PL/SQL procedure
--                parses keywords and returns an answer drawn exclusively from
--                the read-only views created in 07_analytical_views.sql and
--                08_prediction.sql.
--
--                Rules obeyed:
--                  • Reads ONLY from views — never queries base tables directly
--                  • NEVER modifies any data
--                  • NEVER invents information — every answer is sourced from
--                    the views; if no data matches, it says so explicitly
--
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- =============================================================================
-- ASK_SYSTEM package
-- =============================================================================

-- ---- Specification ----------------------------------------------------------
CREATE OR REPLACE PACKAGE ASK_SYSTEM_PKG IS

    -- Main entry point.
    -- p_username : the user asking the question
    -- p_question : free-text question in English
    PROCEDURE ask (
        p_username IN VARCHAR2,
        p_question IN VARCHAR2
    );

END ASK_SYSTEM_PKG;
/

-- ---- Body -------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY ASK_SYSTEM_PKG IS

    -- -------------------------------------------------------------------------
    -- Private: normalize text for keyword matching
    -- -------------------------------------------------------------------------
    FUNCTION norm (p_text IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN UPPER(TRIM(p_text));
    END norm;

    -- -------------------------------------------------------------------------
    -- Private: check whether a keyword appears in the question
    -- -------------------------------------------------------------------------
    FUNCTION has_kw (p_question IN VARCHAR2, p_kw IN VARCHAR2) RETURN BOOLEAN IS
    BEGIN
        RETURN INSTR(norm(p_question), norm(p_kw)) > 0;
    END has_kw;

    -- -------------------------------------------------------------------------
    -- Private: extract a route number from the question (looks for a 1-4 digit
    -- number preceded by "route" or "bus" or standing alone after context words)
    -- Returns NULL if none found.
    -- -------------------------------------------------------------------------
    FUNCTION extract_route (p_question IN VARCHAR2) RETURN VARCHAR2 IS
        v_match VARCHAR2(10);
    BEGIN
        -- Try REGEXP to find digits after "route" or "bus"
        v_match := REGEXP_SUBSTR(UPPER(p_question),
                                 '(?:ROUTE|BUS)\s+(\d{1,4})',
                                 1, 1, NULL, 1);
        IF v_match IS NULL THEN
            -- Try a bare number anywhere in the question
            v_match := REGEXP_SUBSTR(p_question, '\b\d{2,4}\b');
        END IF;
        RETURN TRIM(v_match);
    END extract_route;

    -- =========================================================================
    -- Private handler procedures — one per intent
    -- =========================================================================

    -- ---- INTENT: worst / most delayed routes ----
    PROCEDURE answer_worst_routes IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('Here are the 5 routes with the most total delay minutes in 2023:');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',60,'-'));
        DBMS_OUTPUT.PUT_LINE(
            RPAD('Route',8) || RPAD('Name',26) ||
            LPAD('Total Min',12) || LPAD('Avg Delay',11)
        );
        DBMS_OUTPUT.PUT_LINE(RPAD('-',57,'-'));
        FOR r IN (
            SELECT route_no, route_name,
                   SUM(total_delay_min) AS tot_min,
                   ROUND(AVG(avg_delay_min),1) AS avg_dly
            FROM   V_AI_ROUTE_STATS
            GROUP  BY route_no, route_name
            ORDER  BY tot_min DESC
            FETCH  FIRST 5 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.route_no,8) ||
                RPAD(SUBSTR(r.route_name,1,24),26) ||
                LPAD(r.tot_min,12) ||
                LPAD(r.avg_dly,11)
            );
        END LOOP;
        DBMS_OUTPUT.PUT_LINE(RPAD('-',57,'-'));
        DBMS_OUTPUT.PUT_LINE('Source: V_AI_ROUTE_STATS (read-only view)');
    END answer_worst_routes;

    -- ---- INTENT: specific route stats ----
    PROCEDURE answer_route_detail (p_route_no IN VARCHAR2) IS
        v_found BOOLEAN := FALSE;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('Stats for Route ' || p_route_no || ':');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',50,'-'));
        FOR r IN (
            SELECT route_no, route_name, total_incidents,
                   avg_delay_min, total_delay_min, avg_gap_min
            FROM   V_AI_ROUTE_STATS
            WHERE  route_no = p_route_no
        ) LOOP
            v_found := TRUE;
            DBMS_OUTPUT.PUT_LINE('  Route No      : ' || r.route_no);
            DBMS_OUTPUT.PUT_LINE('  Route Name    : ' || r.route_name);
            DBMS_OUTPUT.PUT_LINE('  Total Incidents: ' || r.total_incidents);
            DBMS_OUTPUT.PUT_LINE('  Total Delay   : ' || r.total_delay_min || ' min (year total)');
            DBMS_OUTPUT.PUT_LINE('  Avg Delay     : ' || r.avg_delay_min   || ' min per incident');
            DBMS_OUTPUT.PUT_LINE('  Avg Bus Gap   : ' || r.avg_gap_min     || ' min');
        END LOOP;
        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('  No data found for route ' || p_route_no ||
                                 '.  Please check the route number.');
        END IF;
        DBMS_OUTPUT.PUT_LINE('Source: V_AI_ROUTE_STATS (read-only view)');
    END answer_route_detail;

    -- ---- INTENT: peak hours / busiest time ----
    PROCEDURE answer_peak_hours IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('Delay frequency by time of day:');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',55,'-'));
        DBMS_OUTPUT.PUT_LINE(
            RPAD('Period',24) || LPAD('Incidents',11) ||
            LPAD('Avg Delay',11) || LPAD('% of Day',10)
        );
        DBMS_OUTPUT.PUT_LINE(RPAD('-',56,'-'));
        FOR r IN (
            SELECT time_period, total_incidents,
                   avg_delay_min, pct_of_all_delays
            FROM   V_AI_PEAK_STATS
            ORDER  BY total_incidents DESC
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.time_period,24) ||
                LPAD(r.total_incidents,11) ||
                LPAD(r.avg_delay_min,11) ||
                LPAD(r.pct_of_all_delays || '%',10)
            );
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Source: V_AI_PEAK_STATS (read-only view)');
    END answer_peak_hours;

    -- ---- INTENT: incident / cause breakdown ----
    PROCEDURE answer_causes IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('Delay breakdown by cause (top 5 by incident count):');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',60,'-'));
        DBMS_OUTPUT.PUT_LINE(
            RPAD('Cause',38) || RPAD('Mech',6) ||
            LPAD('Count',8) || LPAD('%',8)
        );
        DBMS_OUTPUT.PUT_LINE(RPAD('-',60,'-'));
        FOR r IN (
            SELECT incident_type, is_mechanical,
                   incident_count, pct_of_total
            FROM   V_AI_INCIDENT_STATS
            ORDER  BY incident_count DESC
            FETCH  FIRST 5 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(SUBSTR(r.incident_type,1,36),38) ||
                RPAD(r.is_mechanical,6) ||
                LPAD(r.incident_count,8) ||
                LPAD(r.pct_of_total || '%',8)
            );
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Source: V_AI_INCIDENT_STATS (read-only view)');
    END answer_causes;

    -- ---- INTENT: worst stations / stops ----
    PROCEDURE answer_worst_stations IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('Top 5 stations with longest average waiting gaps:');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',60,'-'));
        DBMS_OUTPUT.PUT_LINE(
            RPAD('Station',42) || LPAD('AvgGap',8) || LPAD('AvgDelay',10)
        );
        DBMS_OUTPUT.PUT_LINE(RPAD('-',60,'-'));
        FOR r IN (
            SELECT station_name, avg_gap_min, avg_delay_min
            FROM   V_AI_STATION_STATS
            ORDER  BY avg_gap_min DESC
            FETCH  FIRST 5 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(SUBSTR(r.station_name,1,40),42) ||
                LPAD(r.avg_gap_min,8) ||
                LPAD(r.avg_delay_min,10)
            );
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Source: V_AI_STATION_STATS (read-only view)');
    END answer_worst_stations;

    -- ---- INTENT: predictions / forecast / next week ----
    PROCEDURE answer_predictions IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('High-risk route forecasts (both prediction methods agree):');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',55,'-'));
        FOR r IN (
            SELECT rp.route_no, rp.route_name,
                   rp.predicted_delay_min, rp.method, rp.forecast_week
            FROM   V_ROUTE_PREDICTIONS rp
            WHERE  rp.is_high_risk = 'YES'
            ORDER  BY rp.predicted_delay_min DESC
            FETCH  FIRST 10 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                '  Route ' || RPAD(r.route_no,6) ||
                ' (' || RPAD(SUBSTR(r.route_name,1,22),24) || ')' ||
                '  Week: ' || r.forecast_week ||
                '  Predicted: ' || r.predicted_delay_min || ' min  [' || r.method || ']'
            );
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Source: V_ROUTE_PREDICTIONS (read-only view)');
    END answer_predictions;

    -- ---- INTENT: not recognised ----
    PROCEDURE answer_unknown (p_question IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('I could not match your question to a known topic.');
        DBMS_OUTPUT.PUT_LINE('You asked: "' || SUBSTR(p_question,1,120) || '"');
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('Try asking about one of these topics:');
        DBMS_OUTPUT.PUT_LINE('  - "Which routes are most delayed?"');
        DBMS_OUTPUT.PUT_LINE('  - "What are the stats for route 35?"');
        DBMS_OUTPUT.PUT_LINE('  - "When is the worst time to travel?"');
        DBMS_OUTPUT.PUT_LINE('  - "What causes the most delays?"');
        DBMS_OUTPUT.PUT_LINE('  - "Which stations have the worst waits?"');
        DBMS_OUTPUT.PUT_LINE('  - "Which routes are high risk next week?"');
    END answer_unknown;

    -- =========================================================================
    -- PUBLIC: ASK
    -- =========================================================================
    PROCEDURE ask (
        p_username IN VARCHAR2,
        p_question IN VARCHAR2
    ) IS
        v_q        VARCHAR2(500) := norm(p_question);
        v_route_no VARCHAR2(10);
    BEGIN
        -- Check the user is active (read-only but still must be a valid user)
        BUS_UTIL_PKG.check_active(p_username);

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('=================================================================');
        DBMS_OUTPUT.PUT_LINE(' SYSTEM ANSWER  |  User: ' || p_username);
        DBMS_OUTPUT.PUT_LINE(' Question: "' || SUBSTR(p_question,1,100) || '"');
        DBMS_OUTPUT.PUT_LINE('=================================================================');

        -- ---- Intent detection (keyword matching) ----

        -- Specific route query
        v_route_no := extract_route(p_question);
        IF v_route_no IS NOT NULL
           AND (has_kw(v_q,'ROUTE') OR has_kw(v_q,'BUS')) THEN
            answer_route_detail(v_route_no);

        -- Worst / most delayed routes
        ELSIF has_kw(v_q,'WORST')   OR has_kw(v_q,'MOST DELAYED')
           OR has_kw(v_q,'HIGHEST DELAY') OR has_kw(v_q,'TOP ROUTE')
           OR (has_kw(v_q,'DELAY') AND has_kw(v_q,'ROUTE')) THEN
            answer_worst_routes;

        -- Peak hours / busiest time
        ELSIF has_kw(v_q,'PEAK')    OR has_kw(v_q,'RUSH')
           OR has_kw(v_q,'TIME')    OR has_kw(v_q,'HOUR')
           OR has_kw(v_q,'MORNING') OR has_kw(v_q,'EVENING') THEN
            answer_peak_hours;

        -- Causes / incidents
        ELSIF has_kw(v_q,'CAUSE')   OR has_kw(v_q,'REASON')
           OR has_kw(v_q,'INCIDENT') OR has_kw(v_q,'MECHANICAL')
           OR has_kw(v_q,'WHY') THEN
            answer_causes;

        -- Stations / stops
        ELSIF has_kw(v_q,'STATION') OR has_kw(v_q,'STOP')
           OR has_kw(v_q,'TERMINAL') OR has_kw(v_q,'WAIT') THEN
            answer_worst_stations;

        -- Predictions / forecasts / next week
        ELSIF has_kw(v_q,'PREDICT') OR has_kw(v_q,'FORECAST')
           OR has_kw(v_q,'NEXT WEEK') OR has_kw(v_q,'HIGH RISK')
           OR has_kw(v_q,'STANDBY') THEN
            answer_predictions;

        ELSE
            answer_unknown(p_question);
        END IF;

        DBMS_OUTPUT.PUT_LINE('=================================================================');

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('ERROR in ASK_SYSTEM: ' || SQLERRM);
    END ask;

END ASK_SYSTEM_PKG;
/

-- =============================================================================
-- DEMO QUERIES
-- =============================================================================
BEGIN ASK_SYSTEM_PKG.ask('passenger_01', 'Which routes have the worst delays?'); END;
/
BEGIN ASK_SYSTEM_PKG.ask('passenger_01', 'What causes the most delays on the TTC?'); END;
/
BEGIN ASK_SYSTEM_PKG.ask('dispatcher_01', 'Show me stats for route 35'); END;
/
BEGIN ASK_SYSTEM_PKG.ask('passenger_01', 'Which stations have the longest waits?'); END;
/
BEGIN ASK_SYSTEM_PKG.ask('dispatcher_01', 'Which routes are high risk next week?'); END;
/


