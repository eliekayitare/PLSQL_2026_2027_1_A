-- ========================================================
-- FINAL PROJECT: SMART TRANSIT KIGALI
-- PUBLIC BUS ROUTE DELAY AND PASSENGER OPTIMIZATION SYSTEM
--
-- Student Name: MUTWARE Shammah
-- Student ID: 20253SEN015
-- Course: PL/SQL
-- Project: Final Project
-- File: PROCEDURES AND TRIGGERS
-- Source: Original Oracle Database Export
-- ========================================================

--  DDL for Trigger TRG_ALERT_STATUS_AUDIT
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TRIGGER "SMART_TRANSIT"."TRG_ALERT_STATUS_AUDIT"
AFTER UPDATE OF ALERT_STATUS ON TRANSIT_ALERTS
FOR EACH ROW
 WHEN (OLD.ALERT_STATUS <> NEW.ALERT_STATUS) BEGIN
    INSERT INTO TRANSIT_ALERT_AUDIT (
        ALERT_ID,
        OLD_STATUS,
        NEW_STATUS,
        CHANGED_AT
    )
    VALUES (
        :OLD.ALERT_ID,
        :OLD.ALERT_STATUS,
        :NEW.ALERT_STATUS,
        SYSTIMESTAMP
    );
END;

ALTER TRIGGER "SMART_TRANSIT"."TRG_ALERT_STATUS_AUDIT" ENABLE
--------------------------------------------------------
--  DDL for Procedure GENERATE_DELAY_ALERTS
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "SMART_TRANSIT"."GENERATE_DELAY_ALERTS"
AS
BEGIN
    INSERT INTO TRANSIT_ALERTS (
        TRIP_KEY,
        STOP_KEY,
        ALERT_TYPE,
        ALERT_MESSAGE,
        SEVERITY,
        ALERT_STATUS
    )
    SELECT
        t.TRIP_KEY,
        st.STOP_KEY,
        'DELAY',

        CASE
            WHEN v.RECORD_TYPE = 'SIMULATED'
            THEN 'SIMULATED '
            ELSE ''
        END
        || 'arrival delay of '
        || TO_CHAR(ROUND(v.DELAY_MINUTES, 2))
        || ' minutes on route '
        || v.ROUTE_SHORT_NAME
        || ' at '
        || NVL(v.STOP_NAME, 'unknown stop')
        || ' for service date '
        || TO_CHAR(v.SERVICE_DATE, 'YYYY-MM-DD')
        || '.',

        CASE
            WHEN v.DELAY_MINUTES > 15 THEN 'HIGH'
            ELSE 'MEDIUM'
        END,

        'OPEN'

    FROM V_TRIP_DELAYS v
    JOIN ACTUAL_TRIP_TIMES a
        ON a.ACTUAL_TIME_ID = v.ACTUAL_TIME_ID
    JOIN STOP_TIMES st
        ON st.STOP_TIME_KEY = a.STOP_TIME_KEY
    JOIN TRIPS t
        ON t.TRIP_KEY = st.TRIP_KEY

    WHERE v.DELAY_MINUTES > 5

      AND NOT EXISTS (
          SELECT 1
          FROM TRANSIT_ALERTS existing_alert
          WHERE existing_alert.TRIP_KEY = t.TRIP_KEY
            AND existing_alert.STOP_KEY = st.STOP_KEY
            AND existing_alert.ALERT_TYPE = 'DELAY'
            AND existing_alert.ALERT_MESSAGE =
                CASE
                    WHEN v.RECORD_TYPE = 'SIMULATED'
                    THEN 'SIMULATED '
                    ELSE ''
                END
                || 'arrival delay of '
                || TO_CHAR(ROUND(v.DELAY_MINUTES, 2))
                || ' minutes on route '
                || v.ROUTE_SHORT_NAME
                || ' at '
                || NVL(v.STOP_NAME, 'unknown stop')
                || ' for service date '
                || TO_CHAR(v.SERVICE_DATE, 'YYYY-MM-DD')
                || '.'
      );

    DBMS_OUTPUT.PUT_LINE(
        SQL%ROWCOUNT || ' delay alert(s) generated.'
    );
END;
--------------------------------------------------------
--  DDL for Procedure GENERATE_OVERCROWDING_ALERTS
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "SMART_TRANSIT"."GENERATE_OVERCROWDING_ALERTS"
AS
BEGIN
    INSERT INTO TRANSIT_ALERTS (
        TRIP_KEY,
        STOP_KEY,
        ALERT_TYPE,
        ALERT_MESSAGE,
        SEVERITY,
        ALERT_STATUS
    )
    SELECT
        pc.TRIP_KEY,
        pc.STOP_KEY,
        'OVERCROWDING',
        'Passenger capacity exceeded by '
            || v.EXCESS_PASSENGERS
            || ' passengers on route '
            || v.ROUTE_SHORT_NAME,
        CASE
            WHEN v.EXCESS_PASSENGERS >= 10 THEN 'HIGH'
            ELSE 'MEDIUM'
        END,
        'OPEN'
    FROM V_OVERCROWDING v
    JOIN PASSENGER_COUNTS pc
        ON pc.PASSENGER_COUNT_ID = v.PASSENGER_COUNT_ID
    WHERE v.CAPACITY_STATUS = 'OVER_CAPACITY'
      AND NOT EXISTS (
          SELECT 1
          FROM TRANSIT_ALERTS a
          WHERE a.TRIP_KEY = pc.TRIP_KEY
            AND a.STOP_KEY = pc.STOP_KEY
            AND a.ALERT_TYPE = 'OVERCROWDING'
            AND a.ALERT_MESSAGE =
                'Passenger capacity exceeded by '
                || v.EXCESS_PASSENGERS
                || ' passengers on route '
                || v.ROUTE_SHORT_NAME
      );

    DBMS_OUTPUT.PUT_LINE(
        SQL%ROWCOUNT || ' overcrowding alert(s) generated.'
    );
END;
--------------------------------------------------------
--  DDL for Procedure SMART_TRANSIT_CHATBOT
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "SMART_TRANSIT"."SMART_TRANSIT_CHATBOT" (
    P_USER_QUESTION IN VARCHAR2,
    P_USER_TYPE IN VARCHAR2,
    P_BOT_RESPONSE OUT VARCHAR2
)
AS
    V_QUESTION VARCHAR2(1000);
    V_INTENT VARCHAR2(100);
    V_STATUS VARCHAR2(30);
    V_TOTAL NUMBER;
    V_SECOND NUMBER;
    V_THIRD NUMBER;
BEGIN
    V_QUESTION := LOWER(TRIM(NVL(P_USER_QUESTION, ' ')));

    IF INSTR(V_QUESTION, 'overcrowd') > 0 THEN

        SELECT COUNT(*)
        INTO V_TOTAL
        FROM V_OVERCROWDING
        WHERE CAPACITY_STATUS = 'OVER_CAPACITY';

        P_BOT_RESPONSE :=
            'There are ' || V_TOTAL ||
            ' passenger observation(s) exceeding bus capacity.';

        V_INTENT := 'OVERCROWDING';

    ELSIF INSTR(V_QUESTION, 'alert') > 0 THEN

        SELECT COUNT(*)
        INTO V_TOTAL
        FROM TRANSIT_ALERTS
        WHERE ALERT_STATUS = 'OPEN';

        P_BOT_RESPONSE :=
            'There are currently ' || V_TOTAL ||
            ' open transit alert(s).';

        V_INTENT := 'ALERTS';

    ELSIF INSTR(V_QUESTION, 'delay') > 0 THEN

        SELECT COUNT(*), NVL(ROUND(AVG(DELAY_MINUTES), 2), 0)
        INTO V_TOTAL, V_SECOND
        FROM V_TRIP_DELAYS;

        P_BOT_RESPONSE :=
            'There are ' || V_TOTAL ||
            ' recorded arrival observation(s). Average delay: ' ||
            V_SECOND || ' minutes.';

        V_INTENT := 'DELAYS';

    ELSIF INSTR(V_QUESTION, 'passenger') > 0
       OR INSTR(V_QUESTION, 'demand') > 0 THEN

        SELECT
            COUNT(*),
            NVL(SUM(BOARDING_COUNT), 0),
            NVL(SUM(PASSENGERS_ONBOARD), 0)
        INTO V_TOTAL, V_SECOND, V_THIRD
        FROM PASSENGER_COUNTS;

        P_BOT_RESPONSE :=
            'There are ' || V_TOTAL ||
            ' passenger observation(s), with ' ||
            V_SECOND || ' total boardings and ' ||
            V_THIRD || ' total recorded passengers onboard.';

        V_INTENT := 'PASSENGER_DEMAND';

    ELSIF INSTR(V_QUESTION, 'stop') > 0 THEN

        SELECT COUNT(*)
        INTO V_TOTAL
        FROM STOPS;

        P_BOT_RESPONSE :=
            'The database contains ' || V_TOTAL ||
            ' stops across the imported datasets.';

        V_INTENT := 'STOPS';

    ELSIF INSTR(V_QUESTION, 'route') > 0 THEN

        SELECT COUNT(*)
        INTO V_TOTAL
        FROM ROUTES;

        P_BOT_RESPONSE :=
            'The database contains ' || V_TOTAL ||
            ' routes across the imported datasets.';

        V_INTENT := 'ROUTES';

    ELSE

        P_BOT_RESPONSE :=
            'Sorry, I do not understand that question yet. ' ||
            'Try asking about routes, stops, delays, passengers, ' ||
            'overcrowding or alerts.';

        V_INTENT := 'UNKNOWN';

    END IF;

    IF V_INTENT = 'UNKNOWN' THEN
        V_STATUS := 'NOT_UNDERSTOOD';
    ELSE
        V_STATUS := 'ANSWERED';
    END IF;

    INSERT INTO CHATBOT_LOGS (
        USER_TYPE,
        USER_QUESTION,
        BOT_RESPONSE,
        INTENT,
        RESPONSE_STATUS
    )
    VALUES (
        P_USER_TYPE,
        P_USER_QUESTION,
        P_BOT_RESPONSE,
        V_INTENT,
        V_STATUS
    );

END;
--------------------------------------------------------
