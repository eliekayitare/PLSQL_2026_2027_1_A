-- =============================================================================
-- Name         : Cyomoro Ruzigana Kenny
-- ID           : 29323
-- Document     : 08_prediction.sql  —  Prediction Package (Two Methods) 
-- Description  : Implements and compares two prediction methods entirely
--                in Oracle PL/SQL:
--                  Method A – 4-Week Moving Average
--                  Method B – Simple Linear Regression (OLS) on weekly totals
--                Both methods forecast next week's expected total delay
--                minutes per route.  The system uses the forecast to flag
--                high-risk routes for standby bus deployment.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- =============================================================================
-- DROP EXISTING OBJECTS
-- =============================================================================
BEGIN
    FOR v IN (SELECT view_name FROM user_views
              WHERE view_name IN ('V_WEEKLY_ROUTE_DELAYS','V_ROUTE_PREDICTIONS')) LOOP
        EXECUTE IMMEDIATE 'DROP VIEW ' || v.view_name;
    END LOOP;
END;
/
BEGIN
    FOR t IN (SELECT table_name FROM user_tables
              WHERE table_name = 'ROUTE_PREDICTIONS') LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS';
    END LOOP;
END;
/
BEGIN
    FOR s IN (SELECT sequence_name FROM user_sequences
              WHERE sequence_name = 'SEQ_ROUTE_PREDICTIONS') LOOP
        EXECUTE IMMEDIATE 'DROP SEQUENCE ' || s.sequence_name;
    END LOOP;
END;
/

-- =============================================================================
-- SUPPORT TABLE: ROUTE_PREDICTIONS
-- Stores the forecast output so it can be queried by the AI feature and the
-- system (e.g. trigger warnings for dispatchers).
-- =============================================================================
CREATE SEQUENCE SEQ_ROUTE_PREDICTIONS START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;

CREATE TABLE ROUTE_PREDICTIONS (
    prediction_id      NUMBER         CONSTRAINT PK_ROUTE_PREDICTIONS PRIMARY KEY,
    route_no           VARCHAR2(10)   NOT NULL,
    forecast_week      VARCHAR2(10)   NOT NULL,  
    method             VARCHAR2(20)   NOT NULL, 
    predicted_delay    NUMBER(10,2),
    actual_delay       NUMBER(10,2),   
    is_high_risk       VARCHAR2(3)    DEFAULT 'NO' NOT NULL,
    computed_date      DATE           DEFAULT SYSDATE NOT NULL,
    -- constraints
    CONSTRAINT CK_RP_METHOD   CHECK (method IN ('4WK_MOVING_AVG','LINEAR_REG')),
    CONSTRAINT CK_RP_RISK     CHECK (is_high_risk IN ('YES','NO')),
    CONSTRAINT UQ_RP_ROUTE_WK UNIQUE (route_no, forecast_week, method)
);


CREATE OR REPLACE VIEW V_WEEKLY_ROUTE_DELAYS AS
SELECT
    br.route_no,
    TO_CHAR(dl.delay_date, 'IYYY')                        AS iso_year,
    TO_CHAR(dl.delay_date, 'IW')                          AS iso_week,
    TO_CHAR(dl.delay_date, 'IYYY') || '-' ||
        LPAD(TO_CHAR(dl.delay_date,'IW'),2,'0')           AS year_week,
    MIN(dl.delay_date)                                    AS week_start,
    COUNT(dl.delay_id)                                    AS incident_count,
    SUM(dl.min_delay)                                     AS total_delay_min,
    ROUND(AVG(dl.min_delay),1)                            AS avg_delay_min
FROM   DELAY_LOGS  dl
JOIN   TRIPS       t  ON dl.trip_id   = t.trip_id
JOIN   BUS_ROUTES  br ON t.route_id   = br.route_id
GROUP  BY br.route_no,
          TO_CHAR(dl.delay_date,'IYYY'),
          TO_CHAR(dl.delay_date,'IW'),
          TO_CHAR(dl.delay_date,'IYYY') || '-' || LPAD(TO_CHAR(dl.delay_date,'IW'),2,'0');

-- =============================================================================
-- PREDICTION VIEW: V_ROUTE_PREDICTIONS
-- =============================================================================
CREATE OR REPLACE VIEW V_ROUTE_PREDICTIONS AS
SELECT
    rp.route_no,
    NVL(br.route_name, 'Route ' || rp.route_no) AS route_name,
    rp.forecast_week,
    rp.method,
    ROUND(rp.predicted_delay, 1)                AS predicted_delay_min,
    rp.is_high_risk,
    rp.computed_date
FROM   ROUTE_PREDICTIONS rp
LEFT JOIN BUS_ROUTES br ON rp.route_no = br.route_no;

-- =============================================================================
-- PREDICTION PACKAGE: BUS_PREDICT_PKG
-- =============================================================================

CREATE OR REPLACE PACKAGE BUS_PREDICT_PKG IS

    -- Compute predictions for all active routes using both methods.
    -- p_forecast_week: target week in 'YYYY-WW' format (default = current + 1)
    -- p_high_risk_threshold: total predicted delay minutes above which a route
    --                        is flagged for standby buses.
    PROCEDURE run_predictions (
        p_forecast_week       IN VARCHAR2 DEFAULT NULL,
        p_high_risk_threshold IN NUMBER   DEFAULT 500
    );

    -- Display a formatted comparison of both methods.
    PROCEDURE show_prediction_report;

    -- Warn dispatchers about high-risk routes (called by the ops interface).
    PROCEDURE warn_high_risk_routes (p_username IN VARCHAR2);

END BUS_PREDICT_PKG;
/

CREATE OR REPLACE PACKAGE BODY BUS_PREDICT_PKG IS

    -- -------------------------------------------------------------------------
    -- Private: 4-week moving average for one route
    -- Returns NULL if fewer than 4 weeks of history exist.
    -- -------------------------------------------------------------------------
    FUNCTION moving_avg_4wk (
        p_route_no    IN VARCHAR2,
        p_before_week IN VARCHAR2    -- 'YYYY-WW' – exclude this week and later
    ) RETURN NUMBER IS
        v_avg NUMBER;
    BEGIN
        SELECT ROUND(AVG(total_delay_min), 2)
        INTO   v_avg
        FROM  (
            SELECT total_delay_min
            FROM   V_WEEKLY_ROUTE_DELAYS
            WHERE  route_no  = p_route_no
              AND  year_week  < p_before_week
            ORDER  BY year_week DESC
            FETCH  FIRST 4 ROWS ONLY
        );
        RETURN v_avg;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END moving_avg_4wk;

    -- -------------------------------------------------------------------------
    -- Private: simple OLS linear regression for one route
    -- Fits y = a + b*x where x = week index (1,2,3,...), y = total_delay_min.
    -- Returns predicted value for x = n_weeks + 1.
    -- -------------------------------------------------------------------------
    FUNCTION linear_regression (
        p_route_no    IN VARCHAR2,
        p_before_week IN VARCHAR2
    ) RETURN NUMBER IS
        v_n     NUMBER;
        v_sum_x NUMBER;
        v_sum_y NUMBER;
        v_sum_xy NUMBER;
        v_sum_x2 NUMBER;
        v_b     NUMBER;
        v_a     NUMBER;
        v_pred  NUMBER;
    BEGIN
        SELECT COUNT(*),
               SUM(rn),
               SUM(total_delay_min),
               SUM(rn * total_delay_min),
               SUM(rn * rn)
        INTO   v_n, v_sum_x, v_sum_y, v_sum_xy, v_sum_x2
        FROM  (
            SELECT total_delay_min,
                   ROWNUM AS rn
            FROM  (
                SELECT total_delay_min
                FROM   V_WEEKLY_ROUTE_DELAYS
                WHERE  route_no  = p_route_no
                  AND  year_week  < p_before_week
                ORDER  BY year_week ASC
            )
        );

        IF v_n < 2 THEN RETURN NULL; END IF;

        IF (v_n * v_sum_x2 - v_sum_x * v_sum_x) = 0 THEN RETURN NULL; END IF;

        v_b := (v_n * v_sum_xy - v_sum_x * v_sum_y) /
               (v_n * v_sum_x2 - v_sum_x * v_sum_x);

        v_a := (v_sum_y - v_b * v_sum_x) / v_n;

        v_pred := v_a + v_b * (v_n + 1);

        RETURN GREATEST(ROUND(v_pred, 2), 0);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END linear_regression;

    -- =========================================================================
    -- RUN_PREDICTIONS
    -- =========================================================================
    PROCEDURE run_predictions (
        p_forecast_week       IN VARCHAR2 DEFAULT NULL,
        p_high_risk_threshold IN NUMBER   DEFAULT 500
    ) IS
        v_target_week  VARCHAR2(10);
        v_ma_pred      NUMBER;
        v_lr_pred      NUMBER;
        v_is_high_ma   VARCHAR2(3);
        v_is_high_lr   VARCHAR2(3);
        v_count        NUMBER := 0;
    BEGIN
        -- Default: next ISO week from the latest date in the data
        IF p_forecast_week IS NULL THEN
            SELECT TO_CHAR(MAX(delay_date) + 7, 'IYYY') || '-' ||
                   LPAD(TO_CHAR(MAX(delay_date) + 7, 'IW'), 2, '0')
            INTO   v_target_week
            FROM   DELAY_LOGS;
        ELSE
            v_target_week := p_forecast_week;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Running predictions for week: ' || v_target_week);

        -- Delete existing predictions for this week so we can re-run safely
        DELETE FROM ROUTE_PREDICTIONS WHERE forecast_week = v_target_week;

        -- Loop over every route that has data
        FOR r IN (
            SELECT DISTINCT route_no
            FROM   V_WEEKLY_ROUTE_DELAYS
            ORDER  BY route_no
        ) LOOP
            v_ma_pred    := moving_avg_4wk   (r.route_no, v_target_week);
            v_lr_pred    := linear_regression(r.route_no, v_target_week);

            IF v_ma_pred IS NOT NULL THEN
                v_is_high_ma := CASE WHEN v_ma_pred >= p_high_risk_threshold THEN 'YES' ELSE 'NO' END;
                INSERT INTO ROUTE_PREDICTIONS (
                    prediction_id, route_no, forecast_week, method,
                    predicted_delay, is_high_risk
                ) VALUES (
                    SEQ_ROUTE_PREDICTIONS.NEXTVAL,
                    r.route_no, v_target_week, '4WK_MOVING_AVG',
                    v_ma_pred, v_is_high_ma
                );
            END IF;

            IF v_lr_pred IS NOT NULL THEN
                v_is_high_lr := CASE WHEN v_lr_pred >= p_high_risk_threshold THEN 'YES' ELSE 'NO' END;
                INSERT INTO ROUTE_PREDICTIONS (
                    prediction_id, route_no, forecast_week, method,
                    predicted_delay, is_high_risk
                ) VALUES (
                    SEQ_ROUTE_PREDICTIONS.NEXTVAL,
                    r.route_no, v_target_week, 'LINEAR_REG',
                    v_lr_pred, v_is_high_lr
                );
            END IF;

            v_count := v_count + 1;
        END LOOP;

        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Predictions generated for ' || v_count || ' routes.');
        DBMS_OUTPUT.PUT_LINE('High-risk threshold: ' || p_high_risk_threshold || ' min.');

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('ERROR in run_predictions: ' || SQLERRM);
            RAISE;
    END run_predictions;

    -- =========================================================================
    -- SHOW_PREDICTION_REPORT
    -- =========================================================================
    PROCEDURE show_prediction_report IS
        v_week VARCHAR2(10);
    BEGIN
        SELECT MAX(forecast_week) INTO v_week FROM ROUTE_PREDICTIONS;

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('=================================================================');
        DBMS_OUTPUT.PUT_LINE(' PREDICTION REPORT — Forecast Week: ' || NVL(v_week,'(none)'));
        DBMS_OUTPUT.PUT_LINE(' Comparing Method A (4-Week Moving Avg) vs Method B (Linear Reg)');
        DBMS_OUTPUT.PUT_LINE('=================================================================');
        DBMS_OUTPUT.PUT_LINE(
            RPAD('Route',8) ||
            LPAD('MovingAvg',12) || LPAD('MA Risk',9) ||
            LPAD('LinearReg',12) || LPAD('LR Risk',9)
        );
        DBMS_OUTPUT.PUT_LINE(RPAD('-',50,'-'));

        FOR r IN (
            SELECT ma.route_no,
                   ma.predicted_delay    AS ma_pred,
                   ma.is_high_risk       AS ma_risk,
                   lr.predicted_delay    AS lr_pred,
                   lr.is_high_risk       AS lr_risk
            FROM   ROUTE_PREDICTIONS ma
            LEFT JOIN ROUTE_PREDICTIONS lr
                ON  ma.route_no      = lr.route_no
                AND lr.method        = 'LINEAR_REG'
                AND lr.forecast_week = ma.forecast_week
            WHERE  ma.method        = '4WK_MOVING_AVG'
              AND  ma.forecast_week = v_week
            ORDER  BY ma.predicted_delay DESC
            FETCH  FIRST 20 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.route_no,8) ||
                LPAD(NVL(TO_CHAR(r.ma_pred),'N/A'),12) ||
                LPAD(NVL(r.ma_risk,'NO'),9) ||
                LPAD(NVL(TO_CHAR(r.lr_pred),'N/A'),12) ||
                LPAD(NVL(r.lr_risk,'NO'),9)
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE(' Routes flagged HIGH RISK by BOTH methods:');
        FOR r IN (
            SELECT DISTINCT ma.route_no
            FROM   ROUTE_PREDICTIONS ma
            JOIN   ROUTE_PREDICTIONS lr
                ON  ma.route_no = lr.route_no
                AND lr.method   = 'LINEAR_REG'
                AND lr.forecast_week = ma.forecast_week
            WHERE  ma.method        = '4WK_MOVING_AVG'
              AND  ma.forecast_week  = v_week
              AND  ma.is_high_risk   = 'YES'
              AND  lr.is_high_risk   = 'YES'
            ORDER  BY 1
        ) LOOP
            DBMS_OUTPUT.PUT_LINE('   ROUTE ' || r.route_no ||
                                 ' — STANDBY BUS RECOMMENDED');
        END LOOP;
    END show_prediction_report;

    -- =========================================================================
    -- WARN_HIGH_RISK_ROUTES
    -- =========================================================================
    PROCEDURE warn_high_risk_routes (p_username IN VARCHAR2) IS
        v_week VARCHAR2(10);
    BEGIN
        BUS_UTIL_PKG.check_active(p_username);

        SELECT MAX(forecast_week) INTO v_week FROM ROUTE_PREDICTIONS;

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('=== HIGH-RISK ROUTE WARNINGS — Week ' || NVL(v_week,'N/A') || ' ===');

        FOR r IN (
            SELECT DISTINCT rp.route_no,
                   NVL(br.route_name,'Route '||rp.route_no) AS rname
            FROM   ROUTE_PREDICTIONS rp
            LEFT JOIN BUS_ROUTES br ON rp.route_no = br.route_no
            WHERE  rp.is_high_risk   = 'YES'
              AND  rp.forecast_week  = v_week
            ORDER  BY rp.route_no
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                '  WARNING: Route ' || r.route_no || ' (' || r.rname || ')' ||
                ' is forecast HIGH RISK — deploy standby bus.'
            );
        END LOOP;
    END warn_high_risk_routes;

END BUS_PREDICT_PKG;
/

-- =============================================================================
-- RUN PREDICTIONS NOW
-- =============================================================================
BEGIN
    BUS_PREDICT_PKG.run_predictions(
        p_forecast_week       => NULL,   -- auto-detects next week from data
        p_high_risk_threshold => 500     -- routes with > 500 predicted delay min
    );
END;
/

BEGIN
    BUS_PREDICT_PKG.show_prediction_report;
END;
/
