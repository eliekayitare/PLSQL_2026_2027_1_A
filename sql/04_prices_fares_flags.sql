-- =====================================================
-- Script 04: prices, fares and flags (rules R4, R5, R6)
-- Run as BIKESHARE after script 03. Press F5.
-- =====================================================

SET SERVEROUTPUT ON


-- ===== PART 1: PRICES =====
-- The data has NO prices, so the prices are YOUR business decision.
-- The numbers below are only EXAMPLES. Choose your own and be ready to
-- explain them: fare = base fee of the pass + price per minute x minutes.

UPDATE bike_types SET rate_per_minute = 0.10 WHERE bike_type_name = 'standard';
UPDATE bike_types SET rate_per_minute = 0.25 WHERE bike_type_name = 'electric';

UPDATE pass_plans SET base_fee = 1.50 WHERE plan_duration_days = 1;   -- pay per ride
UPDATE pass_plans SET base_fee = 0    WHERE plan_duration_days > 1;   -- monthly / annual passes

COMMIT;

SELECT * FROM bike_types;
SELECT * FROM pass_plans;


-- ===== PART 2: TWO SMALL FUNCTIONS =====

-- The fare formula lives in ONE place. To change how fares are calculated,
-- change only this function.
CREATE OR REPLACE FUNCTION fn_fare (p_base_fee NUMBER, p_rate NUMBER, p_minutes NUMBER)
RETURN NUMBER IS
BEGIN
    RETURN ROUND(p_base_fee + p_rate * p_minutes, 2);
END;
/

-- The long trip limit (rule R5) also lives in ONE place: 180 minutes = 3 hours.
CREATE OR REPLACE FUNCTION fn_long_trip_limit
RETURN NUMBER IS
BEGIN
    RETURN 180;
END;
/


-- ===== PART 3: CALCULATE THE FARE OF EVERY TRIP =====
-- Only trips that do not have a fare yet.

CREATE OR REPLACE PROCEDURE calc_all_fares IS
BEGIN
    INSERT INTO fares (fare_id, trip_id, amount)
    SELECT seq_fares.NEXTVAL, x.trip_id, x.amount
    FROM (SELECT t.trip_id,
                 fn_fare(p.base_fee, bt.rate_per_minute, t.duration_min) AS amount
          FROM trips t
          JOIN pass_plans p  ON p.plan_id = t.plan_id
          JOIN bikes b       ON b.bike_id = t.bike_id
          JOIN bike_types bt ON bt.bike_type_id = b.bike_type_id
          WHERE t.trip_id NOT IN (SELECT trip_id FROM fares)) x;

    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' fares calculated');
    COMMIT;
END;
/


-- ===== PART 4: FLAG THE TRIPS THAT NEED A REVIEW =====

-- An index makes the overlap search faster
CREATE INDEX idx_trips_bike ON trips (bike_id);

-- Rule R5: trips longer than the limit
CREATE OR REPLACE PROCEDURE flag_long_trips IS
BEGIN
    INSERT INTO trip_flags (flag_id, trip_id, flag_type)
    SELECT seq_trip_flags.NEXTVAL, x.trip_id, 'LONG_TRIP'
    FROM (SELECT trip_id
          FROM trips
          WHERE duration_min > fn_long_trip_limit
            AND trip_id NOT IN (SELECT trip_id FROM trip_flags WHERE flag_type = 'LONG_TRIP')) x;

    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' long trips flagged');
    COMMIT;
END;
/

-- Rule R6: the same bike on two trips at the same time.
-- a and b are two trips of the same bike. They overlap when each one
-- starts before the other one ends. We flag the second trip (b).
CREATE OR REPLACE PROCEDURE flag_bike_overlaps IS
BEGIN
    INSERT INTO trip_flags (flag_id, trip_id, flag_type)
    SELECT seq_trip_flags.NEXTVAL, x.trip_id, 'BIKE_OVERLAP'
    FROM (SELECT DISTINCT b.trip_id
          FROM trips a
          JOIN trips b ON a.bike_id = b.bike_id
                      AND a.trip_id < b.trip_id
                      AND a.start_time < b.end_time
                      AND b.start_time < a.end_time
          WHERE b.trip_id NOT IN (SELECT trip_id FROM trip_flags WHERE flag_type = 'BIKE_OVERLAP')) x;

    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' overlapping trips flagged');
    COMMIT;
END;
/


-- ===== PART 5: RUN THEM =====

BEGIN
    calc_all_fares;
    flag_long_trips;
    flag_bike_overlaps;
END;
/

-- CHECKS
SELECT COUNT(*) AS trips FROM trips;
SELECT COUNT(*) AS fares FROM fares;
SELECT flag_type, COUNT(*) AS total FROM trip_flags GROUP BY flag_type;
SELECT * FROM fares FETCH FIRST 5 ROWS ONLY;
