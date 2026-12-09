-- Process a new trip or correction using the existing cleaner in one caller-controlled transaction.
CREATE OR REPLACE PACKAGE pkg_operator_trip_entry AUTHID DEFINER AS
    PROCEDURE get_active_count(p_results OUT SYS_REFCURSOR);
    PROCEDURE get_zones(p_results OUT SYS_REFCURSOR);
    PROCEDURE get_edit_source(p_trip_id IN NUMBER, p_results OUT SYS_REFCURSOR);
    PROCEDURE submit_trip(p_trip_id IN NUMBER, p_raw_json IN CLOB,
                          p_results OUT SYS_REFCURSOR, p_reasons OUT SYS_REFCURSOR);
END pkg_operator_trip_entry;
/
SHOW ERRORS PACKAGE pkg_operator_trip_entry

CREATE OR REPLACE PACKAGE BODY pkg_operator_trip_entry AS
    PROCEDURE get_active_count(p_results OUT SYS_REFCURSOR) IS
        v_actor NUMBER;
    BEGIN
        v_actor := pkg_taxi_trip_recycle.require_operator();
        OPEN p_results FOR SELECT COUNT(*) AS active_trips FROM taxi_trips;
    END;

    PROCEDURE get_zones(p_results OUT SYS_REFCURSOR) IS
        v_actor NUMBER;
    BEGIN
        v_actor := pkg_taxi_trip_recycle.require_operator();
        OPEN p_results FOR SELECT location_id, borough, zone_name FROM taxi_zones ORDER BY zone_name, location_id;
    END;

    PROCEDURE get_edit_source(p_trip_id IN NUMBER, p_results OUT SYS_REFCURSOR) IS
        v_actor NUMBER;
    BEGIN
        v_actor := pkg_taxi_trip_recycle.require_operator();
        OPEN p_results FOR
            SELECT t.trip_id, s.raw_vendor_id, s.raw_pickup_datetime, s.raw_dropoff_datetime,
                   s.raw_passenger_count, s.raw_trip_distance, s.raw_ratecode_id,
                   s.raw_store_and_fwd_flag, s.raw_pulocationid, s.raw_dolocationid,
                   s.raw_payment_type, s.raw_fare_amount, s.raw_extra, s.raw_mta_tax,
                   s.raw_tip_amount, s.raw_tolls_amount, s.raw_improvement_surcharge,
                   s.raw_total_amount, s.raw_congestion_surcharge, s.raw_airport_fee,
                   s.raw_cbd_congestion_fee
            FROM taxi_trips t JOIN stg_taxi_trips s ON s.staging_id = t.staging_id
            WHERE t.trip_id = p_trip_id;
    END;

    PROCEDURE submit_trip(p_trip_id IN NUMBER, p_raw_json IN CLOB,
                          p_results OUT SYS_REFCURSOR, p_reasons OUT SYS_REFCURSOR) IS
        v_actor NUMBER;
        v_json JSON_OBJECT_T;
        v_batch_id NUMBER;
        v_staging_id NUMBER;
        v_existing NUMBER;
        v_status stg_taxi_trips.process_status%TYPE;
        v_raw stg_taxi_trips%ROWTYPE;
        v_result_trip_id taxi_trips.trip_id%TYPE;

        FUNCTION raw_value(p_key VARCHAR2, p_max_bytes PLS_INTEGER DEFAULT 40)
        RETURN VARCHAR2 IS
            v_value VARCHAR2(32767);
        BEGIN
            v_value := v_json.get_string(p_key);
            IF LENGTHB(v_value) > p_max_bytes THEN
                RAISE_APPLICATION_ERROR(-20310, 'Input is too long: ' || p_key);
            END IF;
            RETURN v_value;
        END;
    BEGIN
        v_actor := pkg_taxi_trip_recycle.require_operator();
        SAVEPOINT taxi_form_entry;
        BEGIN
            IF p_raw_json IS NULL OR DBMS_LOB.GETLENGTH(p_raw_json) > 10000 THEN
                RAISE_APPLICATION_ERROR(-20311, 'Enter trip details.');
            END IF;
            v_json := JSON_OBJECT_T.parse(p_raw_json);
            IF p_trip_id IS NOT NULL THEN
                IF p_trip_id <= 0 OR p_trip_id <> TRUNC(p_trip_id) THEN
                    RAISE_APPLICATION_ERROR(-20312, 'Enter a valid trip ID.');
                END IF;
                BEGIN
                    SELECT trip_id INTO v_existing FROM taxi_trips
                    WHERE trip_id = p_trip_id FOR UPDATE;
                EXCEPTION WHEN NO_DATA_FOUND THEN
                    RAISE_APPLICATION_ERROR(-20313, 'The active trip was not found.');
                END;
            END IF;

            v_raw.raw_vendor_id := raw_value('vendor_id');
            v_raw.raw_pickup_datetime := raw_value('pickup_datetime');
            v_raw.raw_dropoff_datetime := raw_value('dropoff_datetime');
            v_raw.raw_passenger_count := raw_value('passenger_count');
            v_raw.raw_trip_distance := raw_value('trip_distance');
            v_raw.raw_ratecode_id := raw_value('ratecode_id');
            v_raw.raw_store_and_fwd_flag := raw_value('store_and_fwd_flag', 10);
            v_raw.raw_pulocationid := raw_value('pulocationid');
            v_raw.raw_dolocationid := raw_value('dolocationid');
            v_raw.raw_payment_type := raw_value('payment_type');
            v_raw.raw_fare_amount := raw_value('fare_amount');
            v_raw.raw_extra := raw_value('extra');
            v_raw.raw_mta_tax := raw_value('mta_tax');
            v_raw.raw_tip_amount := raw_value('tip_amount');
            v_raw.raw_tolls_amount := raw_value('tolls_amount');
            v_raw.raw_improvement_surcharge := raw_value('improvement_surcharge');
            v_raw.raw_total_amount := raw_value('total_amount');
            v_raw.raw_congestion_surcharge := raw_value('congestion_surcharge');
            v_raw.raw_airport_fee := raw_value('airport_fee');
            v_raw.raw_cbd_congestion_fee := raw_value('cbd_congestion_fee');

            INSERT INTO import_batches (batch_id, file_name, source_name, file_format,
                                        source_kind, total_records, batch_status)
            VALUES (seq_import_batches.NEXTVAL, 'website-form', 'Website Operator',
                    'FORM', 'FORM', 1, 'PENDING')
            RETURNING batch_id INTO v_batch_id;

            INSERT INTO stg_taxi_trips (
                staging_id, batch_id, source_row_number,
                raw_vendor_id, raw_pickup_datetime, raw_dropoff_datetime,
                raw_passenger_count, raw_trip_distance, raw_ratecode_id,
                raw_store_and_fwd_flag, raw_pulocationid, raw_dolocationid,
                raw_payment_type, raw_fare_amount, raw_extra, raw_mta_tax,
                raw_tip_amount, raw_tolls_amount, raw_improvement_surcharge,
                raw_total_amount, raw_congestion_surcharge, raw_airport_fee,
                raw_cbd_congestion_fee
            ) VALUES (
                seq_stg_taxi_trips.NEXTVAL, v_batch_id, 1,
                v_raw.raw_vendor_id, v_raw.raw_pickup_datetime, v_raw.raw_dropoff_datetime,
                v_raw.raw_passenger_count, v_raw.raw_trip_distance, v_raw.raw_ratecode_id,
                v_raw.raw_store_and_fwd_flag, v_raw.raw_pulocationid, v_raw.raw_dolocationid,
                v_raw.raw_payment_type, v_raw.raw_fare_amount, v_raw.raw_extra, v_raw.raw_mta_tax,
                v_raw.raw_tip_amount, v_raw.raw_tolls_amount, v_raw.raw_improvement_surcharge,
                v_raw.raw_total_amount, v_raw.raw_congestion_surcharge, v_raw.raw_airport_fee,
                v_raw.raw_cbd_congestion_fee
            ) RETURNING staging_id INTO v_staging_id;

            prc_clean_taxi_batch(v_batch_id, 0, p_trip_id);
            SELECT process_status INTO v_status FROM stg_taxi_trips WHERE staging_id = v_staging_id;
            IF v_status = 'ACCEPTED' THEN
                SELECT trip_id INTO v_result_trip_id FROM taxi_trips WHERE staging_id = v_staging_id;
            ELSIF v_status <> 'REJECTED' THEN
                RAISE_APPLICATION_ERROR(-20314, 'Trip processing did not complete.');
            END IF;

            INSERT INTO audit_log (audit_id, user_id, db_username, action_type, table_name, record_id, old_values, new_values)
            VALUES (seq_audit_log.NEXTVAL, v_actor, SYS_CONTEXT('USERENV', 'SESSION_USER'),
                    'TRIP_FORM_SUBMITTED', 'STG_TAXI_TRIPS', TO_CHAR(v_staging_id), NULL,
                    TO_CLOB('STATUS=' || v_status || '; BATCH_ID=' || TO_CHAR(v_batch_id)));

            OPEN p_results FOR SELECT v_staging_id AS staging_id, v_batch_id AS batch_id,
                                      v_status AS process_status, v_result_trip_id AS trip_id FROM dual;
            OPEN p_reasons FOR SELECT error_code, column_name, rejection_reason FROM data_rejection_log
                               WHERE staging_id = v_staging_id ORDER BY rejection_id;
        EXCEPTION WHEN OTHERS THEN
            ROLLBACK TO taxi_form_entry;
            RAISE;
        END;
    END;
END pkg_operator_trip_entry;
/
SHOW ERRORS PACKAGE BODY pkg_operator_trip_entry
