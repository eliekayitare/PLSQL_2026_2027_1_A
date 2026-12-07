SET SERVEROUTPUT ON

DECLARE
    v_trip_id    taxi_trips.trip_id%TYPE;
    v_saved_code taxi_trips.payment_type_id%TYPE;

    e_missing_parent EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_missing_parent, -2291);
BEGIN
    SAVEPOINT payment_rule_test;

    SELECT trip_id
    INTO v_trip_id
    FROM taxi_trips
    WHERE trip_id = (SELECT MIN(trip_id) FROM taxi_trips)
    FOR UPDATE;

    -- 1. A trip can have a missing payment code.
    UPDATE taxi_trips
    SET payment_type_id = NULL
    WHERE trip_id = v_trip_id
    RETURNING payment_type_id INTO v_saved_code;

    IF v_saved_code IS NOT NULL THEN
        RAISE_APPLICATION_ERROR(-20071, 'Expected a NULL payment code.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('PASS 1 - Missing payment code was allowed.');

    -- 2. Code 5 is the registered lookup value for Unknown.
    UPDATE taxi_trips
    SET payment_type_id = 5
    WHERE trip_id = v_trip_id
    RETURNING payment_type_id INTO v_saved_code;

    IF v_saved_code IS NULL OR v_saved_code <> 5 THEN
        RAISE_APPLICATION_ERROR(-20072, 'Expected payment code 5.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('PASS 2 - Registered code 5 (Unknown) was allowed.');

    -- 3. An unregistered code must raise the foreign-key error.
    BEGIN
        UPDATE taxi_trips
        SET payment_type_id = 99
        WHERE trip_id = v_trip_id;

        RAISE_APPLICATION_ERROR(-20073, 'Unexpectedly accepted payment code 99.');
    EXCEPTION
        WHEN e_missing_parent THEN
            DBMS_OUTPUT.PUT_LINE('PASS 3 - Foreign key blocked payment code 99.');
    END;

    ROLLBACK TO payment_rule_test;
    DBMS_OUTPUT.PUT_LINE('Test changes rolled back. Original payment code restored.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO payment_rule_test;
        RAISE;
END;
/