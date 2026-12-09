-- Capture complete trip values and the Operator for every accepted-trip update.
CREATE TRIGGER trg_audit_taxi_trip_update
AFTER UPDATE ON taxi_trips
FOR EACH ROW
DECLARE
    v_actor NUMBER;
BEGIN
    v_actor := pkg_taxi_trip_recycle.require_operator();
    INSERT INTO audit_log (
        audit_id, user_id, db_username, action_type, table_name,
        record_id, old_values, new_values
    ) VALUES (
        seq_audit_log.NEXTVAL, v_actor, SYS_CONTEXT('USERENV', 'SESSION_USER'),
        'TRIP_UPDATED', 'TAXI_TRIPS', TO_CHAR(:OLD.trip_id),
        JSON_OBJECT(
            'TRIP_ID' VALUE :OLD.trip_id,
            'STAGING_ID' VALUE :OLD.staging_id,
            'VENDOR_ID' VALUE :OLD.vendor_id,
            'PICKUP_DATETIME' VALUE :OLD.pickup_datetime,
            'DROPOFF_DATETIME' VALUE :OLD.dropoff_datetime,
            'PASSENGER_COUNT' VALUE :OLD.passenger_count,
            'TRIP_DISTANCE' VALUE :OLD.trip_distance,
            'RATECODE_ID' VALUE :OLD.ratecode_id,
            'STORE_AND_FWD_FLAG' VALUE :OLD.store_and_fwd_flag,
            'PU_LOCATION_ID' VALUE :OLD.pu_location_id,
            'DO_LOCATION_ID' VALUE :OLD.do_location_id,
            'PAYMENT_TYPE_ID' VALUE :OLD.payment_type_id,
            'FARE_AMOUNT' VALUE :OLD.fare_amount,
            'EXTRA' VALUE :OLD.extra,
            'MTA_TAX' VALUE :OLD.mta_tax,
            'TIP_AMOUNT' VALUE :OLD.tip_amount,
            'TOLLS_AMOUNT' VALUE :OLD.tolls_amount,
            'IMPROVEMENT_SURCHARGE' VALUE :OLD.improvement_surcharge,
            'TOTAL_AMOUNT' VALUE :OLD.total_amount,
            'CONGESTION_SURCHARGE' VALUE :OLD.congestion_surcharge,
            'AIRPORT_FEE' VALUE :OLD.airport_fee,
            'CBD_CONGESTION_FEE' VALUE :OLD.cbd_congestion_fee,
            'TRIP_DURATION_MINUTES' VALUE :OLD.trip_duration_minutes
            RETURNING CLOB
        ),
        JSON_OBJECT(
            'TRIP_ID' VALUE :NEW.trip_id,
            'STAGING_ID' VALUE :NEW.staging_id,
            'VENDOR_ID' VALUE :NEW.vendor_id,
            'PICKUP_DATETIME' VALUE :NEW.pickup_datetime,
            'DROPOFF_DATETIME' VALUE :NEW.dropoff_datetime,
            'PASSENGER_COUNT' VALUE :NEW.passenger_count,
            'TRIP_DISTANCE' VALUE :NEW.trip_distance,
            'RATECODE_ID' VALUE :NEW.ratecode_id,
            'STORE_AND_FWD_FLAG' VALUE :NEW.store_and_fwd_flag,
            'PU_LOCATION_ID' VALUE :NEW.pu_location_id,
            'DO_LOCATION_ID' VALUE :NEW.do_location_id,
            'PAYMENT_TYPE_ID' VALUE :NEW.payment_type_id,
            'FARE_AMOUNT' VALUE :NEW.fare_amount,
            'EXTRA' VALUE :NEW.extra,
            'MTA_TAX' VALUE :NEW.mta_tax,
            'TIP_AMOUNT' VALUE :NEW.tip_amount,
            'TOLLS_AMOUNT' VALUE :NEW.tolls_amount,
            'IMPROVEMENT_SURCHARGE' VALUE :NEW.improvement_surcharge,
            'TOTAL_AMOUNT' VALUE :NEW.total_amount,
            'CONGESTION_SURCHARGE' VALUE :NEW.congestion_surcharge,
            'AIRPORT_FEE' VALUE :NEW.airport_fee,
            'CBD_CONGESTION_FEE' VALUE :NEW.cbd_congestion_fee,
            'TRIP_DURATION_MINUTES' VALUE :NEW.trip_duration_minutes
            RETURNING CLOB
        )
    );
END;
/
SHOW ERRORS TRIGGER trg_audit_taxi_trip_update
