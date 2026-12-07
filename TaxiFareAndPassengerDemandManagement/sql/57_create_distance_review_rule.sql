-- Step 29.4: Flag accepted trips with a recorded distance over 30 miles.

CREATE OR REPLACE FUNCTION FN_IS_LONG_TRIP (
    p_distance_miles IN NUMBER
)
RETURN NUMBER DETERMINISTIC
IS
BEGIN
    IF p_distance_miles > 30 THEN
        RETURN 1;
    END IF;

    RETURN 0;
END FN_IS_LONG_TRIP;
/

CREATE OR REPLACE VIEW VW_LONG_TRIP_REVIEW AS
SELECT
    trip_id,
    staging_id,
    pickup_datetime,
    trip_distance,
    trip_duration_minutes,
    fare_amount
FROM taxi_trips
WHERE FN_IS_LONG_TRIP(trip_distance) = 1
WITH READ ONLY;

-- Verify the exact boundary and check the flagged trips
-- against the independent counts from script 56.
PROMPT DISTANCE REVIEW CHECK - 1 means flagged, 0 means unflagged

SELECT
    FN_IS_LONG_TRIP(30)     AS flag_at_30,
    FN_IS_LONG_TRIP(30.001) AS flag_above_30,
    COUNT(*)                AS flagged_trips,
    MAX(trip_distance)      AS max_flagged_miles
FROM vw_long_trip_review;