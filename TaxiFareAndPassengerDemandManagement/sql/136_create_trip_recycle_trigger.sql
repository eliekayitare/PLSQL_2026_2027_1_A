-- ============================================================
-- SCRIPT: 136_create_trip_recycle_trigger.sql
-- PURPOSE: Save a deleted trip and its audit record.
-- ============================================================

CREATE TRIGGER trg_taxi_trip_recycle
BEFORE DELETE ON taxi_trips
FOR EACH ROW
DECLARE
    v_actor      NUMBER;
    v_recycle_id NUMBER;
    v_deleted_at TIMESTAMP WITH TIME ZONE;
BEGIN
    v_actor := pkg_taxi_trip_recycle.require_operator();

    v_recycle_id := seq_trip_recycle_bin.NEXTVAL;
    v_deleted_at := SYSTIMESTAMP;

    INSERT INTO taxi_trip_recycle_bin (
        trip_id,
        staging_id,
        vendor_id,
        pickup_datetime,
        dropoff_datetime,
        passenger_count,
        trip_distance,
        ratecode_id,
        store_and_fwd_flag,
        pu_location_id,
        do_location_id,
        payment_type_id,
        fare_amount,
        extra,
        mta_tax,
        tip_amount,
        tolls_amount,
        improvement_surcharge,
        total_amount,
        congestion_surcharge,
        airport_fee,
        cbd_congestion_fee,
        trip_duration_minutes,
        recycle_id,
        deleted_at,
        expires_at,
        deleted_by_user_id,
        deleted_by_db_user
    )
    VALUES (
        :OLD.trip_id,
        :OLD.staging_id,
        :OLD.vendor_id,
        :OLD.pickup_datetime,
        :OLD.dropoff_datetime,
        :OLD.passenger_count,
        :OLD.trip_distance,
        :OLD.ratecode_id,
        :OLD.store_and_fwd_flag,
        :OLD.pu_location_id,
        :OLD.do_location_id,
        :OLD.payment_type_id,
        :OLD.fare_amount,
        :OLD.extra,
        :OLD.mta_tax,
        :OLD.tip_amount,
        :OLD.tolls_amount,
        :OLD.improvement_surcharge,
        :OLD.total_amount,
        :OLD.congestion_surcharge,
        :OLD.airport_fee,
        :OLD.cbd_congestion_fee,
        :OLD.trip_duration_minutes,
        v_recycle_id,
        v_deleted_at,
        v_deleted_at + NUMTODSINTERVAL(30, 'DAY'),
        v_actor,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );

    INSERT INTO audit_log (
        audit_id,
        user_id,
        db_username,
        action_type,
        table_name,
        record_id,
        old_values,
        new_values
    )
    VALUES (
        seq_audit_log.NEXTVAL,
        v_actor,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        'TRIP_RECYCLED',
        'TAXI_TRIPS',
        TO_CHAR(:OLD.trip_id),
        TO_CLOB('STAGING_ID=' || TO_CHAR(:OLD.staging_id)),
        TO_CLOB('RECYCLE_ID=' || TO_CHAR(v_recycle_id))
    );
END;
/

SHOW ERRORS TRIGGER trg_taxi_trip_recycle