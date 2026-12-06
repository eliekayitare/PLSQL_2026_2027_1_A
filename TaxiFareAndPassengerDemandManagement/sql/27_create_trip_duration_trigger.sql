
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 27_create_trip_duration_trigger.sql
-- PURPOSE: Automatically calculate trip duration
-- DATABASE: Oracle Database 21c XE
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_SET_TRIP_DURATION

BEFORE INSERT OR UPDATE OF
    PICKUP_DATETIME,
    DROPOFF_DATETIME,
    TRIP_DURATION_MINUTES

ON TAXI_TRIPS

FOR EACH ROW

DECLARE
    v_time_difference INTERVAL DAY(9) TO SECOND(6);

BEGIN

    -- Reject an invalid trip time range.
    IF :NEW.DROPOFF_DATETIME <= :NEW.PICKUP_DATETIME THEN

        RAISE_APPLICATION_ERROR(
            -20051,
            'Invalid trip duration: drop-off must be ' ||
            'later than pickup.'
        );

    END IF;

    -- Calculate the exact difference between timestamps.
    v_time_difference :=
        :NEW.DROPOFF_DATETIME - :NEW.PICKUP_DATETIME;

    -- Convert days, hours, minutes and seconds
    -- into total minutes, rounded to two decimals.
    :NEW.TRIP_DURATION_MINUTES := ROUND(
          EXTRACT(DAY FROM v_time_difference) * 1440
        + EXTRACT(HOUR FROM v_time_difference) * 60
        + EXTRACT(MINUTE FROM v_time_difference)
        + EXTRACT(SECOND FROM v_time_difference) / 60,
        2
    );

END TRG_SET_TRIP_DURATION;
/

-- ============================================================
-- VERIFY TRIGGER STATUS
-- ============================================================

SELECT
    TRIGGER_NAME,
    TRIGGER_TYPE,
    TRIGGERING_EVENT,
    TABLE_NAME,
    STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME = 'TRG_SET_TRIP_DURATION';

-- ============================================================
-- VERIFY COMPILATION
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_SET_TRIP_DURATION';

-- ============================================================
-- CHECK COMPILATION ERRORS
-- ============================================================

SELECT
    NAME,
    TYPE,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'TRG_SET_TRIP_DURATION'
ORDER BY SEQUENCE;
