--------------------------------------------------------------------------------
-- Script: 06_ask_your_system_pkg.sql
-- System: Health Pulse Rwanda (Malaria & Vector-Borne Outbreak Early Warning)
-- Purpose: Read-only "Ask Your System" Q&A package querying V_Q1..V_Q6 and
--          reference indicators without mutating data or fabricating facts.
-- Author: Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

SET DEFINE OFF;
SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE ask_your_system_pkg AS
    PROCEDURE ask (
        p_question IN VARCHAR2,
        p_limit    IN NUMBER DEFAULT 10
    );
END ask_your_system_pkg;
/

CREATE OR REPLACE PACKAGE BODY ask_your_system_pkg AS

    PROCEDURE ask (
        p_question IN VARCHAR2,
        p_limit    IN NUMBER DEFAULT 10
    ) IS
        v_q   VARCHAR2(1000) := UPPER(TRIM(NVL(p_question, '')));
        v_lim NUMBER         := GREATEST(1, LEAST(NVL(p_limit, 10), 50));
        v_cnt NUMBER         := 0;
    BEGIN
        IF v_q IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('[Ask Your System] Please enter a question about incidence, climate, vector control, alerts, ACT stock, breeding streaks, or 4-week forecasts.');
            RETURN;
        END IF;

        -- Guard against any mutation phrasing
        IF REGEXP_LIKE(v_q, '\b(INSERT|UPDATE|DELETE|DROP|ALTER|TRUNCATE|GRANT|REVOKE|MERGE)\b') THEN
            DBMS_OUTPUT.PUT_LINE('[Ask Your System] Read-only mode: only analytical questions grounded in read-only views are supported.');
            RETURN;
        END IF;

        DBMS_OUTPUT.PUT_LINE('====================================================================');
        DBMS_OUTPUT.PUT_LINE('QUESTION: ' || TRIM(p_question));
        DBMS_OUTPUT.PUT_LINE('====================================================================');

        -- Route 1: Incidence, ranking, provinces, or historical malaria trend
        IF INSTR(v_q, 'INCIDENCE') > 0 OR INSTR(v_q, 'RANK') > 0 OR INSTR(v_q, 'PROVINCE') > 0
           OR INSTR(v_q, '2017') > 0 OR INSTR(v_q, '2023') > 0 OR INSTR(v_q, '2024') > 0 THEN

            v_cnt := 0;
            FOR r IN (
                SELECT national_incidence_rank, district_name, province_name,
                       total_confirmed_cases, incidence_per_1000, province_incidence_per_1000
                FROM v_q1_district_provincial_incidence
                WHERE national_incidence_rank <= v_lim
                ORDER BY national_incidence_rank, district_name
            ) LOOP
                v_cnt := v_cnt + 1;
                DBMS_OUTPUT.PUT_LINE(
                    'Rank #' || r.national_incidence_rank || ' | ' || r.district_name ||
                    ' (' || r.province_name || ') | Confirmed: ' || r.total_confirmed_cases ||
                    ' | Incidence: ' || r.incidence_per_1000 || '/1,000' ||
                    ' | Prov Incidence: ' || r.province_incidence_per_1000 || '/1,000'
                );
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                'Grounded Benchmark Note (WHO/Open-Meteo reference): Confirmed malaria cases peaked in 2017 (5,940,533; 711.44/1,000), fell to 549,326 in 2023 (53.64/1,000), and rebounded to 807,113 in 2024 (77.14/1,000).'
            );

        -- Route 2: Breeding streaks / 14-day consecutive favorable days
        ELSIF INSTR(v_q, 'STREAK') > 0 OR INSTR(v_q, 'BREEDING') > 0 OR INSTR(v_q, 'CONSECUTIVE') > 0 THEN
            v_cnt := 0;
            FOR r IN (
                SELECT district_name, province_name, epi_year, epi_week, report_date,
                       confirmed_cases, prev_confirmed_cases, max_breeding_streak_prior_14d
                FROM v_q5_breeding_streaks_vs_cases
                WHERE max_breeding_streak_prior_14d > 0
                ORDER BY max_breeding_streak_prior_14d DESC, report_date DESC
                FETCH FIRST v_lim ROWS ONLY
            ) LOOP
                v_cnt := v_cnt + 1;
                DBMS_OUTPUT.PUT_LINE(
                    r.district_name || ' (' || r.province_name || ') | ' ||
                    r.epi_year || '-W' || r.epi_week || ' (' || TO_CHAR(r.report_date, 'YYYY-MM-DD') || ')' ||
                    ' | Streak(<=14d): ' || r.max_breeding_streak_prior_14d || 'd' ||
                    ' | Cases: ' || NVL(TO_CHAR(r.prev_confirmed_cases), 'N/A') || ' -> ' || r.confirmed_cases
                );
            END LOOP;

            IF v_cnt = 0 THEN
                DBMS_OUTPUT.PUT_LINE('No surveillance rows with positive prior 14-day breeding streaks found yet in V_Q5_BREEDING_STREAKS_VS_CASES.');
            END IF;
            DBMS_OUTPUT.PUT_LINE(
                'Grounded Benchmark Note: Optimal window is mean temp 20-30C and humidity >=60% (142 of 365 days in the 2023 Open-Meteo file, max streak 17 consecutive days).'
            );

        -- Route 3: Climate / seasonality / temperature / humidity / rain
        ELSIF INSTR(v_q, 'CLIMATE') > 0 OR INSTR(v_q, 'SEASON') > 0 OR INSTR(v_q, 'TEMP') > 0
           OR INSTR(v_q, 'HUMID') > 0 OR INSTR(v_q, 'RAIN') > 0 OR INSTR(v_q, 'MONTH') > 0 THEN
            v_cnt := 0;
            FOR r IN (
                SELECT district_name, province_name, yr, mo, avg_temp_c, avg_humidity_pct,
                       total_precip_mm, optimal_days, dominant_climate_bucket, confirmed_cases
                FROM v_q2_climate_seasonality_impact
                ORDER BY yr DESC NULLS LAST, mo DESC NULLS LAST, confirmed_cases DESC
                FETCH FIRST v_lim ROWS ONLY
            ) LOOP
                v_cnt := v_cnt + 1;
                DBMS_OUTPUT.PUT_LINE(
                    r.district_name || ' | ' || NVL(TO_CHAR(r.yr), '-') || '-' || LPAD(NVL(TO_CHAR(r.mo), '00'), 2, '0') ||
                    ' | Temp: ' || NVL(TO_CHAR(r.avg_temp_c), 'N/A') || 'C' ||
                    ' | Hum: ' || NVL(TO_CHAR(r.avg_humidity_pct), 'N/A') || '%' ||
                    ' | Rain: ' || NVL(TO_CHAR(r.total_precip_mm), 'N/A') || 'mm' ||
                    ' | OptDays: ' || NVL(TO_CHAR(r.optimal_days), '0') ||
                    ' | Bucket: ' || NVL(r.dominant_climate_bucket, 'N/A') ||
                    ' | Cases: ' || r.confirmed_cases
                );
            END LOOP;

        -- Route 4: Vector control (bed nets / IRS)
        ELSIF INSTR(v_q, 'VECTOR') > 0 OR INSTR(v_q, 'NET') > 0 OR INSTR(v_q, 'IRS') > 0 OR INSTR(v_q, 'SPRAY') > 0 THEN
            v_cnt := 0;
            FOR r IN (
                SELECT district_name, province_name, campaign_cycle, net_coverage_pct,
                       irs_coverage_pct, avg_vc_coverage_pct, coverage_tier, incidence_per_1000
                FROM v_q3_vector_control_impact
                ORDER BY avg_vc_coverage_pct ASC NULLS LAST, incidence_per_1000 DESC
                FETCH FIRST v_lim ROWS ONLY
            ) LOOP
                v_cnt := v_cnt + 1;
                DBMS_OUTPUT.PUT_LINE(
                    r.district_name || ' (' || r.province_name || ') | Cycle: ' || NVL(r.campaign_cycle, 'NONE') ||
                    ' | Net: ' || NVL(TO_CHAR(r.net_coverage_pct), 'N/A') || '%' ||
                    ' | IRS: ' || NVL(TO_CHAR(r.irs_coverage_pct), 'N/A') || '%' ||
                    ' | Tier: ' || r.coverage_tier ||
                    ' | Incidence: ' || r.incidence_per_1000 || '/1,000'
                );
            END LOOP;

        -- Route 5: Alerts / unacknowledged warnings / ACT stockouts
        ELSIF INSTR(v_q, 'ALERT') > 0 OR INSTR(v_q, 'WARNING') > 0 OR INSTR(v_q, 'STOCK') > 0 OR INSTR(v_q, 'ACT') > 0 THEN
            v_cnt := 0;
            FOR r IN (
                SELECT alert_id, district_name, NVL(facility_name, 'DISTRICT') AS fac_name,
                       alert_type, alert_status, ack_state, days_open,
                       act_stock_on_hand, act_min_safety_stock, stock_status
                FROM v_q4_alerts_and_stock_risk
                ORDER BY days_open DESC NULLS LAST, alert_id DESC
                FETCH FIRST v_lim ROWS ONLY
            ) LOOP
                v_cnt := v_cnt + 1;
                DBMS_OUTPUT.PUT_LINE(
                    'Alert#' || NVL(TO_CHAR(r.alert_id), 'STOCK') || ' | ' || r.district_name ||
                    ' | ' || r.fac_name || ' | ' || NVL(r.alert_type, 'STOCK_CHECK') ||
                    ' | ' || NVL(r.alert_status, 'N/A') || ' (' || NVL(r.ack_state, 'N/A') || ')' ||
                    ' | Stock: ' || NVL(TO_CHAR(r.act_stock_on_hand), 'N/A') ||
                    '/' || NVL(TO_CHAR(r.act_min_safety_stock), 'N/A') || ' [' || r.stock_status || ']'
                );
            END LOOP;

            IF v_cnt = 0 THEN
                DBMS_OUTPUT.PUT_LINE('No open/acknowledged alerts or low-ACT-stock risks currently in V_Q4_ALERTS_AND_STOCK_RISK.');
            END IF;

        -- Route 6: Default / 4-week forecast & general overview
        ELSE
            v_cnt := 0;
            FOR r IN (
                SELECT district_name, province_name, method_a_4wk_cases_ma, method_b_4wk_cases_adj,
                       method_a_act_doses_needed, method_b_act_doses_needed,
                       current_act_stock, forecast_stock_status
                FROM v_q6_four_week_forecast
                ORDER BY method_b_4wk_cases_adj DESC, district_name
                FETCH FIRST v_lim ROWS ONLY
            ) LOOP
                v_cnt := v_cnt + 1;
                DBMS_OUTPUT.PUT_LINE(
                    r.district_name || ' (' || r.province_name || ')' ||
                    ' | 4w MA: ' || r.method_a_4wk_cases_ma ||
                    ' | 4w Adj: ' || r.method_b_4wk_cases_adj ||
                    ' | ACT Need (A/B): ' || r.method_a_act_doses_needed || '/' || r.method_b_act_doses_needed ||
                    ' | Stock: ' || r.current_act_stock ||
                    ' | ' || r.forecast_stock_status
                );
            END LOOP;
        END IF;
    END ask;

END ask_your_system_pkg;
/